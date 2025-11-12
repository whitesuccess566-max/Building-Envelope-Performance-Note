;; Interval Data Oracle Contract
;; AMI 15-min data with weather regression
;; Stores and validates 15-minute interval meter readings with weather correlation

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-data (err u101))
(define-constant err-reading-exists (err u102))
(define-constant err-reading-not-found (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-timestamp (err u105))
(define-constant err-invalid-temperature (err u106))

;; Data Variables
(define-data-var oracle-admin principal contract-owner)
(define-data-var data-providers (list 20 principal) (list))
(define-data-var min-reading-value uint u0)
(define-data-var max-reading-value uint u1000000)
(define-data-var total-readings uint u0)

;; Data Maps
(define-map interval-readings
  { building-id: (string-ascii 64), timestamp: uint }
  {
    kwh-reading: uint,
    therm-reading: uint,
    temperature: int,
    humidity: uint,
    data-provider: principal,
    block-height: uint,
    verified: bool
  }
)

(define-map weather-data
  { location: (string-ascii 64), timestamp: uint }
  {
    temperature: int,
    humidity: uint,
    wind-speed: uint,
    solar-radiation: uint
  }
)

(define-map building-baselines
  { building-id: (string-ascii 64) }
  {
    baseline-kwh: uint,
    baseline-therm: uint,
    baseline-period-start: uint,
    baseline-period-end: uint,
    regression-coefficient: int,
    data-points: uint
  }
)

(define-map authorized-providers principal bool)

;; Authorization Functions
(define-read-only (is-contract-owner)
  (is-eq tx-sender (var-get oracle-admin))
)

(define-read-only (is-authorized-provider (provider principal))
  (default-to false (map-get? authorized-providers provider))
)

;; Admin Functions
(define-public (set-oracle-admin (new-admin principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (ok (var-set oracle-admin new-admin))
  )
)

(define-public (add-data-provider (provider principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (map-set authorized-providers provider true)
    (ok true)
  )
)

(define-public (remove-data-provider (provider principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (map-set authorized-providers provider false)
    (ok true)
  )
)

;; Data Validation Functions
(define-private (validate-reading-value (value uint))
  (and 
    (>= value (var-get min-reading-value))
    (<= value (var-get max-reading-value))
  )
)

(define-private (validate-temperature (temp int))
  (and (>= temp -50) (<= temp 150))
)

;; Core Functions - Submit Interval Reading
(define-public (submit-interval-reading
    (building-id (string-ascii 64))
    (timestamp uint)
    (kwh-reading uint)
    (therm-reading uint)
    (temperature int)
    (humidity uint)
  )
  (begin
    (asserts! (is-authorized-provider tx-sender) err-unauthorized)
    (asserts! (is-none (map-get? interval-readings { building-id: building-id, timestamp: timestamp })) err-reading-exists)
    (asserts! (validate-reading-value kwh-reading) err-invalid-data)
    (asserts! (validate-reading-value therm-reading) err-invalid-data)
    (asserts! (validate-temperature temperature) err-invalid-temperature)
    (asserts! (<= humidity u100) err-invalid-data)
    (asserts! (> timestamp u0) err-invalid-timestamp)
    
    (map-set interval-readings
      { building-id: building-id, timestamp: timestamp }
      {
        kwh-reading: kwh-reading,
        therm-reading: therm-reading,
        temperature: temperature,
        humidity: humidity,
        data-provider: tx-sender,
        block-height: stacks-block-height,
        verified: false
      }
    )
    (var-set total-readings (+ (var-get total-readings) u1))
    (ok true)
  )
)

;; Submit Weather Data
(define-public (submit-weather-data
    (location (string-ascii 64))
    (timestamp uint)
    (temperature int)
    (humidity uint)
    (wind-speed uint)
    (solar-radiation uint)
  )
  (begin
    (asserts! (is-authorized-provider tx-sender) err-unauthorized)
    (asserts! (validate-temperature temperature) err-invalid-temperature)
    (asserts! (<= humidity u100) err-invalid-data)
    (asserts! (> timestamp u0) err-invalid-timestamp)
    
    (map-set weather-data
      { location: location, timestamp: timestamp }
      {
        temperature: temperature,
        humidity: humidity,
        wind-speed: wind-speed,
        solar-radiation: solar-radiation
      }
    )
    (ok true)
  )
)

;; Verify Reading
(define-public (verify-reading
    (building-id (string-ascii 64))
    (timestamp uint)
  )
  (let
    (
      (reading (unwrap! (map-get? interval-readings { building-id: building-id, timestamp: timestamp }) err-reading-not-found))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (map-set interval-readings
      { building-id: building-id, timestamp: timestamp }
      (merge reading { verified: true })
    )
    (ok true)
  )
)

;; Set Building Baseline
(define-public (set-building-baseline
    (building-id (string-ascii 64))
    (baseline-kwh uint)
    (baseline-therm uint)
    (period-start uint)
    (period-end uint)
    (regression-coefficient int)
    (data-points uint)
  )
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (> period-end period-start) err-invalid-timestamp)
    (asserts! (> data-points u0) err-invalid-data)
    
    (map-set building-baselines
      { building-id: building-id }
      {
        baseline-kwh: baseline-kwh,
        baseline-therm: baseline-therm,
        baseline-period-start: period-start,
        baseline-period-end: period-end,
        regression-coefficient: regression-coefficient,
        data-points: data-points
      }
    )
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-interval-reading (building-id (string-ascii 64)) (timestamp uint))
  (map-get? interval-readings { building-id: building-id, timestamp: timestamp })
)

(define-read-only (get-weather-data (location (string-ascii 64)) (timestamp uint))
  (map-get? weather-data { location: location, timestamp: timestamp })
)

(define-read-only (get-building-baseline (building-id (string-ascii 64)))
  (map-get? building-baselines { building-id: building-id })
)

(define-read-only (get-total-readings)
  (ok (var-get total-readings))
)

(define-read-only (get-oracle-admin)
  (ok (var-get oracle-admin))
)

;; Calculate weather-adjusted reading
(define-read-only (calculate-adjusted-reading
    (building-id (string-ascii 64))
    (timestamp uint)
  )
  (let
    (
      (reading (unwrap! (get-interval-reading building-id timestamp) err-reading-not-found))
      (baseline (unwrap! (get-building-baseline building-id) err-invalid-data))
      (temp-diff (- (get temperature reading) 65))
      (adjustment (/ (* (get regression-coefficient baseline) temp-diff) 100))
    )
    (ok {
      original-kwh: (get kwh-reading reading),
      adjusted-kwh: (if (< adjustment 0)
        (- (get kwh-reading reading) (to-uint (- 0 adjustment)))
        (+ (get kwh-reading reading) (to-uint adjustment))
      ),
      temperature: (get temperature reading),
      verified: (get verified reading)
    })
  )
)

;; title: interval-data-oracle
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

