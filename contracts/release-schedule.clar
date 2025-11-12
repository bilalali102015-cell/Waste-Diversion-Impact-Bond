;; Release Schedule Contract
;; Tranche releases at 10/20/35/50% net diversion milestones
;; Manages bond fund releases based on verified diversion achievements

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-milestone-already-claimed (err u301))
(define-constant err-invalid-milestone (err u302))
(define-constant err-insufficient-diversion (err u303))
(define-constant err-insufficient-funds (err u304))
(define-constant err-invalid-amount (err u305))
(define-constant err-transfer-failed (err u306))

;; Milestone tier constants
(define-constant milestone-tier-1 u1) ;; 10% diversion
(define-constant milestone-tier-2 u2) ;; 20% diversion
(define-constant milestone-tier-3 u3) ;; 35% diversion
(define-constant milestone-tier-4 u4) ;; 50% diversion

;; Milestone thresholds (in basis points: 10% = 1000)
(define-constant threshold-tier-1 u1000)  ;; 10%
(define-constant threshold-tier-2 u2000)  ;; 20%
(define-constant threshold-tier-3 u3500)  ;; 35%
(define-constant threshold-tier-4 u5000)  ;; 50%

;; Tranche percentages (in basis points: 25% = 2500)
(define-constant tranche-percentage u2500) ;; 25% per milestone
(define-constant basis-points u10000)      ;; 100%

;; Data Variables
(define-data-var bond-principal uint u0)
(define-data-var total-released uint u0)
(define-data-var bond-recipient principal tx-sender)
(define-data-var total-diversion-target uint u10000000) ;; Default 10M kg target
(define-data-var authorized-releaser principal tx-sender)

;; Data Maps
;; Track milestone claims
(define-map milestone-claims
  { tier: uint }
  {
    claimed: bool,
    claim-date: uint,
    net-diversion-at-claim: uint,
    amount-released: uint,
    recipient: principal
  }
)

;; Track milestone history
(define-map milestone-history
  { claim-id: uint }
  {
    tier: uint,
    timestamp: uint,
    diversion-amount: uint,
    released-amount: uint,
    recipient: principal
  }
)

;; Track total claims
(define-data-var total-claims uint u0)

;; Private Functions

;; Validate milestone tier
(define-private (is-valid-tier (tier uint))
  (or
    (is-eq tier milestone-tier-1)
    (or (is-eq tier milestone-tier-2)
      (or (is-eq tier milestone-tier-3)
        (is-eq tier milestone-tier-4)))))

;; Get threshold for tier
(define-private (get-tier-threshold (tier uint))
  (if (is-eq tier milestone-tier-1)
    threshold-tier-1
    (if (is-eq tier milestone-tier-2)
      threshold-tier-2
      (if (is-eq tier milestone-tier-3)
        threshold-tier-3
        (if (is-eq tier milestone-tier-4)
          threshold-tier-4
          u0)))))

;; Calculate diversion percentage (in basis points)
(define-private (calculate-diversion-percentage (net-diversion uint))
  (let
    (
      (target (var-get total-diversion-target))
    )
    (if (is-eq target u0)
      u0
      (/ (* net-diversion basis-points) target))))

;; Calculate tranche amount
(define-private (calculate-tranche-amount)
  (let
    (
      (principal-amount (var-get bond-principal))
    )
    (/ (* principal-amount tranche-percentage) basis-points)))

;; Check if milestone is already claimed
(define-private (is-milestone-claimed (tier uint))
  (default-to false
    (get claimed (map-get? milestone-claims { tier: tier }))))

;; Record milestone in history
(define-private (record-milestone-history (tier uint) (diversion uint) (amount uint) (recipient principal))
  (let
    (
      (claim-id (+ (var-get total-claims) u1))
    )
    (map-set milestone-history
      { claim-id: claim-id }
      {
        tier: tier,
        timestamp: stacks-block-height,
        diversion-amount: diversion,
        released-amount: amount,
        recipient: recipient
      })
    (var-set total-claims claim-id)
    (ok claim-id)))

;; Public Functions

;; Initialize bond with principal amount and target
(define-public (initialize-bond (principal-amount uint) (diversion-target uint) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> principal-amount u0) err-invalid-amount)
    (asserts! (> diversion-target u0) err-invalid-amount)
    (var-set bond-principal principal-amount)
    (var-set total-diversion-target diversion-target)
    (var-set bond-recipient recipient)
    (ok true)))

;; Claim milestone tranche
(define-public (claim-milestone (tier uint) (net-diversion uint))
  (let
    (
      (threshold (get-tier-threshold tier))
      (diversion-percentage (calculate-diversion-percentage net-diversion))
      (tranche-amount (calculate-tranche-amount))
      (recipient (var-get bond-recipient))
      (available-funds (- (var-get bond-principal) (var-get total-released)))
    )
    ;; Validations
    (asserts! (is-eq tx-sender (var-get authorized-releaser)) err-owner-only)
    (asserts! (is-valid-tier tier) err-invalid-milestone)
    (asserts! (not (is-milestone-claimed tier)) err-milestone-already-claimed)
    (asserts! (>= diversion-percentage threshold) err-insufficient-diversion)
    (asserts! (>= available-funds tranche-amount) err-insufficient-funds)
    
    ;; Record milestone claim
    (map-set milestone-claims
      { tier: tier }
      {
        claimed: true,
        claim-date: stacks-block-height,
        net-diversion-at-claim: net-diversion,
        amount-released: tranche-amount,
        recipient: recipient
      })
    
    ;; Update total released
    (var-set total-released (+ (var-get total-released) tranche-amount))
    
    ;; Record in history
    (unwrap-panic (record-milestone-history tier net-diversion tranche-amount recipient))
    
    ;; In production, this would transfer funds via STX transfer or token contract
    ;; For demo purposes, we just record the release
    (ok { 
      tier: tier,
      amount: tranche-amount,
      recipient: recipient,
      diversion-percentage: diversion-percentage
    })))

;; Set authorized releaser
(define-public (set-authorized-releaser (new-releaser principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set authorized-releaser new-releaser))))

;; Update bond recipient
(define-public (set-bond-recipient (new-recipient principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set bond-recipient new-recipient))))

;; Update diversion target
(define-public (set-diversion-target (new-target uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-target u0) err-invalid-amount)
    (ok (var-set total-diversion-target new-target))))

;; Read-only Functions

;; Get milestone claim status
(define-read-only (get-milestone-status (tier uint))
  (map-get? milestone-claims { tier: tier }))

;; Get milestone history entry
(define-read-only (get-milestone-history (claim-id uint))
  (map-get? milestone-history { claim-id: claim-id }))

;; Get bond principal
(define-read-only (get-bond-principal)
  (var-get bond-principal))

;; Get total released
(define-read-only (get-total-released)
  (var-get total-released))

;; Get remaining funds
(define-read-only (get-remaining-funds)
  (- (var-get bond-principal) (var-get total-released)))

;; Get bond recipient
(define-read-only (get-bond-recipient)
  (var-get bond-recipient))

;; Get diversion target
(define-read-only (get-diversion-target)
  (var-get total-diversion-target))

;; Get total claims count
(define-read-only (get-total-claims)
  (var-get total-claims))

;; Get authorized releaser
(define-read-only (get-authorized-releaser)
  (var-get authorized-releaser))

;; Check if eligible for milestone
(define-read-only (check-milestone-eligibility (tier uint) (net-diversion uint))
  (let
    (
      (threshold (get-tier-threshold tier))
      (diversion-percentage (calculate-diversion-percentage net-diversion))
      (already-claimed (is-milestone-claimed tier))
    )
    {
      tier: tier,
      threshold-required: threshold,
      current-percentage: diversion-percentage,
      eligible: (and (>= diversion-percentage threshold) (not already-claimed)),
      already-claimed: already-claimed,
      net-diversion: net-diversion
    }))

;; Get all milestone statuses
(define-read-only (get-all-milestones)
  {
    tier-1: (get-milestone-status milestone-tier-1),
    tier-2: (get-milestone-status milestone-tier-2),
    tier-3: (get-milestone-status milestone-tier-3),
    tier-4: (get-milestone-status milestone-tier-4)
  })

;; Calculate next milestone
(define-read-only (get-next-milestone)
  (if (not (is-milestone-claimed milestone-tier-1))
    milestone-tier-1
    (if (not (is-milestone-claimed milestone-tier-2))
      milestone-tier-2
      (if (not (is-milestone-claimed milestone-tier-3))
        milestone-tier-3
        (if (not (is-milestone-claimed milestone-tier-4))
          milestone-tier-4
          u0)))))

;; Get bond completion percentage
(define-read-only (get-completion-percentage)
  (let
    (
      (principal-amount (var-get bond-principal))
      (released (var-get total-released))
    )
    (if (is-eq principal-amount u0)
      u0
      (/ (* released basis-points) principal-amount))))

;; title: release-schedule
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

