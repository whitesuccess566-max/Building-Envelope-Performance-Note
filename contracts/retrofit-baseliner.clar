;; Retrofit Baseliner Contract
;; Pre/post ECM M&V using IPMVP Option C
;; Measurement and verification for energy conservation measures

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-data (err u201))
(define-constant err-project-exists (err u202))
(define-constant err-project-not-found (err u203))
(define-constant err-unauthorized (err u204))
(define-constant err-invalid-period (err u205))
(define-constant err-invalid-status (err u206))
(define-constant err-insufficient-data (err u207))

;; Project Status
(define-constant status-baseline u1)
(define-constant status-retrofit u2)
(define-constant status-performance u3)
(define-constant status-completed u4)

;; Data Variables
(define-data-var contract-admin principal contract-owner)
(define-data-var total-projects uint u0)
(define-data-var min-baseline-days uint u365)
(define-data-var confidence-level uint u95)

;; Data Maps
(define-map retrofit-projects
  { project-id: (string-ascii 64) }
  {
    building-id: (string-ascii 64),
    project-owner: principal,
    status: uint,
    baseline-start: uint,
    baseline-end: uint,
    retrofit-start: uint,
    retrofit-end: uint,
    performance-start: uint,
    created-at: uint
  }
)

(define-map baseline-metrics
  { project-id: (string-ascii 64) }
  {
    avg-kwh: uint,
    avg-therm: uint,
    total-kwh: uint,
    total-therm: uint,
    data-points: uint,
    weather-coefficient: int,
    standard-deviation: uint,
    confidence-interval: uint
  }
)

(define-map performance-metrics
  { project-id: (string-ascii 64), period: uint }
  {
    avg-kwh: uint,
    avg-therm: uint,
    total-kwh: uint,
    total-therm: uint,
    data-points: uint,
    timestamp: uint
  }
)

(define-map savings-calculations
  { project-id: (string-ascii 64), period: uint }
  {
    kwh-savings: uint,
    therm-savings: uint,
    kwh-savings-percent: uint,
    therm-savings-percent: uint,
    weather-adjusted: bool,
    verified: bool,
    verified-by: (optional principal),
    verified-at: (optional uint)
  }
)

(define-map authorized-verifiers principal bool)

;; Authorization Functions
(define-read-only (is-contract-admin)
  (is-eq tx-sender (var-get contract-admin))
)

(define-read-only (is-authorized-verifier (verifier principal))
  (default-to false (map-get? authorized-verifiers verifier))
)

(define-read-only (is-project-owner (project-id (string-ascii 64)))
  (match (map-get? retrofit-projects { project-id: project-id })
    project (is-eq tx-sender (get project-owner project))
    false
  )
)

;; Admin Functions
(define-public (set-contract-admin (new-admin principal))
  (begin
    (asserts! (is-contract-admin) err-owner-only)
    (ok (var-set contract-admin new-admin))
  )
)

(define-public (add-verifier (verifier principal))
  (begin
    (asserts! (is-contract-admin) err-owner-only)
    (map-set authorized-verifiers verifier true)
    (ok true)
  )
)

(define-public (remove-verifier (verifier principal))
  (begin
    (asserts! (is-contract-admin) err-owner-only)
    (map-set authorized-verifiers verifier false)
    (ok true)
  )
)

(define-public (set-min-baseline-days (days uint))
  (begin
    (asserts! (is-contract-admin) err-owner-only)
    (asserts! (>= days u30) err-invalid-data)
    (ok (var-set min-baseline-days days))
  )
)

;; Project Management Functions
(define-public (create-retrofit-project
    (project-id (string-ascii 64))
    (building-id (string-ascii 64))
    (baseline-start uint)
    (baseline-end uint)
  )
  (begin
    (asserts! (is-none (map-get? retrofit-projects { project-id: project-id })) err-project-exists)
    (asserts! (> baseline-end baseline-start) err-invalid-period)
    (asserts! (>= (- baseline-end baseline-start) (* (var-get min-baseline-days) u86400)) err-insufficient-data)
    
    (map-set retrofit-projects
      { project-id: project-id }
      {
        building-id: building-id,
        project-owner: tx-sender,
        status: status-baseline,
        baseline-start: baseline-start,
        baseline-end: baseline-end,
        retrofit-start: u0,
        retrofit-end: u0,
        performance-start: u0,
        created-at: stacks-block-height
      }
    )
    (var-set total-projects (+ (var-get total-projects) u1))
    (ok true)
  )
)

(define-public (set-baseline-metrics
    (project-id (string-ascii 64))
    (avg-kwh uint)
    (avg-therm uint)
    (total-kwh uint)
    (total-therm uint)
    (data-points uint)
    (weather-coefficient int)
    (standard-deviation uint)
  )
  (let
    (
      (project (unwrap! (map-get? retrofit-projects { project-id: project-id }) err-project-not-found))
    )
    (asserts! (or (is-contract-admin) (is-project-owner project-id)) err-unauthorized)
    (asserts! (is-eq (get status project) status-baseline) err-invalid-status)
    (asserts! (> data-points u0) err-insufficient-data)
    
    (map-set baseline-metrics
      { project-id: project-id }
      {
        avg-kwh: avg-kwh,
        avg-therm: avg-therm,
        total-kwh: total-kwh,
        total-therm: total-therm,
        data-points: data-points,
        weather-coefficient: weather-coefficient,
        standard-deviation: standard-deviation,
        confidence-interval: (/ (* standard-deviation (var-get confidence-level)) u100)
      }
    )
    (ok true)
  )
)

(define-public (start-retrofit-period
    (project-id (string-ascii 64))
    (retrofit-start uint)
  )
  (let
    (
      (project (unwrap! (map-get? retrofit-projects { project-id: project-id }) err-project-not-found))
    )
    (asserts! (or (is-contract-admin) (is-project-owner project-id)) err-unauthorized)
    (asserts! (is-eq (get status project) status-baseline) err-invalid-status)
    (asserts! (>= retrofit-start (get baseline-end project)) err-invalid-period)
    
    (map-set retrofit-projects
      { project-id: project-id }
      (merge project {
        status: status-retrofit,
        retrofit-start: retrofit-start
      })
    )
    (ok true)
  )
)

(define-public (complete-retrofit-period
    (project-id (string-ascii 64))
    (retrofit-end uint)
    (performance-start uint)
  )
  (let
    (
      (project (unwrap! (map-get? retrofit-projects { project-id: project-id }) err-project-not-found))
    )
    (asserts! (or (is-contract-admin) (is-project-owner project-id)) err-unauthorized)
    (asserts! (is-eq (get status project) status-retrofit) err-invalid-status)
    (asserts! (> retrofit-end (get retrofit-start project)) err-invalid-period)
    (asserts! (>= performance-start retrofit-end) err-invalid-period)
    
    (map-set retrofit-projects
      { project-id: project-id }
      (merge project {
        status: status-performance,
        retrofit-end: retrofit-end,
        performance-start: performance-start
      })
    )
    (ok true)
  )
)

(define-public (submit-performance-metrics
    (project-id (string-ascii 64))
    (period uint)
    (avg-kwh uint)
    (avg-therm uint)
    (total-kwh uint)
    (total-therm uint)
    (data-points uint)
  )
  (let
    (
      (project (unwrap! (map-get? retrofit-projects { project-id: project-id }) err-project-not-found))
    )
    (asserts! (or (is-contract-admin) (is-project-owner project-id)) err-unauthorized)
    (asserts! (is-eq (get status project) status-performance) err-invalid-status)
    (asserts! (> data-points u0) err-insufficient-data)
    
    (map-set performance-metrics
      { project-id: project-id, period: period }
      {
        avg-kwh: avg-kwh,
        avg-therm: avg-therm,
        total-kwh: total-kwh,
        total-therm: total-therm,
        data-points: data-points,
        timestamp: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (calculate-and-verify-savings
    (project-id (string-ascii 64))
    (period uint)
  )
  (let
    (
      (baseline (unwrap! (map-get? baseline-metrics { project-id: project-id }) err-project-not-found))
      (performance (unwrap! (map-get? performance-metrics { project-id: project-id, period: period }) err-project-not-found))
      (kwh-savings (if (> (get avg-kwh baseline) (get avg-kwh performance))
        (- (get avg-kwh baseline) (get avg-kwh performance))
        u0
      ))
      (therm-savings (if (> (get avg-therm baseline) (get avg-therm performance))
        (- (get avg-therm baseline) (get avg-therm performance))
        u0
      ))
    )
    (asserts! (is-authorized-verifier tx-sender) err-unauthorized)
    
    (map-set savings-calculations
      { project-id: project-id, period: period }
      {
        kwh-savings: kwh-savings,
        therm-savings: therm-savings,
        kwh-savings-percent: (if (> (get avg-kwh baseline) u0)
          (/ (* kwh-savings u100) (get avg-kwh baseline))
          u0
        ),
        therm-savings-percent: (if (> (get avg-therm baseline) u0)
          (/ (* therm-savings u100) (get avg-therm baseline))
          u0
        ),
        weather-adjusted: true,
        verified: true,
        verified-by: (some tx-sender),
        verified-at: (some stacks-block-height)
      }
    )
    (ok {
      kwh-savings: kwh-savings,
      therm-savings: therm-savings
    })
  )
)

;; Read-Only Functions
(define-read-only (get-project (project-id (string-ascii 64)))
  (map-get? retrofit-projects { project-id: project-id })
)

(define-read-only (get-baseline-metrics (project-id (string-ascii 64)))
  (map-get? baseline-metrics { project-id: project-id })
)

(define-read-only (get-performance-metrics (project-id (string-ascii 64)) (period uint))
  (map-get? performance-metrics { project-id: project-id, period: period })
)

(define-read-only (get-savings (project-id (string-ascii 64)) (period uint))
  (map-get? savings-calculations { project-id: project-id, period: period })
)

(define-read-only (get-total-projects)
  (ok (var-get total-projects))
)

(define-read-only (get-contract-admin)
  (ok (var-get contract-admin))
)

;; title: retrofit-baseliner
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

