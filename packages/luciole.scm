;; Adapted from midnight 59e22d16b68517b805c0f59a0e5a14f0e9b3f97f.
(define-module (packages luciole)
  #:use-module (guix packages)
  #:use-module (guix gexp)
  #:use-module (guix utils)
  #:use-module (guix download)
  #:use-module ((guix git-download) #:select (git-version))
  #:use-module ((guix licenses)
                #:prefix license:)
  #:use-module (guix build-system meson)
  #:use-module (guix build utils)
  #:use-module (gnu packages)
  #:use-module (gnu packages acl)
  #:use-module (gnu packages backup)
  #:use-module (gnu packages compression)
  #:use-module (gnu packages cpp)
  #:use-module (gnu packages curl)
  #:use-module (gnu packages fontutils)
  #:use-module (gnu packages freedesktop)
  #:use-module (gnu packages gl)
  #:use-module (gnu packages glib)
  #:use-module (gnu packages gnome)
  #:use-module (gnu packages gtk)
  #:use-module (gnu packages image)
  #:use-module (gnu packages pkg-config)
  #:use-module (gnu packages stb)
  #:use-module (gnu packages xdisorg)
  #:use-module (gnu packages xml))

(define-public luciole-gvfs
  (package
    (inherit gvfs)
    (arguments
     (substitute-keyword-arguments (package-arguments gvfs)
       ((#:configure-flags flags)
        #~(append #$flags
                  '("-Dgoa=false" "-Dgoogle=false" "-Donedrive=false")))))
    (inputs (modify-inputs (package-inputs gvfs)
              (delete "gnome-online-accounts" "libgdata" "msgraph")))))

(define-public luciole
  (let ((commit "dacbc1d62c3903723ca8e622bb51ae0a85e47475")
        (revision "0"))
    (package
      (name "luciole")
      (version (git-version "0.1.0" revision commit))
      (source
       (origin
         (method url-fetch)
         (uri (string-append "https://codeload.github.com/noctalia-dev/luciole/tar.gz/"
                             commit))
         (file-name (string-append name "-" version ".tar.gz"))
         (sha256
          (base32 "1fax1sb2sx1k4ksc1h0gr6baqa2q659njv9hnc744nirxm68am4w"))))
      (build-system meson-build-system)
      (arguments
       (list
        #:build-type "release"
        #:configure-flags
        #~(list "-Dnative_optimizations=false"
                "-Dcpp_args=-Wno-error=maybe-uninitialized")
        #:phases
        #~(modify-phases %standard-phases
            (add-after 'unpack 'fix-stb-header-paths
              (lambda _
                (substitute* (find-files "." "\\.cpp$|^meson\\.build$")
                  (("\\bstb/stb_") "stb_"))))
            (add-before 'check 'set-assets-dir
              (lambda _
                (setenv "LUCIOLE_ASSETS_DIR" "../source/assets")))
            (add-after 'install 'wrap-runtime-dependencies
              (lambda* (#:key inputs #:allow-other-keys)
                (wrap-program (string-append #$output "/bin/luciole")
                  `("GIO_EXTRA_MODULES" ":" prefix
                    (,(string-append (assoc-ref inputs "gvfs")
                                     "/lib/gio/modules")))))))))
      (native-inputs (list pkg-config wayland-protocols))
      (inputs (list acl
                    cairo
                    curl
                    fontconfig
                    freetype
                    gdk-pixbuf
                    glib
                    harfbuzz
                    libarchive
                    libpng
                    (librsvg-for-system)
                    libxkbcommon
                    libxml2
                    mesa
                    nlohmann-json
                    pango
                    stb-image-resize2
                    tomlplusplus
                    wayland
                    xz))
      (propagated-inputs (list luciole-gvfs))
      (home-page "https://noctalia.dev/luciole")
      (synopsis "Wayland-native file manager")
      (description
       "Luciole, a native Wayland file manager using Noctalia rendering and
controls (in development)")
      (license license:expat))))
