#lang racket/base
;; First Glaze carrier: direct reading/search API; no RVT1 transport.
(require glaze/app glaze/api glaze/api-macros glaze/types glaze/events
         racket/runtime-path "../racket/version.rkt" "../racket/account-domain.rkt"
         "../racket/core/paths.rkt" "../racket/reader-domain.rkt" "../racket/reading-state.rkt")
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
  [(POST "api/account/status" #:returns GValue)
   (accountStatus) (account-status-json)])
(define-runtime-path public-dir "web")
(module+ main
  (ensure-data-dir!)
  (define-values (_kind stop)
    (run-app #:public-dir public-dir #:api api #:events event-bus
             #:transport 'http #:api-token #t #:app-id "threadly"
             #:title "Threadly" #:width 1180 #:height 800))
  (stop))
