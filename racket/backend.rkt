#lang racket/base

;; Legacy wire adapter; domain operations are directly callable by Glaze.
(require rivet/backend "domain.rkt" "schema.rkt" "core/paths.rkt")
(provide start app-version avatar-url)
(define-state version : String app-version)
(define-event notify : String)
(define-event update-available : String)
(define-event open-url : String)

(define (relay-event name data)
  (emit-event! name data))

(define-rpc (health : String)
  (parameterize ([current-domain-event-sink relay-event])
    (domain:health)))

(define-rpc (latest-list [page Int64] [fresh Bool] : (List (List String)))
  (parameterize ([current-domain-event-sink relay-event])
    (domain:latest-list page fresh)))

(define-rpc (category-topics-list [slug String] [id String] : (List (List String)))
  (parameterize ([current-domain-event-sink relay-event])
    (domain:category-topics-list slug id)))

(define-rpc (topic-open [id String] : (List (List String)))
  (parameterize ([current-domain-event-sink relay-event])
    (domain:topic-open id)))

(define-rpc (topic-posts-all [id String] : (List (List String)))
  (parameterize ([current-domain-event-sink relay-event])
    (domain:topic-posts-all id)))

(define-rpc (topic-posts-page [id String] [loaded-count Int64] : (List (List String)))
  (parameterize ([current-domain-event-sink relay-event])
    (domain:topic-posts-page id loaded-count)))

(define-rpc (search-list [q String] : (List (List String)))
  (parameterize ([current-domain-event-sink relay-event])
    (domain:search-list q)))

(define-rpc (categories-list : (List (List String)))
  (parameterize ([current-domain-event-sink relay-event])
    (domain:categories-list)))

(define-rpc (update-check : UpdateCheck)
  (parameterize ([current-domain-event-sink relay-event])
    (let ([r (domain:update-check)])
      (UpdateCheck (update-check-result-status r)
                 (update-check-result-error r)
                 (update-check-result-current-version r)
                 (update-check-result-available-version r)
                 (update-check-result-build r)
                 (update-check-result-published-at r)
                 (update-check-result-installer r)
                 (update-check-result-size-bytes r)))))

(define-rpc (start-download : Void)
  (parameterize ([current-domain-event-sink relay-event])
    (domain:start-download)))

(define-rpc (update-state : UpdateState)
  (parameterize ([current-domain-event-sink relay-event])
    (let ([r (domain:update-state)])
      (UpdateState (update-state-result-phase r)
                 (update-state-result-percent r)
                 (update-state-result-message r)
                 (update-state-result-downloaded-path r)
                 (update-state-result-available-version r)))))

(define-rpc (open-releases : Void)
  (parameterize ([current-domain-event-sink relay-event])
    (domain:open-releases)))

(define-rpc (auth-begin : String)
  (parameterize ([current-domain-event-sink relay-event])
    (domain:auth-begin)))

(define-rpc (auth-complete [code String] : String)
  (parameterize ([current-domain-event-sink relay-event])
    (domain:auth-complete code)))

(define-rpc (auth-status : AuthStatus)
  (parameterize ([current-domain-event-sink relay-event])
    (let ([r (domain:auth-status)])
      (AuthStatus (auth-status-result-status r)
                 (auth-status-result-username r)))))

(define-rpc (auth-sign-out : Void)
  (parameterize ([current-domain-event-sink relay-event])
    (domain:auth-sign-out)))

(define-rpc (post-create [topic-id String] [body String] : (List (List String)))
  (parameterize ([current-domain-event-sink relay-event])
    (domain:post-create topic-id body)))

(define-rpc (like-post [post-id String] : Bool)
  (parameterize ([current-domain-event-sink relay-event])
    (domain:like-post post-id)))

(define-rpc (unlike-post [post-id String] : Bool)
  (parameterize ([current-domain-event-sink relay-event])
    (domain:unlike-post post-id)))

(define-rpc (notifications-mark-read : Void)
  (parameterize ([current-domain-event-sink relay-event])
    (domain:notifications-mark-read)))

(define-rpc (ai-status : Bool)
  (parameterize ([current-domain-event-sink relay-event])
    (domain:ai-status)))

(define-rpc (ai-summarize [topic-id String] : String)
  (parameterize ([current-domain-event-sink relay-event])
    (domain:ai-summarize topic-id)))

(define-rpc (ai-translate [topic-id String] : String)
  (parameterize ([current-domain-event-sink relay-event])
    (domain:ai-translate topic-id)))

(define-rpc (notifications-list : (List (List String)))
  (parameterize ([current-domain-event-sink relay-event])
    (domain:notifications-list)))

(define (start in-fd out-fd)
  (ensure-data-dir!)
  (state-set! version app-version)
  (serve-fds in-fd out-fd))
