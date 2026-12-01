;; Select the single partition that Guix passes to genimage.
(use-modules (guix derivations)
             (ice-9 match)
             (srfi srfi-1))

(define (inputs-ending-in drv suffix)
  (filter (lambda (path) (string-suffix? suffix path))
          (map derivation-input-path
               (derivation-inputs (read-derivation-from-file drv)))))

(match (cdr (command-line))
  ((disk)
   (match (inputs-ending-in disk "-genimage.cfg.drv")
     ((config)
      (match (inputs-ending-in config "-partition.img.drv")
        ((partition) (display partition) (newline))
        (_ #f)))
     (_ #f))))
