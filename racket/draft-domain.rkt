#lang racket/base
;; Local drafts for the replacement desktop host. No forum writes, no RVT1,
;; no credential or credential fingerprint exposed to the frontend.
(require file/sha1 racket/file racket/random
         "core/paths.rkt" (prefix-in auth: "auth.rkt"))
(provide draft-session-json draft-load draft-save!)

(define lock (make-semaphore 1))
(define owner #f)
(define session #f)
(define max-draft-bytes (* 64 1024))
(define max-drafts 100)

;; Called only under lock. A token is an ephemeral identity binding, not
;; authorization: the Glaze transport must also authenticate the request.
(define (refresh-session!)
  (define key (auth:auth-api-key))
  (define next-owner
    (and key (list (data-dir) (sha1 (open-input-bytes (string->bytes/utf-8 key))))))
  (unless (equal? owner next-owner)
    (set! owner next-owner)
    (set! session (and owner (bytes->hex-string (crypto-random-bytes 32)))))
  (values owner session))

(define (draft-session-json)
  (call-with-semaphore
   lock
   (lambda ()
     (define-values (who token) (refresh-session!))
     (hasheq 'status (if who "in" "out") 'session (or token "")))))

(define (authorized-directory token id)
  (unless (and (string? id) (regexp-match? #px"^[1-9][0-9]{0,19}$" id))
    (error 'draft "invalid topic ID"))
  (define-values (who current-token) (refresh-session!))
  (unless (and who (string? token) (equal? token current-token))
    (error 'draft "account session changed or sign-in required"))
  (build-path (car who) "drafts-v1" (cadr who)))

(define (topic-path dir id) (build-path dir (string-append id ".txt")))

(define (read-draft path)
  (cond
    [(not (file-exists? path)) ""]
    [else
     (when (> (file-size path) max-draft-bytes)
       (error 'draft "draft exceeds storage limit; existing file preserved"))
     (file->string path)]))

(define (draft-load token id)
  (call-with-semaphore
   lock
   (lambda ()
     (define dir (authorized-directory token id))
     (hasheq 'body (read-draft (topic-path dir id))))))

(define (draft-save! token id body)
  (unless (and (string? body) (<= (bytes-length (string->bytes/utf-8 body)) max-draft-bytes))
    (error 'draft "draft exceeds storage limit"))
  (call-with-semaphore
   lock
   (lambda ()
     (define dir (authorized-directory token id))
     (define path (topic-path dir id))
     (cond
       [(string=? body "")
        (when (file-exists? path) (delete-file path))]
       [else
        (unless (directory-exists? dir)
          (make-directory* dir)
          (unless (eq? (system-type) 'windows)
            (file-or-directory-permissions dir #o700)))
        (when (and (not (file-exists? path)) (>= (length (directory-list dir)) max-drafts))
          (error 'draft "draft storage limit reached; existing drafts preserved"))
        (define temp (make-temporary-file "draft-~a.tmp" #f dir))
        (dynamic-wind
          void
          (lambda ()
            (unless (eq? (system-type) 'windows)
              (file-or-directory-permissions temp #o600))
            (call-with-output-file temp
              (lambda (out) (write-bytes (string->bytes/utf-8 body) out))
              #:exists 'truncate #:mode 'binary)
            (rename-file-or-directory temp path #t))
          (lambda () (when (file-exists? temp) (delete-file temp))))])
     (hasheq 'saved #t))))
