;; Crowdfunding Smart Contract
;; A comprehensive crowdfunding platform built on Stacks

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-UNAUTHORIZED (err u102))
(define-constant ERR-ALREADY-EXISTS (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-CAMPAIGN-ENDED (err u105))
(define-constant ERR-CAMPAIGN-NOT-ENDED (err u106))
(define-constant ERR-GOAL-NOT-MET (err u107))
(define-constant ERR-GOAL-ALREADY-MET (err u108))
(define-constant ERR-ALREADY-WITHDRAWN (err u109))
(define-constant ERR-NO-CONTRIBUTIONS (err u110))
(define-constant ERR-REFUND-NOT-AVAILABLE (err u111))
(define-constant ERR-INVALID-DEADLINE (err u112))
(define-constant ERR-CAMPAIGN-ACTIVE (err u113))
(define-constant ERR-TRANSFER-FAILED (err u114))

;; Data Variables
(define-data-var campaign-counter uint u0)
(define-data-var platform-fee-rate uint u250) ;; 2.5% (250/10000)
(define-data-var min-campaign-duration uint u144) ;; ~1 day in blocks
(define-data-var max-campaign-duration uint u52560) ;; ~1 year in blocks

;; Data Maps
(define-map campaigns uint {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    goal: uint,
    deadline: uint,
    total-raised: uint,
    withdrawn: bool,
    active: bool,
    created-at: uint
})

(define-map contributions {campaign-id: uint, contributor: principal} uint)
(define-map contributor-campaigns principal (list 100 uint))
(define-map campaign-contributors uint (list 500 principal))
(define-map user-total-contributions principal uint)

;; Read-only functions

;; Get campaign details
(define-read-only (get-campaign (campaign-id uint))
    (map-get? campaigns campaign-id)
)

;; Get contribution amount for a user in a specific campaign
(define-read-only (get-contribution (campaign-id uint) (contributor principal))
    (default-to u0 (map-get? contributions {campaign-id: campaign-id, contributor: contributor}))
)

;; Get total contributions made by a user across all campaigns
(define-read-only (get-user-total-contributions (user principal))
    (default-to u0 (map-get? user-total-contributions user))
)

;; Get campaigns a user has contributed to
(define-read-only (get-user-campaigns (user principal))
    (default-to (list) (map-get? contributor-campaigns user))
)

;; Get contributors for a campaign
(define-read-only (get-campaign-contributors (campaign-id uint))
    (default-to (list) (map-get? campaign-contributors campaign-id))
)

;; Check if campaign goal is met
(define-read-only (is-goal-met (campaign-id uint))
    (match (map-get? campaigns campaign-id)
        campaign (>= (get total-raised campaign) (get goal campaign))
        false
    )
)

;; Check if campaign has ended
(define-read-only (has-campaign-ended (campaign-id uint))
    (match (map-get? campaigns campaign-id)
        campaign (>= burn-block-height (get deadline campaign))
        false
    )
)

;; Check if refunds are available
(define-read-only (are-refunds-available (campaign-id uint))
    (and 
        (has-campaign-ended campaign-id)
        (not (is-goal-met campaign-id))
    )
)

;; Get current campaign counter
(define-read-only (get-campaign-counter)
    (var-get campaign-counter)
)

;; Get platform fee rate
(define-read-only (get-platform-fee-rate)
    (var-get platform-fee-rate)
)

;; Calculate platform fee
(define-read-only (calculate-platform-fee (amount uint))
    (/ (* amount (var-get platform-fee-rate)) u10000)
)

;; Get campaign status
(define-read-only (get-campaign-status (campaign-id uint))
    (match (map-get? campaigns campaign-id)
        campaign (some (let 
            (
                (ended (has-campaign-ended campaign-id))
                (goal-met (is-goal-met campaign-id))
            )
            {
                active: (get active campaign),
                ended: ended,
                goal-met: goal-met,
                success: (and ended goal-met),
                refundable: (and ended (not goal-met))
            }
        ))
        none
    )
)

;; Private functions

;; Add contributor to campaign contributors list
(define-private (add-contributor-to-campaign (campaign-id uint) (contributor principal))
    (let 
        (
            (current-contributors (get-campaign-contributors campaign-id))
            (contributor-exists (is-some (index-of current-contributors contributor)))
        )
        (if (not contributor-exists)
            (match (as-max-len? (append current-contributors contributor) u500)
                new-list (begin
                    (map-set campaign-contributors campaign-id new-list)
                    (ok true)
                )
                ERR-NOT-FOUND
            )
            (ok true)
        )
    )
)

;; Add campaign to user's campaign list
(define-private (add-campaign-to-user (user principal) (campaign-id uint))
    (let 
        (
            (current-campaigns (get-user-campaigns user))
            (campaign-exists (is-some (index-of current-campaigns campaign-id)))
        )
        (if (not campaign-exists)
            (match (as-max-len? (append current-campaigns campaign-id) u100)
                new-list (begin
                    (map-set contributor-campaigns user new-list)
                    (ok true)
                )
                ERR-NOT-FOUND
            )
            (ok true)
        )
    )
)

;; Public functions

;; Create a new crowdfunding campaign
(define-public (create-campaign 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (goal uint)
    (duration uint)
)
    (let 
        (
            (campaign-id (+ (var-get campaign-counter) u1))
            (deadline (+ burn-block-height duration))
            (current-block burn-block-height)
        )
        ;; Validate inputs
        (asserts! (> goal u0) ERR-INVALID-AMOUNT)
        (asserts! (>= duration (var-get min-campaign-duration)) ERR-INVALID-DEADLINE)
        (asserts! (<= duration (var-get max-campaign-duration)) ERR-INVALID-DEADLINE)
        (asserts! (> (len title) u0) ERR-INVALID-AMOUNT)
        (asserts! (> (len description) u0) ERR-INVALID-AMOUNT) ;; Fix: Add description validation
        
        ;; Create campaign
        (map-set campaigns campaign-id {
            creator: tx-sender,
            title: title,
            description: description,
            goal: goal,
            deadline: deadline,
            total-raised: u0,
            withdrawn: false,
            active: true,
            created-at: current-block
        })
        
        ;; Update counter
        (var-set campaign-counter campaign-id)
        
        ;; Print event
        (print {
            event: "campaign-created",
            campaign-id: campaign-id,
            creator: tx-sender,
            goal: goal,
            deadline: deadline
        })
        
        (ok campaign-id)
    )
)

;; Contribute to a campaign
(define-public (contribute (campaign-id uint) (amount uint))
    (let 
        (
            (campaign (unwrap! (map-get? campaigns campaign-id) ERR-NOT-FOUND))
            (current-contribution (get-contribution campaign-id tx-sender))
            (new-contribution (+ current-contribution amount))
            (new-total (+ (get total-raised campaign) amount))
            (user-total (get-user-total-contributions tx-sender))
        )
        ;; Validate contribution
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (get active campaign) ERR-CAMPAIGN-ENDED)
        (asserts! (< burn-block-height (get deadline campaign)) ERR-CAMPAIGN-ENDED)
        
        ;; Transfer STX from contributor to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Update contribution maps
        (map-set contributions 
            {campaign-id: campaign-id, contributor: tx-sender} 
            new-contribution)
        
        ;; Update campaign total
        (map-set campaigns campaign-id 
            (merge campaign {total-raised: new-total}))
        
        ;; Update user total contributions
        (map-set user-total-contributions tx-sender (+ user-total amount))
        
        ;; Add to contributor lists
        (try! (add-contributor-to-campaign campaign-id tx-sender))
        (try! (add-campaign-to-user tx-sender campaign-id))
        
        ;; Print event
        (print {
            event: "contribution-made",
            campaign-id: campaign-id,
            contributor: tx-sender,
            amount: amount,
            new-total: new-total
        })
        
        (ok new-contribution)
    )
)

;; Withdraw funds (only by campaign creator after successful campaign)
(define-public (withdraw-funds (campaign-id uint))
    (let 
        (
            (campaign (unwrap! (map-get? campaigns campaign-id) ERR-NOT-FOUND))
            (total-raised (get total-raised campaign))
            (platform-fee (calculate-platform-fee total-raised))
            (creator-amount (- total-raised platform-fee))
        )
        ;; Validate withdrawal
        (asserts! (is-eq tx-sender (get creator campaign)) ERR-UNAUTHORIZED)
        (asserts! (not (get withdrawn campaign)) ERR-ALREADY-WITHDRAWN)
        (asserts! (has-campaign-ended campaign-id) ERR-CAMPAIGN-NOT-ENDED)
        (asserts! (is-goal-met campaign-id) ERR-GOAL-NOT-MET)
        (asserts! (> total-raised u0) ERR-NO-CONTRIBUTIONS)
        
        ;; Mark as withdrawn
        (map-set campaigns campaign-id 
            (merge campaign {withdrawn: true, active: false}))
        
        ;; Transfer funds to creator (minus platform fee)
        (try! (as-contract (stx-transfer? creator-amount tx-sender (get creator campaign))))
        
        ;; Transfer platform fee to contract owner
        (if (> platform-fee u0)
            (try! (as-contract (stx-transfer? platform-fee tx-sender CONTRACT-OWNER)))
            true
        )
        
        ;; Print event
        (print {
            event: "funds-withdrawn",
            campaign-id: campaign-id,
            creator: (get creator campaign),
            amount: creator-amount,
            platform-fee: platform-fee
        })
        
        (ok creator-amount)
    )
)

;; Request refund (only if campaign failed)
(define-public (request-refund (campaign-id uint))
    (let 
        (
            (campaign (unwrap! (map-get? campaigns campaign-id) ERR-NOT-FOUND))
            (contribution (get-contribution campaign-id tx-sender))
            (user-total (get-user-total-contributions tx-sender))
        )
        ;; Validate refund request
        (asserts! (> contribution u0) ERR-NO-CONTRIBUTIONS)
        (asserts! (are-refunds-available campaign-id) ERR-REFUND-NOT-AVAILABLE)
        
        ;; Reset contribution
        (map-delete contributions {campaign-id: campaign-id, contributor: tx-sender})
        
        ;; Update user total contributions
        (map-set user-total-contributions tx-sender (- user-total contribution))
        
        ;; Transfer refund
        (try! (as-contract (stx-transfer? contribution tx-sender tx-sender)))
        
        ;; Print event
        (print {
            event: "refund-processed",
            campaign-id: campaign-id,
            contributor: tx-sender,
            amount: contribution
        })
        
        (ok contribution)
    )
)

;; Cancel campaign (only by creator before any contributions)
(define-public (cancel-campaign (campaign-id uint))
    (let 
        (
            (campaign (unwrap! (map-get? campaigns campaign-id) ERR-NOT-FOUND))
        )
        ;; Validate cancellation
        (asserts! (is-eq tx-sender (get creator campaign)) ERR-UNAUTHORIZED)
        (asserts! (is-eq (get total-raised campaign) u0) ERR-CAMPAIGN-ACTIVE)
        (asserts! (get active campaign) ERR-CAMPAIGN-ENDED)
        
        ;; Deactivate campaign
        (map-set campaigns campaign-id 
            (merge campaign {active: false}))
        
        ;; Print event
        (print {
            event: "campaign-cancelled",
            campaign-id: campaign-id,
            creator: tx-sender
        })
        
        (ok true)
    )
)

;; Admin functions

;; Update platform fee rate (only contract owner)
(define-public (set-platform-fee-rate (new-rate uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (asserts! (<= new-rate u1000) ERR-INVALID-AMOUNT) ;; Max 10%
        (var-set platform-fee-rate new-rate)
        (print {event: "platform-fee-updated", new-rate: new-rate})
        (ok true)
    )
)

;; Update minimum campaign duration
(define-public (set-min-campaign-duration (new-duration uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (asserts! (> new-duration u0) ERR-INVALID-AMOUNT)
        (var-set min-campaign-duration new-duration)
        (ok true)
    )
)

;; Update maximum campaign duration  
(define-public (set-max-campaign-duration (new-duration uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (asserts! (> new-duration (var-get min-campaign-duration)) ERR-INVALID-AMOUNT)
        (var-set max-campaign-duration new-duration)
        (ok true)
    )
)

;; Emergency pause campaign (only contract owner)
(define-public (emergency-pause-campaign (campaign-id uint))
    (begin
        ;; Fix: Validate ownership first, then validate campaign exists
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        ;; Fix: Validate campaign-id is within valid range
        (asserts! (> campaign-id u0) ERR-INVALID-AMOUNT)
        (asserts! (<= campaign-id (var-get campaign-counter)) ERR-NOT-FOUND)
        (let 
            (
                (campaign (unwrap! (map-get? campaigns campaign-id) ERR-NOT-FOUND))
                (updated-campaign (merge campaign {active: false}))
            )
            ;; Fix: Use validated campaign data in a safer way
            (map-set campaigns campaign-id updated-campaign)
            (print {event: "campaign-emergency-paused", campaign-id: campaign-id})
            (ok true)
        )
    )
)