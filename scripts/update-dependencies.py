"""Refresh one pinned dependency from its upstream Git HEAD."""

import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys
from urllib.request import urlopen


def remote_head(url):
    lines = subprocess.check_output(
        ["git", "ls-remote", "--symref", url, "HEAD"], text=True, timeout=120
    )
    branch = re.search(r"^ref: refs/heads/(.+)\tHEAD$", lines, re.M)
    commit = re.search(r"^([0-9a-f]{40})\tHEAD$", lines, re.M)
    if not branch or not commit:
        raise ValueError(f"Cannot resolve default branch and commit of {url}")
    return branch[1], commit[1]


def replace_once(source, pattern, replacement):
    updated, count = re.subn(pattern, lambda match: replacement(match), source)
    if count != 1:
        raise ValueError(f"Expected one match for {pattern}, got {count}")
    return updated


def update_guix():
    pattern = r'(\(name \'guix\)\s+\(url "([^"]+)"\)\s+\(commit ")([0-9a-f]{40})("\))'
    root = Path("channels.scm")
    source = root.read_text()
    pin = re.search(pattern, source)
    if not pin:
        raise ValueError("Cannot find the Guix channel pin")
    # Guix channels use master when no branch is specified. The Forgejo API
    # avoids fetching the Git ref advertisement of the large Guix repository.
    branch = "master"
    repository = pin[2].removeprefix("https://codeberg.org/").removesuffix(".git")
    endpoint = f"https://codeberg.org/api/v1/repos/{repository}/branches/{branch}"
    branch_data = subprocess.check_output(
        ["curl", "--fail", "--silent", "--show-error", "--retry", "3",
         "--max-time", "30", endpoint], timeout=150
    )
    commit = json.loads(branch_data)["commit"]["id"]
    if not re.fullmatch(r"[0-9a-f]{40}", commit):
        raise ValueError(f"Invalid Guix commit: {commit}")
    example = Path("examples/minimal/channels.scm")
    updates = {}
    for path in (root, example):
        def replace_pin(match):
            if match[3] != pin[3]:
                raise ValueError(f"{path} has a different Guix pin")
            return match[1] + commit + match[4]

        updates[path] = replace_once(path.read_text(), pattern, replace_pin)
    print(f"Guix {branch}: {pin[3]} -> {commit}")
    for path, updated in updates.items():
        if updated != path.read_text():
            path.write_text(updated)


def update_kernel():
    path = Path("packages/kernel.scm")
    source = path.read_text()
    version_pattern = r'(\(version ")([0-9]+\.[0-9]+\.[0-9]+)(-sheng"\))'
    pinned = re.search(version_pattern, source)
    if not pinned:
        raise ValueError("Cannot find the sheng kernel version")
    repo = "ianchb/sm8550-mainline"
    branch, commit = remote_head(f"https://github.com/{repo}.git")
    release = re.fullmatch(r"sheng-([0-9]+\.[0-9]+\.[0-9]+)", branch)
    if not release or tuple(map(int, release[1].split("."))) <= tuple(
        map(int, pinned[2].split("."))
    ):
        print(f"Default branch {branch} offers no upgrade from {pinned[2]}")
        return
    version = release[1]
    with urlopen(f"https://raw.githubusercontent.com/{repo}/{commit}/Makefile", timeout=60) as response:
        makefile = response.read().decode()
    fields = dict(re.findall(
        r"^(VERSION|PATCHLEVEL|SUBLEVEL|EXTRAVERSION)[ \t]*=[ \t]*([^\r\n]*)",
        makefile, re.M
    ))
    declared = ".".join(fields[key].strip() for key in ("VERSION", "PATCHLEVEL", "SUBLEVEL"))
    if declared + fields["EXTRAVERSION"].strip() != version:
        raise ValueError(f"Kernel Makefile version does not match {branch} at {commit}")
    with urlopen(f"https://codeload.github.com/{repo}/tar.gz/{commit}", timeout=120) as response:
        digest = hashlib.file_digest(response, "sha256").digest()
    # Guix base32 encodes the raw digest as a little-endian integer.
    alphabet = "0123456789abcdfghijklmnpqrsvwxyz"
    number = int.from_bytes(digest, "little")
    sha256 = "".join(alphabet[(number >> shift) & 31] for shift in range(255, -1, -5))
    updated = replace_once(source, version_pattern, lambda m: m[1] + version + m[3])
    updated = replace_once(
        updated, r'(\(define %sheng-kernel-commit\s+")[0-9a-f]{40}("\))',
        lambda m: m[1] + commit + m[2]
    )
    updated = replace_once(
        updated, r'(\(base32\s+")[0-9a-z]{52}("\))',
        lambda m: m[1] + sha256 + m[2]
    )
    print(f"Kernel {pinned[2]} -> {version} ({branch} at {commit}, archive hash {sha256})")
    path.write_text(updated)


if __name__ == "__main__":
    {"guix": update_guix, "kernel": update_kernel}[sys.argv[1]]()
