;; Recall Enforcer Contract
;; Flags affected batches and processes refund claims

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-already-claimed (err u203))
(define-constant err-batch-not-recalled (err u204))
(define-constant err-invalid-proof (err u205))
(define-constant err-claim-expired (err u206))
(define-constant err-insufficient-funds (err u207))
(define-constant err-invalid-params (err u208))
(define-constant err-batch-not-found (err u209))

;; Claim window (blocks)
(define-constant claim-window u14400) ;; ~100 days

;; Data Variables
(define-data-var total-recalls uint u0)
(define-data-var total-claims uint u0)
(define-data-var total-refunded uint u0)
(define-data-var refund-pool uint u0)

;; Data Maps

;; Recall registry
(define-map recalls
    { recall-id: uint }
    {
        batch-id: (string-ascii 64),
        initiated-by: principal,
        reason: (string-utf8 200),
        severity-level: uint,
        recall-date: uint,
        claim-deadline: uint,
        active: bool
    }
)

;; Batch to recall ID mapping
(define-map batch-recalls
    { batch-id: (string-ascii 64) }
    { recall-id: uint, recalled: bool }
)

;; Refund claims
(define-map claims
    { claim-id: uint }
    {
        recall-id: uint,
        batch-id: (string-ascii 64),
        claimant: principal,
        purchase-proof: (buff 32),
        refund-amount: uint,
        submitted-at: uint,
        status: (string-ascii 20),
        processed-at: (optional uint)
    }
)

;; Track claims by consumer and batch (prevent duplicates)
(define-map consumer-batch-claims
    { consumer: principal, batch-id: (string-ascii 64) }
    { claimed: bool, claim-id: uint }
)

;; Recall statistics
(define-map recall-stats
    { recall-id: uint }
    {
        total-claims: uint,
        total-refunded: uint,
        claims-processed: uint
    }
)

;; Authorized recall authorities
(define-map recall-authorities
    { authority: principal }
    { authorized: bool, added-at: uint }
)

;; Public Functions

;; Add recall authority
(define-public (add-recall-authority (authority principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set recall-authorities
            { authority: authority }
            { authorized: true, added-at: stacks-block-height }
        )
        (ok true)
    )
)

;; Remove recall authority
(define-public (remove-recall-authority (authority principal))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        
        (map-set recall-authorities
            { authority: authority }
            { authorized: false, added-at: stacks-block-height }
        )
        (ok true)
    )
)

;; Flag a batch for recall
(define-public (flag-recall 
    (batch-id (string-ascii 64))
    (reason (string-utf8 200))
    (severity-level uint))
    (let
        (
            (recall-id (var-get total-recalls))
        )
        ;; Check authorization
        (asserts! (or 
            (is-eq tx-sender contract-owner)
            (is-recall-authority tx-sender)) 
            err-unauthorized)
        
        ;; Check if already recalled
        (asserts! (not (is-batch-recalled batch-id)) err-already-claimed)
        
        ;; Create recall record
        (map-set recalls
            { recall-id: recall-id }
            {
                batch-id: batch-id,
                initiated-by: tx-sender,
                reason: reason,
                severity-level: severity-level,
                recall-date: stacks-block-height,
                claim-deadline: (+ stacks-block-height claim-window),
                active: true
            }
        )
        
        ;; Map batch to recall
        (map-set batch-recalls
            { batch-id: batch-id }
            { recall-id: recall-id, recalled: true }
        )
        
        ;; Initialize recall stats
        (map-set recall-stats
            { recall-id: recall-id }
            { total-claims: u0, total-refunded: u0, claims-processed: u0 }
        )
        
        (var-set total-recalls (+ recall-id u1))
        (ok recall-id)
    )
)

;; Submit a refund claim
(define-public (submit-claim
    (batch-id (string-ascii 64))
    (purchase-proof (buff 32))
    (refund-amount uint))
    (let
        (
            (batch-recall-data (unwrap! (map-get? batch-recalls { batch-id: batch-id }) err-batch-not-recalled))
            (recall-id (get recall-id batch-recall-data))
            (recall-data (unwrap! (map-get? recalls { recall-id: recall-id }) err-not-found))
            (claim-id (var-get total-claims))
        )
        ;; Verify batch is recalled
        (asserts! (get recalled batch-recall-data) err-batch-not-recalled)
        (asserts! (get active recall-data) err-batch-not-recalled)
        
        ;; Check claim deadline
        (asserts! (<= stacks-block-height (get claim-deadline recall-data)) err-claim-expired)
        
        ;; Check for duplicate claims
        (asserts! (not (has-consumer-claimed tx-sender batch-id)) err-already-claimed)
        
        ;; Validate refund amount
        (asserts! (> refund-amount u0) err-invalid-params)
        
        ;; Create claim record
        (map-set claims
            { claim-id: claim-id }
            {
                recall-id: recall-id,
                batch-id: batch-id,
                claimant: tx-sender,
                purchase-proof: purchase-proof,
                refund-amount: refund-amount,
                submitted-at: stacks-block-height,
                status: "pending",
                processed-at: none
            }
        )
        
        ;; Mark consumer as having claimed
        (map-set consumer-batch-claims
            { consumer: tx-sender, batch-id: batch-id }
            { claimed: true, claim-id: claim-id }
        )
        
        ;; Update recall stats
        (update-recall-claim-stats recall-id)
        
        (var-set total-claims (+ claim-id u1))
        (ok claim-id)
    )
)

;; Process a claim (simplified - in production would verify proof)
(define-public (process-claim (claim-id uint) (approved bool))
    (let
        (
            (claim (unwrap! (map-get? claims { claim-id: claim-id }) err-not-found))
            (recall-id (get recall-id claim))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-eq (get status claim) "pending") err-invalid-params)
        
        (if approved
            (begin
                ;; Process refund
                (asserts! (>= (var-get refund-pool) (get refund-amount claim)) err-insufficient-funds)
                
                ;; Update claim status
                (map-set claims
                    { claim-id: claim-id }
                    (merge claim {
                        status: "approved",
                        processed-at: (some stacks-block-height)
                    })
                )
                
                ;; Update pool and totals
                (var-set refund-pool (- (var-get refund-pool) (get refund-amount claim)))
                (var-set total-refunded (+ (var-get total-refunded) (get refund-amount claim)))
                
                ;; Update recall stats
                (update-recall-refund-stats recall-id (get refund-amount claim))
                
                ;; Transfer refund (simplified)
                (ok true)
            )
            (begin
                ;; Reject claim
                (map-set claims
                    { claim-id: claim-id }
                    (merge claim {
                        status: "rejected",
                        processed-at: (some stacks-block-height)
                    })
                )
                (ok false)
            )
        )
    )
)

;; Fund the refund pool
(define-public (fund-refund-pool (amount uint))
    (begin
        (asserts! (> amount u0) err-invalid-params)
        (var-set refund-pool (+ (var-get refund-pool) amount))
        (ok true)
    )
)

;; Close a recall
(define-public (close-recall (recall-id uint))
    (let
        (
            (recall-data (unwrap! (map-get? recalls { recall-id: recall-id }) err-not-found))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (get active recall-data) err-invalid-params)
        
        (map-set recalls
            { recall-id: recall-id }
            (merge recall-data { active: false })
        )
        (ok true)
    )
)

;; Private Functions

;; Update recall claim statistics
(define-private (update-recall-claim-stats (recall-id uint))
    (match (map-get? recall-stats { recall-id: recall-id })
        stats
        (map-set recall-stats
            { recall-id: recall-id }
            (merge stats { total-claims: (+ (get total-claims stats) u1) })
        )
        (map-set recall-stats
            { recall-id: recall-id }
            { total-claims: u1, total-refunded: u0, claims-processed: u0 }
        )
    )
)

;; Update recall refund statistics
(define-private (update-recall-refund-stats (recall-id uint) (amount uint))
    (match (map-get? recall-stats { recall-id: recall-id })
        stats
        (map-set recall-stats
            { recall-id: recall-id }
            (merge stats {
                total-refunded: (+ (get total-refunded stats) amount),
                claims-processed: (+ (get claims-processed stats) u1)
            })
        )
        (map-set recall-stats
            { recall-id: recall-id }
            { total-claims: u0, total-refunded: amount, claims-processed: u1 }
        )
    )
)

;; Read-only Functions

;; Check if batch is recalled
(define-read-only (is-batch-recalled (batch-id (string-ascii 64)))
    (match (map-get? batch-recalls { batch-id: batch-id })
        recall-data (get recalled recall-data)
        false
    )
)

;; Get recall information
(define-read-only (get-recall-info (recall-id uint))
    (map-get? recalls { recall-id: recall-id })
)

;; Get recall ID for batch
(define-read-only (get-batch-recall-id (batch-id (string-ascii 64)))
    (match (map-get? batch-recalls { batch-id: batch-id })
        recall-data (ok (get recall-id recall-data))
        err-not-found
    )
)

;; Get claim details
(define-read-only (get-claim (claim-id uint))
    (map-get? claims { claim-id: claim-id })
)

;; Check if consumer has claimed for batch
(define-read-only (has-consumer-claimed (consumer principal) (batch-id (string-ascii 64)))
    (match (map-get? consumer-batch-claims { consumer: consumer, batch-id: batch-id })
        claim-data (get claimed claim-data)
        false
    )
)

;; Get consumer's claim ID for batch
(define-read-only (get-consumer-claim-id (consumer principal) (batch-id (string-ascii 64)))
    (match (map-get? consumer-batch-claims { consumer: consumer, batch-id: batch-id })
        claim-data (ok (get claim-id claim-data))
        err-not-found
    )
)

;; Get recall statistics
(define-read-only (get-recall-stats (recall-id uint))
    (map-get? recall-stats { recall-id: recall-id })
)

;; Check if principal is recall authority
(define-read-only (is-recall-authority (authority principal))
    (match (map-get? recall-authorities { authority: authority })
        auth-data (get authorized auth-data)
        false
    )
)

;; Get total recalls
(define-read-only (get-total-recalls)
    (ok (var-get total-recalls))
)

;; Get total claims
(define-read-only (get-total-claims)
    (ok (var-get total-claims))
)

;; Get total refunded
(define-read-only (get-total-refunded)
    (ok (var-get total-refunded))
)

;; Get refund pool balance
(define-read-only (get-refund-pool)
    (ok (var-get refund-pool))
)

;; Check if claim can be submitted
(define-read-only (can-submit-claim (batch-id (string-ascii 64)) (consumer principal))
    (match (map-get? batch-recalls { batch-id: batch-id })
        batch-recall-data
        (match (map-get? recalls { recall-id: (get recall-id batch-recall-data) })
            recall-data
            (ok (and
                (get recalled batch-recall-data)
                (get active recall-data)
                (<= stacks-block-height (get claim-deadline recall-data))
                (not (has-consumer-claimed consumer batch-id))
            ))
            (ok false)
        )
        (ok false)
    )
)

