(import (scheme base) (scheme write) (scheme process-context))

(define (latin-letters? input)
  (let check ((position 0))
    (or (= position (string-length input))
        (let ((letter (string-ref input position)))
          (and (or (char<=? #\A letter #\Z) (char<=? #\a letter #\z))
               (check (+ position 1)))))))

(define (deletion-count input)
  (define memo (list (cons "" 1)))

  (define (count remaining)
    (let ((cached (assoc remaining memo)))
      (if cached
          (cdr cached)
          (let ((result (count-pairs remaining)))
            (set! memo (cons (cons remaining result) memo))
            result))))

  (define (count-pairs remaining)
    (let ((length (string-length remaining)))
      (if (odd? length)
          0
          (let next-pair ((position 0) (total 0))
            (if (>= (+ position 1) length)
                total
                (let ((ways
                       (if (char=? (string-ref remaining position)
                                   (string-ref remaining (+ position 1)))
                           (count (string-append
                                   (substring remaining 0 position)
                                   (substring remaining (+ position 2) length)))
                           0)))
                  (next-pair (+ position 1) (+ total ways))))))))

  (count input))

(define input (read-line))
(unless (and (string? input) (<= (string-length input) 18) (latin-letters? input))
  (display "Expected one line containing up to 18 Latin letters." (current-error-port))
  (newline (current-error-port))
  (exit 1))

(display (deletion-count input))
(newline)
