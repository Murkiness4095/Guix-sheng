(define-module (services reboot)
  #:use-module (gnu services)
  #:use-module (gnu services linux)
  #:use-module (gnu services shepherd)
  #:use-module (guix build-system trivial)
  #:use-module (guix gexp)
  #:use-module ((guix licenses) #:prefix license:)
  #:use-module (guix packages)
  #:export (sheng-reboot-services))

(define %reboot-targets '("bootloader" "recovery"))

(define reboot-command
  (program-file
   "reboot"
   #~(let ((args (cdr (command-line))))
       (if (and (= 1 (length args)) (member (car args) '#$%reboot-targets))
           (let ((herd "/run/current-system/profile/bin/herd"))
             (execl herd herd "reboot" "sheng-reboot-target" (car args)))
           ;; Shepherd installs reboot in sbin. Use its absolute path to
           ;; preserve its options and avoid finding this wrapper again.
           (apply execl "/run/current-system/profile/sbin/reboot" "reboot" args)))))

(define sheng-reboot
  (package
    (name "sheng-reboot")
    (version "2")
    (source #f)
    (build-system trivial-build-system)
    (arguments
     (list #:builder
           #~(begin
               (mkdir #$output)
               (mkdir (string-append #$output "/bin"))
               (symlink #$reboot-command
                        (string-append #$output "/bin/reboot")))))
    (synopsis "Request a board-specific reboot on sheng")
    (description "Request an orderly reboot to fastboot or recovery via Shepherd.")
    (home-page "https://github.com/Murkiness4095/Guix-sheng")
    (license license:gpl3+)))

(define reboot-action
  (shepherd-action
   (name 'reboot)
   (documentation "Shut down and reboot sheng into bootloader or recovery.")
   (procedure
    #~(let ((rebooting? #f))
        (lambda (_ target)
          (define dt "/sys/firmware/devicetree/base")
          (define mode-node (string-append dt "/reboot-mode"))
          (define driver "/sys/bus/platform/drivers/nvmem-reboot-mode")

          (unless (and (member target '#$%reboot-targets)
                       (= 1 (getpid))
                       (string=? "aarch64" (utsname:machine (uname)))
                       (file-exists? (string-append dt "/compatible"))
                       (call-with-input-file (string-append dt "/compatible")
                         (lambda (port)
                           (member "xiaomi,sheng"
                                   (string-split (get-string-all port) #\nul))))
                       (file-exists? (string-append mode-node "/mode-" target))
                       (any (lambda (entry)
                              (equal? mode-node
                                      (false-if-exception
                                       (canonicalize-path
                                        (string-append driver "/" entry "/of_node")))))
                            (or (false-if-exception (scandir driver)) '())))
            (error "Reboot target unavailable on this running system" target))

          ;; Resolve libc and allocate the argument before stopping services.
          ;; __NR_reboot is 142 on aarch64 Linux. The constants below come
          ;; from linux/reboot.h. Keep the architecture check above.
          (let* ((libc (dynamic-link))
                 (restart (pointer->procedure long (dynamic-func "syscall" libc)
                                             (list long unsigned-long unsigned-long
                                                   unsigned-long '*)
                                             #:return-errno? #t))
                 (sync-disks (pointer->procedure void (dynamic-func "sync" libc)
                                                '()))
                 (argument (string->pointer target))
                 (root (lookup-service 'root)))
            (when rebooting?
              (error "A targeted reboot is already in progress"))
            (set! rebooting? #t)
            ;; Use the same root shutdown path as Shepherd's kexec action.
            (catch 'quit
              (lambda () (stop-service root))
              (lambda _
                (sync-disks)
                (call-with-values
                    (lambda ()
                      (restart 142 #xfee1dead #x28121969 #xa1b2c3d4 argument))
                  (lambda (_ errno)
                    (local-output "Targeted reboot failed (~a): ~a. Rebooting normally."
                                  target (strerror errno))
                    ((@ (shepherd system) reboot))))))
            (set! rebooting? #f)))))))

(define (sheng-reboot-services)
  (list
   (simple-service 'sheng-reboot-module kernel-module-loader-service-type
                   '("nvmem-reboot-mode"))
   (simple-service 'sheng-reboot-command profile-service-type
                   (list sheng-reboot))
   (simple-service
    'sheng-reboot-target shepherd-root-service-type
    (list
     (shepherd-service
      (provision '(sheng-reboot-target))
      (documentation "Expose an orderly board-specific reboot action.")
      (auto-start? #f)
      (modules '((shepherd service) (shepherd support)
                 (ice-9 ftw) (ice-9 textual-ports) (srfi srfi-1)
                 (system foreign)))
      (start #~(const #t))
      (stop #~(const #f))
      (actions (list reboot-action)))))))
