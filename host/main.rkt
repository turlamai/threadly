#lang racket/base
;; First Glaze carrier: direct reading/search API; no RVT1 transport.
(require glaze/app glaze/api glaze/api-macros glaze/types glaze/events
         racket/runtime-path racket/file racket/path
         (only-in glaze/webview/main webview-title webview-url webview-capture! webview-close)
         (only-in "../racket/core/cache.rkt" cache-store!)
         (only-in "../racket/core/discourse.rkt" forum-cache-key) "../racket/version.rkt" "../racket/account-domain.rkt"
         "../racket/core/paths.rkt" "../racket/reader-domain.rkt" "../racket/reading-state.rkt" "../racket/draft-domain.rkt")
(provide api event-bus)
(define event-bus (make-event-bus))
(define-api-routes api
  [(GET "api/health" #:returns GValue)
   (health) (hasheq 'ok #t 'carrier "glaze" 'version app-version)]
  [(POST "api/reader/latest" #:returns GValue)
   (readerLatest [page GInt64] [fresh GBool]) (reader-latest page fresh)]
  [(POST "api/reader/category" #:returns GValue)
   (readerCategory [slug GString] [id GString]) (reader-category slug id)]
  [(POST "api/reader/open" #:returns GValue)
   (readerOpen [id GString]) (reader-open id)]
  [(POST "api/reader/page" #:returns GValue)
   (readerPage [id GString] [loadedCount GInt64]) (reader-page id loadedCount)]
  [(POST "api/reader/search" #:returns GValue)
   (readerSearch [q GString]) (reader-search q)]
  [(POST "api/reader/categories" #:returns GValue)
   (readerCategories) (reader-categories)]
  [(POST "api/reader/state" #:returns GValue)
   (readerState) (reading-state-snapshot)]
  [(POST "api/reader/position" #:returns GValue)
   (readerPosition [id GString] [scroll GInt64] [reached GInt64])
   (reading-state-save! id scroll reached)]
  [(POST "api/draft/session" #:returns GValue)
   (draftSession) (draft-session-json)]
  [(POST "api/draft/load" #:returns GValue)
   (draftLoad [session GString] [id GString]) (draft-load session id)]
  [(POST "api/draft/save" #:returns GValue)
   (draftSave [session GString] [id GString] [body GString]) (draft-save! session id body)]
  [(POST "api/account/status" #:returns GValue)
   (accountStatus) (account-status-json)])
(define-runtime-path source-public "public")
(define (public-dir)
  ;; Never load privileged frontend code from an arbitrary working directory.
  ;; The bundled runtime path is authoritative; the remaining candidates
  ;; cover the packager's bin/public and macOS Resources/public layouts.
  (define exe-dir (path-only (path->complete-path (find-system-path 'run-file))))
  (or (for/or ([candidate (in-list
                            (list source-public
                                  (build-path exe-dir "public")
                                  (build-path exe-dir 'up "public")
                                  (build-path exe-dir 'up "Resources" "public")))])
        (and (file-exists? (build-path candidate "index.html")) candidate))
      (error 'threadly "packaged frontend is missing")))

(define (launch #:on-ready [ready (lambda (_wv _url) (void))])
  (ensure-data-dir!)
  (define-values (_kind stop)
    (run-app #:public-dir (public-dir) #:api api #:events event-bus
             #:transport 'http #:api-token #t #:app-id "threadly"
             #:current-version app-version
             #:title "Threadly" #:width 1180 #:height 800 #:on-ready ready))
  (stop))

;; Explicit acceptance mode uses the real packaged application with an
;; isolated profile and fixtures; no account or live forum action.
(define (verify-native!)
  (define root (make-temporary-file "threadly-native-~a" 'directory))
  (define verified? #f)
  (define (ready wv url)
    (dynamic-wind
      void
      (lambda ()
        (define deadline (+ (current-inexact-milliseconds) 20000))
        (define loaded?
          (let loop ()
            (cond
              [(equal? (webview-title wv) "Threadly — Latest") #t]
              [(>= (current-inexact-milliseconds) deadline) #f]
              [else (sleep 0.1) (loop)])))
        (when loaded?
          (sleep 0.5)
          (let ([shot (webview-capture! wv)])
            (set! verified?
                  (and (equal? (webview-url wv) url)
                       shot (file-exists? shot) (> (file-size shot) 0)))
            (when (and shot (file-exists? shot)) (delete-file shot)))))
      (lambda () (webview-close wv))))
  (dynamic-wind
    void
    (lambda ()
      (parameterize ([current-data-dir root])
        (define base "https://racket.discourse.group")
        (define topic
          (hasheq 'id 42 'title "Offline acceptance fixture" 'slug "fixture"
                  'category_id 7 'posts_count 1 'last_posted_at 'null))
        (cache-store! (forum-cache-key (string-append base "/latest.json?page=0"))
                      (hasheq 'topic_list (hasheq 'topics (list topic))))
        (cache-store! (forum-cache-key (string-append base "/categories.json"))
                      (hasheq 'category_list
                              (hasheq 'categories
                                      (list (hasheq 'id 7 'name "Fixture"
                                                    'slug "fixture" 'color "123456")))))
        (launch #:on-ready ready)))
    (lambda () (delete-directory/files root)))
  (unless verified? (error 'threadly "native fixture reader acceptance failed"))
  (displayln "Threadly native fixture reader: PASS"))

(module+ main
  (cond
    [(equal? (vector->list (current-command-line-arguments)) '("--verify-native"))
     (verify-native!)]
    [else (launch)]))
