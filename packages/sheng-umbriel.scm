(define-module (packages sheng-umbriel)
  #:use-module (guix download)
  #:use-module (guix packages)
  #:use-module ((midnight packages umbriel) #:prefix midnight:)
  #:export (umbriel xdg-desktop-portal-umbriel))

(define (github-source package project commit checksum)
  (origin
    (method url-fetch)
    (uri (string-append "https://codeload.github.com/noctalia-dev/"
                        project "/tar.gz/" commit))
    (file-name (string-append project "-" (package-version package) ".tar.gz"))
    (sha256 checksum)))

(define libdisplay-info
  (let ((upstream (lookup-package-input midnight:umbriel "libdisplay-info")))
    (package
      (inherit upstream)
      (source
       (origin
         (method url-fetch)
         (uri "https://gitlab.freedesktop.org/emersion/libdisplay-info/-/archive/0.4.0/libdisplay-info-0.4.0.tar.gz")
         (sha256
          (base32 "0mcvwax1lw79lrhnjpfwacw4n2snh2wa46r56000p0vkqjp5hyvq")))))))

(define umbriel
  (package
    (inherit midnight:umbriel)
    (source (github-source midnight:umbriel "umbriel"
                           "d3bff0fb2458ede9726d0194554a159241cc856c"
                           (base32 "110k70nzh2v7ll6q6awjjjknrb1z6snbr9l0ignf3di5shbjmbzl")))
    (inputs (modify-inputs (package-inputs midnight:umbriel)
              (replace "libdisplay-info" libdisplay-info)))))

(define xdg-desktop-portal-umbriel
  (package
    (inherit midnight:xdg-desktop-portal-umbriel)
    (source (github-source midnight:xdg-desktop-portal-umbriel
                           "xdg-desktop-portal-umbriel"
                           "56951426eb9931db3f1c57348f226c2427fba4f3"
                           (base32 "1a2n2b20zg5nll6liisrz5crj3ascjc7j56kdrmcx7a9aary01lv")))))
