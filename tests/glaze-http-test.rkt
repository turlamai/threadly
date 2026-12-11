#lang racket/base
;; Test the actual Glaze server and generated client without a GUI,
;; live forum requests, real credentials or an installed product.
(require rackunit json net/http-client racket/file racket/port racket/string racket/runtime-path
         glaze/server "../host/main.rkt"
         "../racket/core/paths.rkt" "../racket/core/cache.rkt"
         (only-in "../racket/core/discourse.rkt" forum-cache-key))

(define-runtime-path web-root "../host/public")

(module+ test
  (define root (make-temporary-file "threadly-http-~a" 'directory))
  (define token "threadly-local-test-token")
  (define base "https://racket.discourse.group")
  (define topic
    (hasheq 'id 42 'title "Offline reader" 'slug "offline-reader"
            'category_id 7 'posts_count 1 'last_posted_at 'null))
  (define (start)
    (let loop ([attempt 0])
      (with-handlers ([exn:fail:network?
                       (lambda (e) (if (< attempt 40) (loop (add1 attempt)) (raise e)))])
        (start-server #:port (+ 20000 (random 45000))
                      #:public-dir web-root #:api api #:events event-bus #:api-token token))))
  (dynamic-wind
    void
    (lambda ()
      (parameterize ([current-data-dir root])
        (cache-store! (forum-cache-key (string-append base "/latest.json?page=0"))
                      (hasheq 'topic_list (hasheq 'topics (list topic))))
        (cache-store! (forum-cache-key (string-append base "/t/42.json"))
                      (hash-set topic 'post_stream
                                (hasheq 'posts
                                        (list (hasheq 'id 123 'username "fixture"
                                                      'cooked "<p>Offline</p>"
                                                      'post_number 1))
                                        'stream '(123))))
        (define-values (port shutdown) (start))
        (define (call method path [data #f] #:authorized? [authorized? #t])
          (define headers
            (append (if authorized? (list (string-append "X-Glaze-Token: " token)) '())
                    (if data '("Content-Type: application/json") '())))
          (define-values (status _headers in)
            (if data
                (http-sendrecv "127.0.0.1" path #:port port #:method method
                               #:data (jsexpr->string data) #:headers headers)
                (http-sendrecv "127.0.0.1" path #:port port #:method method #:headers headers)))
          (define body (dynamic-wind void (lambda () (port->string in)) (lambda () (close-input-port in))))
          (values (bytes->string/utf-8 status) body))
        (define (ok? status) (string-contains? status " 200 "))
        (dynamic-wind
          void
          (lambda ()
            (define-values (index-status index-body) (call "GET" "/" #:authorized? #f))
            (check-true (ok? index-status))
            (check-true (string-contains? index-body "Content-Security-Policy"))
            (check-true (string-contains? index-body "app.mjs"))
            (define-values (app-status app-body) (call "GET" "/app.mjs" #:authorized? #f))
            (check-true (ok? app-status))
            (check-true (string-contains? app-body "readerOpen"))
            (define-values (client-status client) (call "GET" "/glaze/api.js" #:authorized? #f))
            (check-true (ok? client-status))
            (for ([name '("readerLatest" "readerCategory" "readerOpen" "readerPage" "readerSearch" "readerCategories" "readerState" "readerPosition" "accountStatus" "draftSession" "draftLoad" "draftSave")])
              (check-true (string-contains? client name)))
            (define-values (denied _) (call "GET" "/api/health" #:authorized? #f))
            (check-false (ok? denied))
            (define-values (health-status health) (call "GET" "/api/health"))
            (check-true (ok? health-status))
            (check-equal? (hash-ref (string->jsexpr health) 'carrier) "glaze")
            (define-values (account-status account)
              (call "POST" "/api/account/status" (hasheq)))
            (check-true (ok? account-status))
            (check-equal? (string->jsexpr account) (hasheq 'status "out" 'username ""))
            (define-values (draft-status draft-session)
              (call "POST" "/api/draft/session" (hasheq)))
            (check-true (ok? draft-status))
            (check-equal? (string->jsexpr draft-session) (hasheq 'status "out" 'session ""))
            (define-values (draft-denied _draft-denied)
              (call "POST" "/api/draft/save" (hasheq 'session "" 'id "42" 'body "fixture")
                    #:authorized? #f))
            (check-false (ok? draft-denied))
            (define-values (draft-signed-out _draft-signed-out)
              (call "POST" "/api/draft/save" (hasheq 'session "" 'id "42" 'body "fixture")))
            (check-false (ok? draft-signed-out))
            (define-values (latest-status latest)
              (call "POST" "/api/reader/latest" (hasheq 'page 0 'fresh #f)))
            (check-true (ok? latest-status))
            (check-equal? (hash-ref (car (string->jsexpr latest)) 'id) "42")
            (define-values (open-status opened)
              (call "POST" "/api/reader/open" (hasheq 'id "42")))
            (check-true (ok? open-status))
            (check-equal? (hash-ref (string->jsexpr opened) 'totalPosts) 1)
            (define-values (page-status page)
              (call "POST" "/api/reader/page" (hasheq 'id "42" 'loadedCount 1)))
            (check-true (ok? page-status))
            (check-equal? (hash-ref (string->jsexpr page) 'posts) '())
            (define-values (state-status state-body)
              (call "POST" "/api/reader/state" (hasheq)))
            (check-true (ok? state-status))
            (check-equal? (string->jsexpr state-body) (hasheq))
            (define pos (hasheq 'id "42" 'scroll 300 'reached 1))
            (define-values (pos-denied _denied-body)
              (call "POST" "/api/reader/position" pos #:authorized? #f))
            (check-false (ok? pos-denied))
            (define-values (pos-status pos-body) (call "POST" "/api/reader/position" pos))
            (check-true (ok? pos-status))
            (check-equal? (string->jsexpr pos-body) (hasheq 'scroll 300 'reached 1))
            (define-values (second-port second-stop) (start))
            (dynamic-wind
              (lambda () (void))
              (lambda ()
                (define original port)
                (dynamic-wind
                  (lambda () (set! port second-port))
                  (lambda ()
                    (define-values (persist-status persisted) (call "POST" "/api/reader/state" (hasheq)))
                    (check-true (ok? persist-status))
                    (check-equal? (string->jsexpr persisted)
                                  (hasheq '|42| (hasheq 'scroll 300 'reached 1))))
                  (lambda () (set! port original))))
              second-stop)
            (define-values (bad-status _bad)
              (call "POST" "/api/reader/latest" (hasheq 'page "bad" 'fresh #f)))
            (check-false (ok? bad-status)))
          shutdown)))
    (lambda () (delete-directory/files root))))
