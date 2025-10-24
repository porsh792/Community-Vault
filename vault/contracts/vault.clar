;; CommunityVault - Decentralized Microloans Platform
;; A peer-to-peer lending protocol on Stacks using Bitcoin as collateral

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-insufficient-collateral (err u103))
(define-constant err-loan-not-active (err u104))
(define-constant err-unauthorized (err u105))
(define-constant err-loan-not-funded (err u106))
(define-constant err-already-repaid (err u107))
(define-constant err-insufficient-balance (err u108))
(define-constant err-loan-not-defaulted (err u109))
(define-constant err-invalid-amount (err u110))

;; Data Variables
(define-data-var loan-nonce uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% (basis points)
(define-data-var collateral-ratio uint u15000) ;; 150% (basis points)
(define-data-var default-period uint u4320) ;; ~30 days in blocks

;; Data Maps
(define-map loans
  uint
  {
    borrower: principal,
    lender: (optional principal),
    amount: uint,
    collateral: uint,
    interest-rate: uint, ;; basis points (e.g., 1000 = 10%)
    duration: uint, ;; in blocks
    funded-at: (optional uint),
    repaid: bool,
    defaulted: bool,
    created-at: uint
  }
)

(define-map user-stats
  principal
  {
    loans-taken: uint,
    loans-given: uint,
    total-borrowed: uint,
    total-lent: uint,
    defaults: uint,
    successful-repayments: uint
  }
)

;; Read-only functions
(define-read-only (get-loan (loan-id uint))
  (map-get? loans loan-id)
)

(define-read-only (get-user-stats (user principal))
  (default-to
    {
      loans-taken: u0,
      loans-given: u0,
      total-borrowed: u0,
      total-lent: u0,
      defaults: u0,
      successful-repayments: u0
    }
    (map-get? user-stats user)
  )
)

(define-read-only (get-platform-fee-percentage)
  (ok (var-get platform-fee-percentage))
)

(define-read-only (get-collateral-ratio)
  (ok (var-get collateral-ratio))
)

(define-read-only (calculate-collateral-required (amount uint))
  (ok (/ (* amount (var-get collateral-ratio)) u10000))
)

(define-read-only (calculate-repayment-amount (loan-id uint))
  (match (map-get? loans loan-id)
    loan
    (let
      (
        (interest (/ (* (get amount loan) (get interest-rate loan)) u10000))
        (platform-fee (/ (* (get amount loan) (var-get platform-fee-percentage)) u10000))
      )
      (ok (+ (get amount loan) interest platform-fee))
    )
    (err err-not-found)
  )
)

(define-read-only (is-loan-defaulted (loan-id uint))
  (match (map-get? loans loan-id)
    loan
    (match (get funded-at loan)
      funded-at
      (let
        (
          (deadline (+ funded-at (get duration loan)))
        )
        (ok (and
          (> block-height deadline)
          (not (get repaid loan))
          (not (get defaulted loan))
        ))
      )
      (ok false)
    )
    (err err-not-found)
  )
)

;; Public functions

;; Create a loan request
(define-public (create-loan-request (amount uint) (interest-rate uint) (duration uint))
  (let
    (
      (loan-id (+ (var-get loan-nonce) u1))
      (required-collateral (unwrap! (calculate-collateral-required amount) (err err-invalid-amount)))
      (borrower-stats (get-user-stats tx-sender))
    )
    (asserts! (> amount u0) (err err-invalid-amount))
    (asserts! (> duration u0) (err err-invalid-amount))
    
    ;; Transfer collateral to contract
    (unwrap! (stx-transfer? required-collateral tx-sender (as-contract tx-sender)) (err err-insufficient-balance))
    
    ;; Create loan record
    (map-set loans loan-id
      {
        borrower: tx-sender,
        lender: none,
        amount: amount,
        collateral: required-collateral,
        interest-rate: interest-rate,
        duration: duration,
        funded-at: none,
        repaid: false,
        defaulted: false,
        created-at: block-height
      }
    )
    
    ;; Update borrower stats
    (map-set user-stats tx-sender
      (merge borrower-stats
        {
          loans-taken: (+ (get loans-taken borrower-stats) u1),
          total-borrowed: (+ (get total-borrowed borrower-stats) amount)
        }
      )
    )
    
    (var-set loan-nonce loan-id)
    (ok loan-id)
  )
)

;; Fund a loan request
(define-public (fund-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans loan-id) (err err-not-found)))
      (lender-stats (get-user-stats tx-sender))
    )
    (asserts! (is-none (get lender loan)) (err err-already-exists))
    (asserts! (not (is-eq tx-sender (get borrower loan))) (err err-unauthorized))
    
    ;; Transfer loan amount to borrower
    (unwrap! (stx-transfer? (get amount loan) tx-sender (get borrower loan)) (err err-insufficient-balance))
    
    ;; Update loan record
    (map-set loans loan-id
      (merge loan
        {
          lender: (some tx-sender),
          funded-at: (some block-height)
        }
      )
    )
    
    ;; Update lender stats
    (map-set user-stats tx-sender
      (merge lender-stats
        {
          loans-given: (+ (get loans-given lender-stats) u1),
          total-lent: (+ (get total-lent lender-stats) (get amount loan))
        }
      )
    )
    
    (ok true)
  )
)

;; Repay a loan
(define-public (repay-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans loan-id) (err err-not-found)))
      (repayment-amount (unwrap! (calculate-repayment-amount loan-id) (err err-not-found)))
      (lender (unwrap! (get lender loan) (err err-loan-not-funded)))
      (platform-fee (/ (* (get amount loan) (var-get platform-fee-percentage)) u10000))
      (borrower-stats (get-user-stats tx-sender))
    )
    (asserts! (is-eq tx-sender (get borrower loan)) (err err-unauthorized))
    (asserts! (is-some (get funded-at loan)) (err err-loan-not-funded))
    (asserts! (not (get repaid loan)) (err err-already-repaid))
    
    ;; Transfer repayment to lender
    (unwrap! (stx-transfer? (- repayment-amount platform-fee) tx-sender lender) (err err-insufficient-balance))
    
    ;; Transfer platform fee to contract owner
    (unwrap! (stx-transfer? platform-fee tx-sender contract-owner) (err err-insufficient-balance))
    
    ;; Return collateral to borrower
    (unwrap! (as-contract (stx-transfer? (get collateral loan) tx-sender (get borrower loan))) (err err-insufficient-balance))
    
    ;; Update loan record
    (map-set loans loan-id
      (merge loan { repaid: true })
    )
    
    ;; Update borrower stats
    (map-set user-stats tx-sender
      (merge borrower-stats
        { successful-repayments: (+ (get successful-repayments borrower-stats) u1) }
      )
    )
    
    (ok true)
  )
)

;; Claim defaulted loan collateral
(define-public (claim-defaulted-collateral (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans loan-id) (err err-not-found)))
      (lender (unwrap! (get lender loan) (err err-loan-not-funded)))
      (borrower-stats (get-user-stats (get borrower loan)))
    )
    (asserts! (is-eq tx-sender lender) (err err-unauthorized))
    (asserts! (unwrap! (is-loan-defaulted loan-id) (err err-not-found)) (err err-loan-not-defaulted))
    
    ;; Transfer collateral to lender
    (unwrap! (as-contract (stx-transfer? (get collateral loan) tx-sender lender)) (err err-insufficient-balance))
    
    ;; Update loan record
    (map-set loans loan-id
      (merge loan { defaulted: true })
    )
    
    ;; Update borrower stats
    (map-set user-stats (get borrower loan)
      (merge borrower-stats
        { defaults: (+ (get defaults borrower-stats) u1) }
      )
    )
    
    (ok true)
  )
)

;; Cancel unfunded loan request
(define-public (cancel-loan-request (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans loan-id) (err err-not-found)))
    )
    (asserts! (is-eq tx-sender (get borrower loan)) (err err-unauthorized))
    (asserts! (is-none (get lender loan)) (err err-loan-not-active))
    
    ;; Return collateral to borrower
    (unwrap! (as-contract (stx-transfer? (get collateral loan) tx-sender (get borrower loan))) (err err-insufficient-balance))
    
    ;; Remove loan record
    (map-delete loans loan-id)
    
    (ok true)
  )
)

;; Admin functions
(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) (err err-owner-only))
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)

(define-public (set-collateral-ratio (new-ratio uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) (err err-owner-only))
    (var-set collateral-ratio new-ratio)
    (ok true)
  )
)