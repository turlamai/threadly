#lang racket/base
;; First Glaze carrier: direct reading/search API; no RVT1 transport.
(require glaze/app glaze/api glaze/api-macros glaze/types glaze/events
         racket/runtime-path "../racket/domain.rkt"
         "../racket/core/paths.rkt" "../racket/reader-domain.rkt")
(provide api event-bus)
(define event-bus (make-event-bus))
(define (call-domain proc . args)
  (parameterize ([current-domain-event-sink
                  (lambda (name payload) (bus-broadcast! event-bus name payload))])
    (apply proc args)))
(define-api-routes api
  [(GET "api/health" #:returns GValue)
   (health) (hasheq 'ok #t 'carrier "glaze" 'version app-version)]
  [(POST "api/topics/latest" #:returns GValue)
   (latest [page GInt64] [fresh GBool]) (call-domain domain:latest-list page fresh)]
  [(POST "api/topics/category" #:returns GValue)
   (category [slug GString] [id GString]) (call-domain domain:category-topics-list slug id)]
  [(POST "api/topics/open" #:returns GValue)
   (topic [id GString]) (call-domain domain:topic-open id)]
  [(POST "api/topics/page" #:returns GValue)
   (topicPage [id GString] [loadedCount GInt64])
   (call-domain domain:topic-posts-page id loadedCount)]
  [(POST "api/topics/search" #:returns GValue)
   (search [q GString]) (call-domain domain:search-list q)]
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
  [(POST "api/account/status" #:returns GValue)
   (accountStatus) (call-domain domain:auth-status-json)]
  [(POST "api/categories" #:returns GValue)
   (categories) (call-domain domain:categories-list)])
(define-runtime-path public-dir "web")
(module+ main
  (ensure-data-dir!)
  (define-values (_kind stop)
    (run-app #:public-dir public-dir #:api api #:events event-bus
             #:transport 'http #:api-token #t #:app-id "threadly"
             #:title "Threadly" #:width 1180 #:height 800))
  (stop))
