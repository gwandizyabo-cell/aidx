;; AidX - Blockchain Refugee Aid Wallet
;; Direct verified donations to refugees with transparent tracking

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-not-verified (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-withdrawal-limit (err u106))
(define-constant err-unauthorized (err u107))
(define-constant err-paused (err u108))
(define-constant err-invalid-status (err u109))

;; Daily withdrawal limit (10 STX in microSTX)
(define-constant daily-withdrawal-limit u10000000)

;; Data Variables
(define-data-var contract-paused bool false)
(define-data-var total-refugees uint u0)
(define-data-var total-donations uint u0)
(define-data-var community-pool-balance uint u0)
(define-data-var total-verified-refugees uint u0)

;; Data Maps

;; Refugee profile storage
(define-map refugees
  { refugee-id: uint }
  {
    wallet: principal,
    verified: bool,
    registration-block: uint,
    total-received: uint,
    total-withdrawn: uint,
    last-withdrawal-block: uint,
    daily-withdrawn: uint,
    active: bool
  }
)

;; Reverse lookup: wallet to refugee ID
(define-map wallet-to-refugee
  { wallet: principal }
  { refugee-id: uint }
)

;; Donation records
(define-map donations
  { donation-id: uint }
  {
    donor: principal,
    refugee-id: uint,
    amount: uint,
    block-height: uint,
    donation-type: (string-ascii 20)
  }
)

;; Donor contribution tracking per refugee
(define-map donor-contributions
  { donor: principal, refugee-id: uint }
  { total-donated: uint, donation-count: uint }
)

;; Withdrawal history
(define-map withdrawals
  { withdrawal-id: uint }
  {
    refugee-id: uint,
    amount: uint,
    block-height: uint,
    recipient: principal
  }
)

;; Verification requests
(define-map verification-requests
  { refugee-id: uint }
  {
    requester: principal,
    requested-at: uint,
    status: (string-ascii 20)
  }
)

;; Counter for unique IDs
(define-data-var donation-counter uint u0)
(define-data-var withdrawal-counter uint u0)

;; Read-only functions

(define-read-only (get-refugee-info (refugee-id uint))
  (ok (map-get? refugees { refugee-id: refugee-id }))
)

(define-read-only (get-refugee-by-wallet (wallet principal))
  (match (map-get? wallet-to-refugee { wallet: wallet })
    refugee-data (ok (some refugee-data))
    (ok none)
  )
)

(define-read-only (get-donation-info (donation-id uint))
  (ok (map-get? donations { donation-id: donation-id }))
)

(define-read-only (get-donor-contributions (donor principal) (refugee-id uint))
  (ok (map-get? donor-contributions { donor: donor, refugee-id: refugee-id }))
)

(define-read-only (get-withdrawal-info (withdrawal-id uint))
  (ok (map-get? withdrawals { withdrawal-id: withdrawal-id }))
)

(define-read-only (get-community-pool-balance)
  (ok (var-get community-pool-balance))
)

(define-read-only (get-total-refugees)
  (ok (var-get total-refugees))
)

(define-read-only (get-total-verified-refugees)
  (ok (var-get total-verified-refugees))
)

(define-read-only (get-total-donations)
  (ok (var-get total-donations))
)

(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

(define-read-only (get-verification-request (refugee-id uint))
  (ok (map-get? verification-requests { refugee-id: refugee-id }))
)

(define-read-only (calculate-available-withdrawal (refugee-id uint))
  (match (map-get? refugees { refugee-id: refugee-id })
    refugee
    (let
      (
        (blocks-since-last (- stacks-block-height (get last-withdrawal-block refugee)))
        (daily-reset (>= blocks-since-last u144)) ;; Approximately 1 day in blocks
        (current-daily-withdrawn (if daily-reset u0 (get daily-withdrawn refugee)))
        (remaining-daily (if (>= daily-withdrawal-limit current-daily-withdrawn)
                           (- daily-withdrawal-limit current-daily-withdrawn)
                           u0))
        (available-balance (- (get total-received refugee) (get total-withdrawn refugee)))
      )
      (ok (if (< remaining-daily available-balance) remaining-daily available-balance))
    )
    err-not-found
  )
)

;; Public functions

;; Register a new refugee
(define-public (register-refugee (refugee-id uint))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (is-none (map-get? refugees { refugee-id: refugee-id })) err-already-exists)
    (asserts! (is-none (map-get? wallet-to-refugee { wallet: caller })) err-already-exists)
    
    (map-set refugees
      { refugee-id: refugee-id }
      {
        wallet: caller,
        verified: false,
        registration-block: stacks-block-height,
        total-received: u0,
        total-withdrawn: u0,
        last-withdrawal-block: u0,
        daily-withdrawn: u0,
        active: true
      }
    )
    
    (map-set wallet-to-refugee
      { wallet: caller }
      { refugee-id: refugee-id }
    )
    
    (var-set total-refugees (+ (var-get total-refugees) u1))
    (ok true)
  )
)

;; Request verification
(define-public (request-verification (refugee-id uint))
  (let
    (
      (caller tx-sender)
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (match (map-get? refugees { refugee-id: refugee-id })
      refugee
      (begin
        (asserts! (is-eq (get wallet refugee) caller) err-unauthorized)
        (map-set verification-requests
          { refugee-id: refugee-id }
          {
            requester: caller,
            requested-at: stacks-block-height,
            status: "pending"
          }
        )
        (ok true)
      )
      err-not-found
    )
  )
)

;; Verify a refugee (admin only)
(define-public (verify-refugee (refugee-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? refugees { refugee-id: refugee-id })
      refugee
      (begin
        (map-set refugees
          { refugee-id: refugee-id }
          (merge refugee { verified: true })
        )
        (map-set verification-requests
          { refugee-id: refugee-id }
          {
            requester: (get wallet refugee),
            requested-at: stacks-block-height,
            status: "approved"
          }
        )
        (var-set total-verified-refugees (+ (var-get total-verified-refugees) u1))
        (ok true)
      )
      err-not-found
    )
  )
)

;; Revoke verification (admin only)
(define-public (revoke-verification (refugee-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? refugees { refugee-id: refugee-id })
      refugee
      (begin
        (asserts! (get verified refugee) err-not-verified)
        (map-set refugees
          { refugee-id: refugee-id }
          (merge refugee { verified: false })
        )
        (var-set total-verified-refugees (- (var-get total-verified-refugees) u1))
        (ok true)
      )
      err-not-found
    )
  )
)

;; Donate to a specific refugee
(define-public (donate-to-refugee (refugee-id uint) (amount uint))
  (let
    (
      (donor tx-sender)
      (donation-id (var-get donation-counter))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (> amount u0) err-invalid-amount)
    
    (match (map-get? refugees { refugee-id: refugee-id })
      refugee
      (begin
        (asserts! (get active refugee) err-not-found)
        (try! (stx-transfer? amount donor (as-contract tx-sender)))
        
        ;; Update refugee balance
        (map-set refugees
          { refugee-id: refugee-id }
          (merge refugee { total-received: (+ (get total-received refugee) amount) })
        )
        
        ;; Record donation
        (map-set donations
          { donation-id: donation-id }
          {
            donor: donor,
            refugee-id: refugee-id,
            amount: amount,
            block-height: stacks-block-height,
            donation-type: "direct"
          }
        )
        
        ;; Update donor contributions
        (match (map-get? donor-contributions { donor: donor, refugee-id: refugee-id })
          existing
          (map-set donor-contributions
            { donor: donor, refugee-id: refugee-id }
            {
              total-donated: (+ (get total-donated existing) amount),
              donation-count: (+ (get donation-count existing) u1)
            }
          )
          (map-set donor-contributions
            { donor: donor, refugee-id: refugee-id }
            { total-donated: amount, donation-count: u1 }
          )
        )
        
        (var-set donation-counter (+ donation-id u1))
        (var-set total-donations (+ (var-get total-donations) amount))
        (ok donation-id)
      )
      err-not-found
    )
  )
)

;; Donate to community pool
(define-public (donate-to-pool (amount uint))
  (let
    (
      (donor tx-sender)
      (donation-id (var-get donation-counter))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (> amount u0) err-invalid-amount)
    
    (try! (stx-transfer? amount donor (as-contract tx-sender)))
    
    ;; Update pool balance
    (var-set community-pool-balance (+ (var-get community-pool-balance) amount))
    
    ;; Record donation
    (map-set donations
      { donation-id: donation-id }
      {
        donor: donor,
        refugee-id: u0, ;; 0 indicates pool donation
        amount: amount,
        block-height: stacks-block-height,
        donation-type: "pool"
      }
    )
    
    (var-set donation-counter (+ donation-id u1))
    (var-set total-donations (+ (var-get total-donations) amount))
    (ok donation-id)
  )
)

;; Withdraw funds (verified refugees only)
(define-public (withdraw-funds (amount uint))
  (let
    (
      (caller tx-sender)
      (withdrawal-id (var-get withdrawal-counter))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (> amount u0) err-invalid-amount)
    
    (match (map-get? wallet-to-refugee { wallet: caller })
      refugee-data
      (let
        (
          (refugee-id (get refugee-id refugee-data))
        )
        (match (map-get? refugees { refugee-id: refugee-id })
          refugee
          (let
            (
              (available-balance (- (get total-received refugee) (get total-withdrawn refugee)))
              (blocks-since-last (- stacks-block-height (get last-withdrawal-block refugee)))
              (daily-reset (>= blocks-since-last u144))
              (current-daily-withdrawn (if daily-reset u0 (get daily-withdrawn refugee)))
              (new-daily-withdrawn (+ current-daily-withdrawn amount))
            )
            (asserts! (get verified refugee) err-not-verified)
            (asserts! (get active refugee) err-unauthorized)
            (asserts! (<= amount available-balance) err-insufficient-funds)
            (asserts! (<= new-daily-withdrawn daily-withdrawal-limit) err-withdrawal-limit)
            
            (try! (as-contract (stx-transfer? amount tx-sender caller)))
            
            ;; Update refugee record
            (map-set refugees
              { refugee-id: refugee-id }
              (merge refugee {
                total-withdrawn: (+ (get total-withdrawn refugee) amount),
                last-withdrawal-block: stacks-block-height,
                daily-withdrawn: new-daily-withdrawn
              })
            )
            
            ;; Record withdrawal
            (map-set withdrawals
              { withdrawal-id: withdrawal-id }
              {
                refugee-id: refugee-id,
                amount: amount,
                block-height: stacks-block-height,
                recipient: caller
              }
            )
            
            (var-set withdrawal-counter (+ withdrawal-id u1))
            (ok withdrawal-id)
          )
          err-not-found
        )
      )
      err-not-found
    )
  )
)

;; Distribute from pool to verified refugee (admin only)
(define-public (distribute-from-pool (refugee-id uint) (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (<= amount (var-get community-pool-balance)) err-insufficient-funds)
    
    (match (map-get? refugees { refugee-id: refugee-id })
      refugee
      (begin
        (asserts! (get verified refugee) err-not-verified)
        (asserts! (get active refugee) err-not-found)
        
        ;; Update refugee balance
        (map-set refugees
          { refugee-id: refugee-id }
          (merge refugee { total-received: (+ (get total-received refugee) amount) })
        )
        
        ;; Decrease pool balance
        (var-set community-pool-balance (- (var-get community-pool-balance) amount))
        (ok true)
      )
      err-not-found
    )
  )
)

;; Deactivate refugee account (admin only)
(define-public (deactivate-refugee (refugee-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? refugees { refugee-id: refugee-id })
      refugee
      (begin
        (map-set refugees
          { refugee-id: refugee-id }
          (merge refugee { active: false })
        )
        (ok true)
      )
      err-not-found
    )
  )
)

;; Reactivate refugee account (admin only)
(define-public (reactivate-refugee (refugee-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? refugees { refugee-id: refugee-id })
      refugee
      (begin
        (map-set refugees
          { refugee-id: refugee-id }
          (merge refugee { active: true })
        )
        (ok true)
      )
      err-not-found
    )
  )
)

;; Emergency pause (admin only)
(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused true)
    (ok true)
  )
)

;; Unpause contract (admin only)
(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused false)
    (ok true)
  )
)

;; Emergency withdrawal (admin only - for security purposes)
(define-public (emergency-withdraw (amount uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (var-get contract-paused) err-unauthorized)
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    (ok true)
  )
)

;; title: aidx-core
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

