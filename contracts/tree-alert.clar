;; Basic Phone Tree Alert System
;; Emergency communication with priority levels and confirmation tracking

;; Error codes
(define-constant err-unauthorized (err u100))
(define-constant err-invalid-priority (err u101))
(define-constant err-alert-not-found (err u102))
(define-constant err-already-confirmed (err u103))

;; Data variables
(define-data-var contract-owner principal tx-sender)
(define-data-var alert-counter uint u0)

;; Data maps
(define-map alerts
    { alert-id: uint }
    {
        message: (string-ascii 500),
        priority: uint,
        created-at: uint,
        created-by: principal
    }
)

(define-map confirmations
    { alert-id: uint, recipient: principal }
    { confirmed-at: uint }
)

(define-map authorized-senders principal bool)

;; Authorization functions
(define-public (add-authorized-sender (sender principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) err-unauthorized)
        (ok (map-set authorized-senders sender true))
    )
)

(define-public (remove-authorized-sender (sender principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) err-unauthorized)
        (ok (map-delete authorized-senders sender))
    )
)

;; Core alert functions
(define-public (broadcast-alert (message (string-ascii 500)) (priority uint))
    (let
        (
            (alert-id (+ (var-get alert-counter) u1))
            (is-owner (is-eq tx-sender (var-get contract-owner)))
            (is-authorized (default-to false (map-get? authorized-senders tx-sender)))
        )
        (asserts! (or is-owner is-authorized) err-unauthorized)
        (asserts! (and (>= priority u1) (<= priority u5)) err-invalid-priority)

        (map-set alerts
            { alert-id: alert-id }
            {
                message: message,
                priority: priority,
                created-at: stacks-block-height,
                created-by: tx-sender
            }
        )
        (var-set alert-counter alert-id)
        (ok alert-id)
    )
)

(define-public (confirm-receipt (alert-id uint))
    (let
        (
            (alert (unwrap! (map-get? alerts { alert-id: alert-id }) err-alert-not-found))
            (existing-confirmation (map-get? confirmations { alert-id: alert-id, recipient: tx-sender }))
        )
        (asserts! (is-none existing-confirmation) err-already-confirmed)

        (map-set confirmations
            { alert-id: alert-id, recipient: tx-sender }
            { confirmed-at: stacks-block-height }
        )
        (ok true)
    )
)

;; Read-only functions
(define-read-only (get-alert (alert-id uint))
    (map-get? alerts { alert-id: alert-id })
)

(define-read-only (get-confirmation (alert-id uint) (recipient principal))
    (map-get? confirmations { alert-id: alert-id, recipient: recipient })
)

(define-read-only (is-authorized-sender (sender principal))
    (or
        (is-eq sender (var-get contract-owner))
        (default-to false (map-get? authorized-senders sender))
    )
)

(define-read-only (get-alert-count)
    (var-get alert-counter)
)

;; Initialize contract owner as authorized sender
(map-set authorized-senders (var-get contract-owner) true)
