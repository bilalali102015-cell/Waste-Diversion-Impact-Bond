;; Weighbridge Oracle Contract
;; Tonnage by material stream from MRF scales
;; Records and tracks waste material weights from weighbridge scales

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-amount (err u101))
(define-constant err-invalid-material (err u102))
(define-constant err-entry-not-found (err u103))

;; Material type constants
(define-constant material-plastic u1)
(define-constant material-paper u2)
(define-constant material-metal u3)
(define-constant material-glass u4)
(define-constant material-organic u5)

;; Data Variables
(define-data-var total-entries uint u0)
(define-data-var total-tonnage uint u0)
(define-data-var authorized-operator principal tx-sender)

;; Data Maps
;; Store tonnage entries by ID
(define-map tonnage-entries
  { entry-id: uint }
  {
    material-type: uint,
    amount: uint,
    timestamp: uint,
    operator: principal,
    facility-id: (string-ascii 50)
  }
)

;; Track total tonnage by material type
(define-map material-totals
  { material-type: uint }
  { total-amount: uint }
)

;; Track daily tonnage for reporting
(define-map daily-tonnage
  { day: uint, material-type: uint }
  { amount: uint }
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

;; Get current day (simplified - uses block height / 144 as proxy for days)
(define-private (get-current-day)
  (/ stacks-block-height u144))

;; Update material totals
(define-private (update-material-total (material uint) (amount uint))
  (let
    (
      (current-total (default-to u0 (get total-amount (map-get? material-totals { material-type: material }))))
      (new-total (+ current-total amount))
    )
    (map-set material-totals
      { material-type: material }
      { total-amount: new-total }
    )
    (ok new-total)
  )
)

;; Update daily tonnage
(define-private (update-daily-tonnage (material uint) (amount uint))
  (let
    (
      (day (get-current-day))
      (current-amount (default-to u0 (get amount (map-get? daily-tonnage { day: day, material-type: material }))))
      (new-amount (+ current-amount amount))
    )
    (map-set daily-tonnage
      { day: day, material-type: material }
      { amount: new-amount }
    )
    (ok new-amount)
  )
)

;; Public Functions

;; Record new tonnage entry
(define-public (record-tonnage (material uint) (amount uint) (facility-id (string-ascii 50)))
  (let
    (
      (entry-id (+ (var-get total-entries) u1))
      (caller tx-sender)
    )
    (asserts! (is-eq caller (var-get authorized-operator)) err-owner-only)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (is-valid-material material) err-invalid-material)
    
    ;; Store the entry
    (map-set tonnage-entries
      { entry-id: entry-id }
      {
        material-type: material,
        amount: amount,
        timestamp: stacks-block-height,
        operator: caller,
        facility-id: facility-id
      })
    
    ;; Update totals
    (var-set total-entries entry-id)
    (var-set total-tonnage (+ (var-get total-tonnage) amount))
    
    ;; Update material and daily totals
    (unwrap-panic (update-material-total material amount))
    (unwrap-panic (update-daily-tonnage material amount))
    
    (ok entry-id)
  )
)

;; Update authorized operator
(define-public (set-authorized-operator (new-operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (var-set authorized-operator new-operator))
  )
)

;; Batch record tonnage (for efficiency)
(define-public (batch-record-tonnage (entries (list 10 { material: uint, amount: uint })) (facility-id (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender (var-get authorized-operator)) err-owner-only)
    (ok (map record-tonnage-helper entries))
  )
)

(define-private (record-tonnage-helper (entry { material: uint, amount: uint }))
  (let
    (
      (material (get material entry))
      (amount (get amount entry))
    )
    (record-tonnage material amount "batch-entry")
  )
)

;; Read-only Functions

;; Get tonnage entry by ID
(define-read-only (get-tonnage-entry (entry-id uint))
  (map-get? tonnage-entries { entry-id: entry-id })
)

;; Get total tonnage for a material type
(define-read-only (get-material-total (material uint))
  (default-to u0 (get total-amount (map-get? material-totals { material-type: material })))
)

;; Get daily tonnage for a material
(define-read-only (get-daily-tonnage (day uint) (material uint))
  (default-to u0 (get amount (map-get? daily-tonnage { day: day, material-type: material })))
)

;; Get overall total tonnage
(define-read-only (get-total-tonnage)
  (var-get total-tonnage)
)

;; Get total number of entries
(define-read-only (get-total-entries)
  (var-get total-entries)
)

;; Get authorized operator
(define-read-only (get-authorized-operator)
  (var-get authorized-operator)
)

;; Get all material totals (aggregated view)
(define-read-only (get-all-material-totals)
  {
    plastic: (get-material-total material-plastic),
    paper: (get-material-total material-paper),
    metal: (get-material-total material-metal),
    glass: (get-material-total material-glass),
    organic: (get-material-total material-organic)
  }
)

;; Calculate total diverted tonnage (sum of all materials)
(define-read-only (get-total-diverted)
  (+
    (get-material-total material-plastic)
    (+
      (get-material-total material-paper)
      (+
        (get-material-total material-metal)
        (+
          (get-material-total material-glass)
          (get-material-total material-organic))))))

;; title: weighbridge-oracle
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

