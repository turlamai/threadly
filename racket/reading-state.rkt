#lang racket/base
;; Framework-neutral reading state. Storage is independent of HTTP origin,
;; separate from cached forum documents and authentication credentials.
(require json racket/file "core/paths.rkt")
(provide reading-state-snapshot reading-state-save!)

(define lock (make-semaphore 1))
(define max-topics 10000)
(define max-file-size (* 2 1024 1024))
(define (valid-id? id)
  (and (string? id) (regexp-match? #px"^[1-9][0-9]{0,19}$" id)))
(define (valid-count? n)
  (and (exact-nonnegative-integer? n) (<= n 1000000000)))
(define (valid-entry? value)
  (and (hash? value)
       (valid-count? (hash-ref value 'scroll #f))
       (valid-count? (hash-ref value 'reached #f))))
(define (state-path) (build-path (data-dir) "reader-state-v1.json"))
(define (read-state)
  (define path (state-path))
  (cond
    [(not (file-exists? path)) (hasheq)]
    [else
     (when (> (file-size path) max-file-size)
       (error 'reading-state "reading state exceeds storage limit"))
     (define doc (call-with-input-file path read-json))
     (unless (and (hash? doc) (equal? (hash-ref doc 'version #f) 1)
                  (hash? (hash-ref doc 'topics #f)))
       (error 'reading-state "invalid reading state; existing file preserved"))
     (define topics (hash-ref doc 'topics))
     (unless (and (<= (hash-count topics) max-topics)
                  (for/and ([(key val) (in-hash topics)])
                    (and (symbol? key) (valid-id? (symbol->string key))
                         (valid-entry? val))))
       (error 'reading-state "invalid topic state; existing file preserved"))
     (for/hasheq ([(key val) (in-hash topics)])
       (values key (hasheq 'scroll (hash-ref val 'scroll)
                           'reached (hash-ref val 'reached))))]))

(define (reading-state-snapshot)
  (call-with-semaphore lock read-state))

(define (write-state! topics)
  (define dir (ensure-data-dir!))
  (define temp (make-temporary-file "reader-state-~a.json" #f dir))
  (dynamic-wind
    void
    (lambda ()
      (unless (eq? (system-type) 'windows)
        (file-or-directory-permissions temp #o600))
      (call-with-output-file temp
        (lambda (out) (write-json (hasheq 'version 1 'topics topics) out))
        #:exists 'truncate)
      (when (> (file-size temp) max-file-size)
        (error 'reading-state "reading state exceeds storage limit"))
      (rename-file-or-directory temp (state-path) #t))
    (lambda () (when (file-exists? temp) (delete-file temp)))))

(define (reading-state-save! id scroll reached)
  (unless (and (valid-id? id) (valid-count? scroll) (valid-count? reached))
    (raise-arguments-error 'reading-state-save! "invalid reading position"))
  (call-with-semaphore
   lock
   (lambda ()
     (define topics (read-state))
     (define key (string->symbol id))
     (define old (hash-ref topics key (hasheq 'scroll 0 'reached 0)))
     (when (and (not (hash-has-key? topics key)) (>= (hash-count topics) max-topics))
       (error 'reading-state "topic limit reached; existing state preserved"))
     (define entry (hasheq 'scroll scroll 'reached (max reached (hash-ref old 'reached))))
     (unless (equal? (hash-ref topics key #f) entry)
       (write-state! (hash-set topics key entry)))
     entry)))
