;; title: farmer-registry
;; version: 1.0.0
;; summary: Farmer registration and subsidy distribution tracking system
;; description: Manages farmer registration, verification, and transparent subsidy distribution tracking for the AgriSub DAO

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u2001))
(define-constant ERR_FARMER_NOT_FOUND (err u2002))
(define-constant ERR_FARMER_EXISTS (err u2003))
(define-constant ERR_INVALID_AMOUNT (err u2004))
(define-constant ERR_NOT_VERIFIED (err u2005))
(define-constant ERR_ALREADY_VERIFIED (err u2006))
(define-constant ERR_INVALID_LAND_SIZE (err u2007))
(define-constant ERR_INVALID_CROP_TYPE (err u2008))
(define-constant ERR_SUBSIDY_LIMIT_EXCEEDED (err u2009))
(define-constant ERR_REGISTRATION_CLOSED (err u2010))

;; Crop type constants
(define-constant CROP_WHEAT "wheat")
(define-constant CROP_CORN "corn")
(define-constant CROP_RICE "rice")
(define-constant CROP_SOYBEANS "soybeans")
(define-constant CROP_VEGETABLES "vegetables")
(define-constant CROP_FRUITS "fruits")
(define-constant CROP_OTHER "other")

;; Maximum subsidy per farmer per season
(define-constant MAX_SUBSIDY_PER_FARMER u10000000) ;; 10,000 STX
(define-constant MIN_LAND_SIZE u1) ;; Minimum 1 hectare
(define-constant MAX_LAND_SIZE u10000) ;; Maximum 10,000 hectares

;; data vars
(define-data-var total-farmers uint u0)
(define-data-var total-verified-farmers uint u0)
(define-data-var total-subsidies-distributed uint u0)
(define-data-var total-subsidy-amount uint u0)
(define-data-var registration-open bool true)
(define-data-var current-season uint u1)

;; data maps
(define-map farmers principal 
  {
    name: (string-ascii 100),
    farm-location: (string-ascii 200),
    land-size: uint, ;; in hectares
    crop-type: (string-ascii 20),
    registration-date: uint,
    verified: bool,
    verified-by: (optional principal),
    verification-date: (optional uint),
    total-subsidies-received: uint,
    last-subsidy-date: (optional uint),
    is-active: bool,
    contact-info: (string-ascii 100)
  }
)

(define-map subsidy-records uint 
  {
    farmer: principal,
    amount: uint,
    distribution-date: uint,
    season: uint,
    proposal-id: uint,
    crop-type: (string-ascii 20),
    distributor: principal,
    notes: (string-ascii 200)
  }
)

(define-map farmer-season-subsidies 
  { farmer: principal, season: uint }
  {
    total-received: uint,
    subsidy-count: uint,
    last-payment: uint
  }
)

(define-map verifiers principal 
  {
    is-active: bool,
    added-by: principal,
    verification-count: uint,
    added-date: uint
  }
)

(define-map crop-type-stats (string-ascii 20) 
  {
    farmer-count: uint,
    total-subsidies: uint,
    average-land-size: uint
  }
)

;; public functions

;; Register a new farmer in the system
(define-public (register-farmer 
    (name (string-ascii 100))
    (farm-location (string-ascii 200))
    (land-size uint)
    (crop-type (string-ascii 20))
    (contact-info (string-ascii 100))
  )
  (begin
    (asserts! (var-get registration-open) ERR_REGISTRATION_CLOSED)
    (asserts! (is-none (map-get? farmers tx-sender)) ERR_FARMER_EXISTS)
    (asserts! (and (>= land-size MIN_LAND_SIZE) (<= land-size MAX_LAND_SIZE)) ERR_INVALID_LAND_SIZE)
    (asserts! (is-valid-crop-type crop-type) ERR_INVALID_CROP_TYPE)
    (asserts! (> (len name) u0) ERR_NOT_AUTHORIZED)
    
    ;; Register the farmer
    (map-set farmers tx-sender {
      name: name,
      farm-location: farm-location,
      land-size: land-size,
      crop-type: crop-type,
      registration-date: stacks-block-height,
      verified: false,
      verified-by: none,
      verification-date: none,
      total-subsidies-received: u0,
      last-subsidy-date: none,
      is-active: true,
      contact-info: contact-info
    })
    
    ;; Update statistics
    (var-set total-farmers (+ (var-get total-farmers) u1))
    (update-crop-type-stats crop-type land-size true)
    
    (ok true)
  )
)

;; Update farmer information
(define-public (update-farmer-info 
    (farm-location (string-ascii 200))
    (land-size uint)
    (crop-type (string-ascii 20))
    (contact-info (string-ascii 100))
  )
  (let 
    (
      (farmer-info (unwrap! (map-get? farmers tx-sender) ERR_FARMER_NOT_FOUND))
    )
    (asserts! (and (>= land-size MIN_LAND_SIZE) (<= land-size MAX_LAND_SIZE)) ERR_INVALID_LAND_SIZE)
    (asserts! (is-valid-crop-type crop-type) ERR_INVALID_CROP_TYPE)
    
    ;; Update crop type stats (remove old, add new)
    (update-crop-type-stats (get crop-type farmer-info) (get land-size farmer-info) false)
    (update-crop-type-stats crop-type land-size true)
    
    ;; Update farmer information
    (map-set farmers tx-sender 
      (merge farmer-info {
        farm-location: farm-location,
        land-size: land-size,
        crop-type: crop-type,
        contact-info: contact-info
      })
    )
    
    (ok true)
  )
)

;; Verify a farmer (only by authorized verifiers)
(define-public (verify-farmer (farmer principal))
  (let 
    (
      (farmer-info (unwrap! (map-get? farmers farmer) ERR_FARMER_NOT_FOUND))
      (verifier-info (unwrap! (map-get? verifiers tx-sender) ERR_NOT_AUTHORIZED))
    )
    (asserts! (get is-active verifier-info) ERR_NOT_AUTHORIZED)
    (asserts! (not (get verified farmer-info)) ERR_ALREADY_VERIFIED)
    
    ;; Mark farmer as verified
    (map-set farmers farmer 
      (merge farmer-info {
        verified: true,
        verified-by: (some tx-sender),
        verification-date: (some stacks-block-height)
      })
    )
    
    ;; Update verifier stats
    (map-set verifiers tx-sender 
      (merge verifier-info {
        verification-count: (+ (get verification-count verifier-info) u1)
      })
    )
    
    ;; Update total verified farmers
    (var-set total-verified-farmers (+ (var-get total-verified-farmers) u1))
    
    (ok true)
  )
)

;; Add a new verifier (only contract owner)
(define-public (add-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (is-none (map-get? verifiers verifier)) ERR_NOT_AUTHORIZED)
    
    (map-set verifiers verifier {
      is-active: true,
      added-by: tx-sender,
      verification-count: u0,
      added-date: stacks-block-height
    })
    
    (ok true)
  )
)

;; Distribute subsidy to a verified farmer
(define-public (distribute-subsidy 
    (farmer principal)
    (amount uint)
    (proposal-id uint)
    (notes (string-ascii 200))
  )
  (let 
    (
      (farmer-info (unwrap! (map-get? farmers farmer) ERR_FARMER_NOT_FOUND))
      (season-data (default-to 
        { total-received: u0, subsidy-count: u0, last-payment: u0 }
        (map-get? farmer-season-subsidies { farmer: farmer, season: (var-get current-season) })
      ))
      (record-id (+ (var-get total-subsidies-distributed) u1))
    )
    (asserts! (get verified farmer-info) ERR_NOT_VERIFIED)
    (asserts! (get is-active farmer-info) ERR_NOT_AUTHORIZED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= (+ (get total-received season-data) amount) MAX_SUBSIDY_PER_FARMER) ERR_SUBSIDY_LIMIT_EXCEEDED)
    
    ;; Record the subsidy distribution
    (map-set subsidy-records record-id {
      farmer: farmer,
      amount: amount,
      distribution-date: stacks-block-height,
      season: (var-get current-season),
      proposal-id: proposal-id,
      crop-type: (get crop-type farmer-info),
      distributor: tx-sender,
      notes: notes
    })
    
    ;; Update farmer subsidy tracking
    (map-set farmers farmer 
      (merge farmer-info {
        total-subsidies-received: (+ (get total-subsidies-received farmer-info) amount),
        last-subsidy-date: (some stacks-block-height)
      })
    )
    
    ;; Update season-specific tracking
    (map-set farmer-season-subsidies 
      { farmer: farmer, season: (var-get current-season) }
      {
        total-received: (+ (get total-received season-data) amount),
        subsidy-count: (+ (get subsidy-count season-data) u1),
        last-payment: stacks-block-height
      }
    )
    
    ;; Update global statistics
    (var-set total-subsidies-distributed (+ (var-get total-subsidies-distributed) u1))
    (var-set total-subsidy-amount (+ (var-get total-subsidy-amount) amount))
    
    ;; Update crop type subsidy stats
    (let 
      (
        (crop-stats (default-to 
          { farmer-count: u0, total-subsidies: u0, average-land-size: u0 }
          (map-get? crop-type-stats (get crop-type farmer-info))
        ))
      )
      (map-set crop-type-stats (get crop-type farmer-info) 
        (merge crop-stats {
          total-subsidies: (+ (get total-subsidies crop-stats) amount)
        })
      )
    )
    
    (ok record-id)
  )
)

;; Set registration status (only contract owner)
(define-public (set-registration-status (open bool))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (var-set registration-open open)
    (ok true)
  )
)

;; Start new season (only contract owner)
(define-public (start-new-season)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (var-set current-season (+ (var-get current-season) u1))
    (ok (var-get current-season))
  )
)

;; Deactivate farmer (only verifiers)
(define-public (deactivate-farmer (farmer principal))
  (let 
    (
      (farmer-info (unwrap! (map-get? farmers farmer) ERR_FARMER_NOT_FOUND))
      (verifier-info (unwrap! (map-get? verifiers tx-sender) ERR_NOT_AUTHORIZED))
    )
    (asserts! (get is-active verifier-info) ERR_NOT_AUTHORIZED)
    
    (map-set farmers farmer (merge farmer-info { is-active: false }))
    
    (ok true)
  )
)

;; read only functions

;; Get farmer information
(define-read-only (get-farmer-info (farmer principal))
  (map-get? farmers farmer)
)

;; Get subsidy record
(define-read-only (get-subsidy-record (record-id uint))
  (map-get? subsidy-records record-id)
)

;; Get farmer season subsidies
(define-read-only (get-farmer-season-subsidies (farmer principal) (season uint))
  (map-get? farmer-season-subsidies { farmer: farmer, season: season })
)

;; Get verifier information
(define-read-only (get-verifier-info (verifier principal))
  (map-get? verifiers verifier)
)

;; Get crop type statistics
(define-read-only (get-crop-type-stats (crop-type (string-ascii 20)))
  (map-get? crop-type-stats crop-type)
)

;; Get total farmers
(define-read-only (get-total-farmers)
  (var-get total-farmers)
)

;; Get total verified farmers
(define-read-only (get-total-verified-farmers)
  (var-get total-verified-farmers)
)

;; Get total subsidies distributed
(define-read-only (get-total-subsidies-distributed)
  (var-get total-subsidies-distributed)
)

;; Get total subsidy amount
(define-read-only (get-total-subsidy-amount)
  (var-get total-subsidy-amount)
)

;; Get current season
(define-read-only (get-current-season)
  (var-get current-season)
)

;; Check if registration is open
(define-read-only (is-registration-open)
  (var-get registration-open)
)

;; Check if farmer is verified
(define-read-only (is-farmer-verified (farmer principal))
  (match (map-get? farmers farmer)
    farmer-info (get verified farmer-info)
    false
  )
)

;; Check if farmer is active
(define-read-only (is-farmer-active (farmer principal))
  (match (map-get? farmers farmer)
    farmer-info (get is-active farmer-info)
    false
  )
)

;; Get farmer's remaining subsidy allowance for current season
(define-read-only (get-farmer-remaining-allowance (farmer principal))
  (let 
    (
      (season-data (map-get? farmer-season-subsidies 
        { farmer: farmer, season: (var-get current-season) }
      ))
    )
    (match season-data
      data (- MAX_SUBSIDY_PER_FARMER (get total-received data))
      MAX_SUBSIDY_PER_FARMER
    )
  )
)

;; Get farmer's payout history (last 10 records)
(define-read-only (get-farmer-payout-history (farmer principal))
  (let 
    (
      (farmer-info (map-get? farmers farmer))
    )
    (match farmer-info
      info {
        total-received: (get total-subsidies-received info),
        last-payment: (get last-subsidy-date info),
        current-season-received: (default-to u0 
          (get total-received (map-get? farmer-season-subsidies 
            { farmer: farmer, season: (var-get current-season) }
          ))
        )
      }
      { total-received: u0, last-payment: none, current-season-received: u0 }
    )
  )
)

;; private functions

;; Validate crop type
(define-private (is-valid-crop-type (crop-type (string-ascii 20)))
  (or 
    (is-eq crop-type CROP_WHEAT)
    (is-eq crop-type CROP_CORN)
    (is-eq crop-type CROP_RICE)
    (is-eq crop-type CROP_SOYBEANS)
    (is-eq crop-type CROP_VEGETABLES)
    (is-eq crop-type CROP_FRUITS)
    (is-eq crop-type CROP_OTHER)
  )
)

;; Update crop type statistics
(define-private (update-crop-type-stats (crop-type (string-ascii 20)) (land-size uint) (add bool))
  (let 
    (
      (current-stats (default-to 
        { farmer-count: u0, total-subsidies: u0, average-land-size: u0 }
        (map-get? crop-type-stats crop-type)
      ))
    )
    (if add
      ;; Adding farmer
      (let 
        (
          (new-farmer-count (+ (get farmer-count current-stats) u1))
          (new-total-land (+ (* (get average-land-size current-stats) (get farmer-count current-stats)) land-size))
        )
        (map-set crop-type-stats crop-type {
          farmer-count: new-farmer-count,
          total-subsidies: (get total-subsidies current-stats),
          average-land-size: (if (> new-farmer-count u0) (/ new-total-land new-farmer-count) u0)
        })
      )
      ;; Removing farmer
      (let 
        (
          (new-farmer-count (if (> (get farmer-count current-stats) u0) (- (get farmer-count current-stats) u1) u0))
          (old-total-land (* (get average-land-size current-stats) (get farmer-count current-stats)))
          (new-total-land (if (> old-total-land land-size) (- old-total-land land-size) u0))
        )
        (map-set crop-type-stats crop-type {
          farmer-count: new-farmer-count,
          total-subsidies: (get total-subsidies current-stats),
          average-land-size: (if (> new-farmer-count u0) (/ new-total-land new-farmer-count) u0)
        })
      )
    )
    true
  )
)
