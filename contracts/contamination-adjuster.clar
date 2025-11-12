;; Contamination Adjuster Contract
;; Penalizes diversion for contamination rates > target
;; Tracks contamination and calculates net diversion with penalties

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-rate (err u201))
(define-constant err-invalid-material (err u202))
(define-constant err-rate-exceeds-maximum (err u203))
(define-constant err-invalid-threshold (err u204))

;; Material type constants (matching weighbridge-oracle)
(define-constant material-plastic u1)
(define-constant material-paper u2)
(define-constant material-metal u3)
(define-constant material-glass u4)
(define-constant material-organic u5)

;; Contamination thresholds (in basis points: 1% = 100, so 5% = 500)
(define-constant default-threshold u500) ;; 5% contamination threshold
(define-constant max-contamination-rate u10000) ;; 100% max

;; Penalty multiplier (in basis points)
(define-constant penalty-multiplier u200) ;; 2x penalty for contamination over threshold

;; Data Variables
(define-data-var authorized-adjuster principal tx-sender)
(define-data-var total-penalties uint u0)
(define-data-var global-contamination-threshold uint default-threshold)

;; Data Maps
;; Track contamination rates by material and batch
(define-map contamination-records
  { batch-id: uint, material-type: uint }
  {
    contamination-rate: uint,
    gross-amount: uint,
    net-amount: uint,
    penalty-applied: uint,
    timestamp: uint,
    adjuster: principal
  }
)

;; Track contamination thresholds per material (overrides global)
(define-map material-thresholds
  { material-type: uint }
  { threshold: uint }
)

;; Track average contamination rates by material
(define-map material-contamination-averages
  { material-type: uint }
  {
    total-rate: uint,
    sample-count: uint,
    average-rate: uint
  }
)

;; Track total net diversion after adjustments
(define-map material-net-diversion
  { material-type: uint }
  { net-amount: uint }
)

;; Private Functions

;; Validate material type
(define-private (is-valid-material (material uint))
  (or
    (is-eq material material-plastic)
    (or (is-eq material material-paper)
      (or (is-eq material material-metal)
        (or (is-eq material material-glass)
          (is-eq material material-organic))))))

;; Get threshold for material (use material-specific or global)
(define-private (get-material-threshold (material uint))
  (default-to
    (var-get global-contamination-threshold)
    (get threshold (map-get? material-thresholds { material-type: material }))))

;; Calculate penalty amount
(define-private (calculate-penalty (gross-amount uint) (contamination-rate uint) (threshold uint))
  (if (<= contamination-rate threshold)
    u0
    (let
      (
        (excess-rate (- contamination-rate threshold))
        (penalty-rate (* excess-rate penalty-multiplier))
        (penalty (* gross-amount penalty-rate))
      )
      (/ penalty u10000))))

;; Calculate net amount after contamination adjustment
(define-private (calculate-net-amount (gross-amount uint) (contamination-rate uint))
  (let
    (
      (contaminated-amount (* gross-amount contamination-rate))
    )
    (- gross-amount (/ contaminated-amount u10000))))

;; Update material contamination averages
(define-private (update-contamination-average (material uint) (rate uint))
  (let
    (
      (current-data (default-to
        { total-rate: u0, sample-count: u0, average-rate: u0 }
        (map-get? material-contamination-averages { material-type: material })))
      (new-total-rate (+ (get total-rate current-data) rate))
      (new-count (+ (get sample-count current-data) u1))
      (new-average (/ new-total-rate new-count))
    )
    (map-set material-contamination-averages
      { material-type: material }
      {
        total-rate: new-total-rate,
        sample-count: new-count,
        average-rate: new-average
      })
    (ok new-average)))

;; Update net diversion totals
(define-private (update-net-diversion (material uint) (net-amount uint))
  (let
    (
      (current-net (default-to u0 (get net-amount (map-get? material-net-diversion { material-type: material }))))
      (new-net (+ current-net net-amount))
    )
    (map-set material-net-diversion
      { material-type: material }
      { net-amount: new-net })
    (ok new-net)))

;; Public Functions

;; Record contamination and calculate adjustments
(define-public (record-contamination
  (batch-id uint)
  (material uint)
  (gross-amount uint)
  (contamination-rate uint))
  (let
    (
      (threshold (get-material-threshold material))
      (net-amount (calculate-net-amount gross-amount contamination-rate))
      (penalty (calculate-penalty gross-amount contamination-rate threshold))
      (final-net (if (> penalty u0) (- net-amount penalty) net-amount))
    )
    (asserts! (is-eq tx-sender (var-get authorized-adjuster)) err-owner-only)
    (asserts! (is-valid-material material) err-invalid-material)
    (asserts! (<= contamination-rate max-contamination-rate) err-rate-exceeds-maximum)
    
    ;; Store contamination record
    (map-set contamination-records
      { batch-id: batch-id, material-type: material }
      {
        contamination-rate: contamination-rate,
        gross-amount: gross-amount,
        net-amount: final-net,
        penalty-applied: penalty,
        timestamp: stacks-block-height,
        adjuster: tx-sender
      })
    
    ;; Update tracking variables
    (if (> penalty u0)
      (var-set total-penalties (+ (var-get total-penalties) penalty))
      true)
    
    ;; Update averages and net diversion
    (unwrap-panic (update-contamination-average material contamination-rate))
    (unwrap-panic (update-net-diversion material final-net))
    
    (ok { net-amount: final-net, penalty: penalty })))

;; Set material-specific contamination threshold
(define-public (set-material-threshold (material uint) (threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-valid-material material) err-invalid-material)
    (asserts! (<= threshold max-contamination-rate) err-invalid-threshold)
    (ok (map-set material-thresholds
      { material-type: material }
      { threshold: threshold }))))

;; Set global contamination threshold
(define-public (set-global-threshold (threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= threshold max-contamination-rate) err-invalid-threshold)
    (ok (var-set global-contamination-threshold threshold))))

;; Set authorized adjuster
(define-public (set-authorized-adjuster (new-adjuster principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set authorized-adjuster new-adjuster))))

;; Read-only Functions

;; Get contamination record
(define-read-only (get-contamination-record (batch-id uint) (material uint))
  (map-get? contamination-records { batch-id: batch-id, material-type: material }))

;; Get material contamination average
(define-read-only (get-material-average (material uint))
  (map-get? material-contamination-averages { material-type: material }))

;; Get net diversion for material
(define-read-only (get-material-net-diversion (material uint))
  (default-to u0 (get net-amount (map-get? material-net-diversion { material-type: material }))))

;; Get total net diversion (all materials)
(define-read-only (get-total-net-diversion)
  (+
    (get-material-net-diversion material-plastic)
    (+
      (get-material-net-diversion material-paper)
      (+
        (get-material-net-diversion material-metal)
        (+
          (get-material-net-diversion material-glass)
          (get-material-net-diversion material-organic))))))

;; Get total penalties applied
(define-read-only (get-total-penalties)
  (var-get total-penalties))

;; Get material threshold
(define-read-only (get-threshold (material uint))
  (get-material-threshold material))

;; Get global threshold
(define-read-only (get-global-threshold)
  (var-get global-contamination-threshold))

;; Get authorized adjuster
(define-read-only (get-authorized-adjuster)
  (var-get authorized-adjuster))

;; Preview penalty calculation (without recording)
(define-read-only (preview-adjustment (gross-amount uint) (contamination-rate uint) (material uint))
  (let
    (
      (threshold (get-material-threshold material))
      (net-amount (calculate-net-amount gross-amount contamination-rate))
      (penalty (calculate-penalty gross-amount contamination-rate threshold))
      (final-net (if (> penalty u0) (- net-amount penalty) net-amount))
    )
    {
      gross-amount: gross-amount,
      contamination-rate: contamination-rate,
      threshold: threshold,
      net-amount: final-net,
      penalty: penalty,
      penalty-triggered: (> contamination-rate threshold)
    }))

;; title: contamination-adjuster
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

