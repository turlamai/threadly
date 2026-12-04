#lang racket/base
;; Named JSON reading contract, independent of desktop wire rows.
;; Existing fetchers own authentication, caching and request policy.
(require racket/format racket/string
         "core/discourse.rkt" "core/cache.rkt")
(provide reader-latest reader-category reader-open reader-page reader-search reader-categories)

(define (id-number who id)
  (define n (string->number id))
  (unless (exact-positive-integer? n)
    (raise-argument-error who "positive integer ID string" id))
  n)

(define (topic-json t)
  (hasheq 'id (number->string (topic-summary-id t))
          'title (topic-summary-title t)
          'slug (topic-summary-slug t)
          'categoryId (number->string (topic-summary-category-id t))
          'postsCount (topic-summary-posts-count t)
          'replyCount (topic-summary-reply-count t)
          'views (topic-summary-views t)
          'likeCount (topic-summary-like-count t)
          'lastPostedAt (or (topic-summary-last-posted-at t) 'null)))

(define (post-json p)
  (define template (string-replace (forum-post-avatar-template p) "{size}" "90"))
  (hasheq 'id (number->string (forum-post-id p))
          'author (forum-post-username p)
          'avatarUrl (if (string-prefix? template "http") template
                         (string-append (current-forum-base-url) template))
          ;; Forum HTML is untrusted; the renderer must sanitize before display.
          'cookedHtml (forum-post-cooked p)
          'createdAt (or (forum-post-created-at p) 'null)
          'postNumber (forum-post-post-number p)
          'likeCount (forum-post-like-count p)
          'liked (and (forum-post-liked? p) #t)))

(define (reader-latest page fresh)
  (unless (and (exact-integer? page) (<= 0 page 100))
    (raise-argument-error 'reader-latest "integer in 0..100" page))
  (parameterize ([current-cache-ttl-seconds (if fresh 0 300)])
    (map topic-json (fetch-latest page))))

(define (reader-category slug id)
  (map topic-json (fetch-category-topics slug (id-number 'reader-category id))))

(define (reader-open id)
  (define-values (topic posts) (fetch-topic (id-number 'reader-open id)))
  (hasheq 'topic (topic-json topic)
          'sourceUrl (format "~a/t/~a" (current-forum-base-url) (topic-summary-id topic))
          'totalPosts (topic-summary-posts-count topic)
          'posts (map post-json posts)))

(define (reader-page id loaded)
  (unless (exact-nonnegative-integer? loaded)
    (raise-argument-error 'reader-page "exact-nonnegative-integer?" loaded))
  (define-values (posts total)
    (fetch-topic-posts-page (id-number 'reader-page id) loaded))
  (hasheq 'totalPosts total 'loadedCount loaded 'posts (map post-json posts)))

(define (reader-search q)
  (for/list ([r (in-list (fetch-search q))])
    (hasheq 'id (number->string (search-result-id r))
            'title (search-result-title r)
            'createdAt (or (search-result-created-at r) 'null)
            'postsCount (search-result-posts-count r))))

(define (reader-categories)
  (for/list ([c (in-list (fetch-categories))])
    (hasheq 'id (number->string (forum-category-id c))
            'name (forum-category-name c)
            'slug (forum-category-slug c)
            'color (forum-category-color c))))
