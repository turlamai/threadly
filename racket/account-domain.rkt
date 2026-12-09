#lang racket/base
;; Account status only: never expose credentials or stale signed-out identity.
(require "auth.rkt")
(provide account-status-json)
(define (account-status-json)
  (define signed-in? (auth-signed-in?))
  (hasheq 'status (if signed-in? "in" "out")
          'username (if signed-in? (or (auth-username) "") "")))
