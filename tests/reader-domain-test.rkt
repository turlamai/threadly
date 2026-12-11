#lang racket/base
(require rackunit json racket/file
         "../racket/reader-domain.rkt"
         "../racket/core/cache.rkt"
         "../racket/core/paths.rkt"
         "../racket/core/discourse.rkt")

(module+ test
  (define dir (make-temporary-file "threadly-reader-~a" 'directory))
  (define base "https://fixture.invalid")
  (define topic
    (hasheq 'id 42 'title "Reader fixture" 'slug "reader-fixture"
            'category_id 7 'posts_count 1 'reply_count 0
            'views 13 'like_count 2 'last_posted_at 'null))
  (define listing (hasheq 'topic_list (hasheq 'topics (list topic))))
  (define post
    (hasheq 'id 123 'username "fixture-author" 'avatar_template "/avatar/{size}.png"
            'created_at 'null 'cooked "<p>Fixture</p>" 'post_number 1
            'actions_summary (list (hasheq 'id 2 'count 3 'acted #t))))
  (dynamic-wind
    void
    (lambda ()
      (parameterize ([current-data-dir dir] [current-forum-base-url base])
        (cache-store! (forum-cache-key (string-append base "/latest.json?page=0")) listing)
        (cache-store! (forum-cache-key (string-append base "/c/reading/7.json")) listing)
        (cache-store! (forum-cache-key (string-append base "/t/42.json"))
                      (hash-set topic 'post_stream
                                (hasheq 'posts (list post) 'stream '(123))))
        (cache-store! (forum-cache-key (string-append base "/search.json?q=fixture"))
                      (hasheq 'topics (list topic)))
        (cache-store! (forum-cache-key (string-append base "/categories.json"))
                      (hasheq 'category_list
                              (hasheq 'categories
                                      (list (hasheq 'id 7 'name "Reading"
                                                    'slug "reading" 'color "123456")))))
        (define latest (reader-latest 0 #f))
        (check-equal? (length latest) 1)
        (check-equal? (hash-ref (car latest) 'id) "42")
        (check-equal? (hash-ref (car latest) 'views) 13)
        (check-equal? (hash-ref (car latest) 'lastPostedAt) 'null)
        (check-equal? (reader-category "reading" "7") latest)
        (define opened (reader-open "42"))
        (check-equal? (hash-ref opened 'sourceUrl) (string-append base "/t/42"))
        (check-equal? (hash-ref opened 'totalPosts) 1)
        (define first (car (hash-ref opened 'posts)))
        (check-equal? (hash-ref first 'author) "fixture-author")
        (check-equal? (hash-ref first 'avatarUrl) (string-append base "/avatar/90.png"))
        (check-equal? (hash-ref first 'cookedHtml) "<p>Fixture</p>")
        (check-equal? (hash-ref first 'createdAt) 'null)
        (check-true (hash-ref first 'liked))
        (check-equal? (hash-ref (reader-page "42" 1) 'posts) '())
        (check-equal? (hash-ref (car (reader-search "fixture")) 'id) "42")
        (check-equal? (hash-ref (car (reader-categories)) 'slug) "reading")
        (check-equal? (string->jsexpr (jsexpr->string opened)) opened)
        (check-exn exn:fail:contract? (lambda () (reader-latest 101 #f)))
        (check-exn exn:fail:contract? (lambda () (reader-open "invalid")))
        (check-exn exn:fail:contract? (lambda () (reader-page "42" -1)))))
    (lambda () (delete-directory/files dir))))
