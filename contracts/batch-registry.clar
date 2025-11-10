;; Batch Registry Contract
;; Anchors batch metadata and retail distribution roots

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-params (err u104))
(define-constant err-batch-expired (err u105))
(define-constant err-batch-recalled (err u106))

;; Data Variables
(define-data-var total-batches uint u0)
(define-data-var total-manufacturers uint u0)

;; Data Maps

;; Batch registry with complete metadata
(define-map batches
    { batch-id: (string-ascii 64) }
    {
        manufacturer: principal,
        product-name: (string-utf8 100),
        production-date: uint,
        production-facility: (string-utf8 100),
        expiration-date: uint,
        distribution-root: (buff 32),
        ingredients-hash: (buff 32),
        quantity: uint,
        registered-at: uint,
        active: bool
    }
)

;; Manufacturer registry
(define-map manufacturers
    { manufacturer: principal }
    {
        name: (string-utf8 100),
        registered-at: uint,
        total-batches: uint,
        active: bool
    }
)

;; Retailer authorization per batch
(define-map batch-retailers
    { batch-id: (string-ascii 64), retailer: principal }
    { authorized: bool, added-at: uint }
)

;; Batch distribution updates log
(define-map distribution-updates
    { batch-id: (string-ascii 64), update-index: uint }
    {
        distribution-root: (buff 32),
        updated-by: principal,
        updated-at: uint
    }
)

;; Track distribution update count per batch
(define-map batch-update-count
    { batch-id: (string-ascii 64) }
    { count: uint }
)

;; Batch status flags (for recall integration)
(define-map batch-flags
    { batch-id: (string-ascii 64) }
    { recalled: bool, recall-date: (optional uint) }
)

;; Public Functions

;; Register a new manufacturer
(define-public (register-manufacturer (name (string-utf8 100)))
    (begin
        (asserts! (is-none (map-get? manufacturers { manufacturer: tx-sender })) err-already-exists)
        
        (map-set manufacturers
            { manufacturer: tx-sender }
            {
                name: name,
                registered-at: stacks-block-height,
                total-batches: u0,
                active: true
            }
        )
        
        (var-set total-manufacturers (+ (var-get total-manufacturers) u1))
        (ok true)
    )
)

;; Register a new batch
(define-public (register-batch
    (batch-id (string-ascii 64))
    (product-name (string-utf8 100))
    (production-date uint)
    (production-facility (string-utf8 100))
    (expiration-date uint)
    (distribution-root (buff 32))
    (ingredients-hash (buff 32))
    (quantity uint))
    (let
        (
            (manufacturer-data (unwrap! (map-get? manufacturers { manufacturer: tx-sender }) err-unauthorized))
        )
        (asserts! (get active manufacturer-data) err-unauthorized)
        (asserts! (is-none (map-get? batches { batch-id: batch-id })) err-already-exists)
        (asserts! (> quantity u0) err-invalid-params)
        (asserts! (> expiration-date production-date) err-invalid-params)
        (asserts! (> expiration-date stacks-block-height) err-invalid-params)
        
        (map-set batches
            { batch-id: batch-id }
            {
                manufacturer: tx-sender,
                product-name: product-name,
                production-date: production-date,
                production-facility: production-facility,
                expiration-date: expiration-date,
                distribution-root: distribution-root,
                ingredients-hash: ingredients-hash,
                quantity: quantity,
                registered-at: stacks-block-height,
                active: true
            }
        )
        
        ;; Initialize batch flags
        (map-set batch-flags
            { batch-id: batch-id }
            { recalled: false, recall-date: none }
        )
        
        ;; Initialize update count
        (map-set batch-update-count
            { batch-id: batch-id }
            { count: u0 }
        )
        
        ;; Update manufacturer stats
        (map-set manufacturers
            { manufacturer: tx-sender }
            (merge manufacturer-data { total-batches: (+ (get total-batches manufacturer-data) u1) })
        )
        
        (var-set total-batches (+ (var-get total-batches) u1))
        (ok true)
    )
)

;; Update distribution root
(define-public (update-distribution (batch-id (string-ascii 64)) (new-distribution-root (buff 32)))
    (let
        (
            (batch (unwrap! (map-get? batches { batch-id: batch-id }) err-not-found))
            (update-count-data (unwrap! (map-get? batch-update-count { batch-id: batch-id }) err-not-found))
            (update-index (get count update-count-data))
        )
        (asserts! (is-eq tx-sender (get manufacturer batch)) err-unauthorized)
        (asserts! (get active batch) err-batch-recalled)
        
        ;; Update batch distribution root
        (map-set batches
            { batch-id: batch-id }
            (merge batch { distribution-root: new-distribution-root })
        )
        
        ;; Log the update
        (map-set distribution-updates
            { batch-id: batch-id, update-index: update-index }
            {
                distribution-root: new-distribution-root,
                updated-by: tx-sender,
                updated-at: stacks-block-height
            }
        )
        
        ;; Increment update count
        (map-set batch-update-count
            { batch-id: batch-id }
            { count: (+ update-index u1) }
        )
        
        (ok true)
    )
)

;; Set batch expiration date
(define-public (set-batch-expiration (batch-id (string-ascii 64)) (new-expiration uint))
    (let
        (
            (batch (unwrap! (map-get? batches { batch-id: batch-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get manufacturer batch)) err-unauthorized)
        (asserts! (> new-expiration stacks-block-height) err-invalid-params)
        
        (map-set batches
            { batch-id: batch-id }
            (merge batch { expiration-date: new-expiration })
        )
        (ok true)
    )
)

;; Add authorized retailer for a batch
(define-public (add-retailer (batch-id (string-ascii 64)) (retailer principal))
    (let
        (
            (batch (unwrap! (map-get? batches { batch-id: batch-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get manufacturer batch)) err-unauthorized)
        
        (map-set batch-retailers
            { batch-id: batch-id, retailer: retailer }
            { authorized: true, added-at: stacks-block-height }
        )
        (ok true)
    )
)

;; Remove retailer authorization
(define-public (remove-retailer (batch-id (string-ascii 64)) (retailer principal))
    (let
        (
            (batch (unwrap! (map-get? batches { batch-id: batch-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender (get manufacturer batch)) err-unauthorized)
        
        (map-set batch-retailers
            { batch-id: batch-id, retailer: retailer }
            { authorized: false, added-at: stacks-block-height }
        )
        (ok true)
    )
)

;; Deactivate manufacturer
(define-public (deactivate-manufacturer)
    (let
        (
            (manufacturer-data (unwrap! (map-get? manufacturers { manufacturer: tx-sender }) err-not-found))
        )
        (map-set manufacturers
            { manufacturer: tx-sender }
            (merge manufacturer-data { active: false })
        )
        (ok true)
    )
)

;; Flag batch as recalled (called by recall-enforcer contract or owner)
(define-public (flag-batch-recalled (batch-id (string-ascii 64)))
    (let
        (
            (batch (unwrap! (map-get? batches { batch-id: batch-id }) err-not-found))
        )
        (asserts! (or (is-eq tx-sender contract-owner) (is-eq tx-sender (get manufacturer batch))) err-unauthorized)
        
        (map-set batch-flags
            { batch-id: batch-id }
            { recalled: true, recall-date: (some stacks-block-height) }
        )
        
        (map-set batches
            { batch-id: batch-id }
            (merge batch { active: false })
        )
        (ok true)
    )
)

;; Read-only Functions

;; Get complete batch information
(define-read-only (get-batch (batch-id (string-ascii 64)))
    (map-get? batches { batch-id: batch-id })
)

;; Get batch metadata
(define-read-only (get-batch-metadata (batch-id (string-ascii 64)))
    (match (map-get? batches { batch-id: batch-id })
        batch (ok {
            product-name: (get product-name batch),
            production-date: (get production-date batch),
            production-facility: (get production-facility batch),
            manufacturer: (get manufacturer batch)
        })
        err-not-found
    )
)

;; Check if batch is valid (not expired and not recalled)
(define-read-only (is-batch-valid (batch-id (string-ascii 64)))
    (match (map-get? batches { batch-id: batch-id })
        batch
        (let
            (
                (flags (default-to { recalled: false, recall-date: none } (map-get? batch-flags { batch-id: batch-id })))
            )
            (and
                (get active batch)
                (not (get recalled flags))
                (<= stacks-block-height (get expiration-date batch))
            )
        )
        false
    )
)

;; Get distribution root
(define-read-only (get-distribution-root (batch-id (string-ascii 64)))
    (match (map-get? batches { batch-id: batch-id })
        batch (ok (get distribution-root batch))
        err-not-found
    )
)

;; Check if batch is registered
(define-read-only (is-batch-registered (batch-id (string-ascii 64)))
    (is-some (map-get? batches { batch-id: batch-id }))
)

;; Get manufacturer info
(define-read-only (get-manufacturer (manufacturer principal))
    (map-get? manufacturers { manufacturer: manufacturer })
)

;; Check if retailer is authorized for batch
(define-read-only (is-retailer-authorized (batch-id (string-ascii 64)) (retailer principal))
    (match (map-get? batch-retailers { batch-id: batch-id, retailer: retailer })
        retailer-data (get authorized retailer-data)
        false
    )
)

;; Get batch flags
(define-read-only (get-batch-flags (batch-id (string-ascii 64)))
    (map-get? batch-flags { batch-id: batch-id })
)

;; Check if batch is recalled
(define-read-only (is-batch-recalled (batch-id (string-ascii 64)))
    (match (map-get? batch-flags { batch-id: batch-id })
        flags (get recalled flags)
        false
    )
)

;; Get distribution update history
(define-read-only (get-distribution-update (batch-id (string-ascii 64)) (update-index uint))
    (map-get? distribution-updates { batch-id: batch-id, update-index: update-index })
)

;; Get total batches
(define-read-only (get-total-batches)
    (ok (var-get total-batches))
)

;; Get total manufacturers
(define-read-only (get-total-manufacturers)
    (ok (var-get total-manufacturers))
)

;; Get batch update count
(define-read-only (get-batch-update-count (batch-id (string-ascii 64)))
    (match (map-get? batch-update-count { batch-id: batch-id })
        count-data (ok (get count count-data))
        (ok u0)
    )
)

