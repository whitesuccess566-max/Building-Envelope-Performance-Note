;; Payout Schedule Contract
;; Payments per verified kWh/therm savings with persistence checks
;; Manages automated payment disbursement based on verified energy savings

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-invalid-data (err u301))
(define-constant err-schedule-exists (err u302))
(define-constant err-schedule-not-found (err u303))
(define-constant err-unauthorized (err u304))
(define-constant err-insufficient-funds (err u305))
(define-constant err-payment-already-made (err u306))
(define-constant err-savings-not-verified (err u307))
(define-constant err-persistence-check-failed (err u308))

;; Payment Status
(define-constant status-pending u1)
(define-constant status-approved u2)
(define-constant status-paid u3)
(define-constant status-rejected u4)

;; Data Variables
(define-data-var contract-admin principal contract-owner)
(define-data-var total-schedules uint u0)
(define-data-var total-payments-made uint u0)
(define-data-var total-stx-disbursed uint u0)
(define-data-var default-kwh-rate uint u50)
(define-data-var default-therm-rate uint u100)
(define-data-var persistence-threshold uint u90)

;; Data Maps
(define-map payment-schedules
  { schedule-id: (string-ascii 64) }
  {
    project-id: (string-ascii 64),
    beneficiary: principal,
    kwh-rate: uint,
    therm-rate: uint,
    payment-frequency: uint,
    total-periods: uint,
    start-period: uint,
    escrow-amount: uint,
    created-at: uint,
    active: bool
  }
)

(define-map payment-records
  { schedule-id: (string-ascii 64), period: uint }
  {
    kwh-savings: uint,
    therm-savings: uint,
    kwh-payment: uint,
    therm-payment: uint,
    total-payment: uint,
    status: uint,
    verified-at: uint,
    paid-at: (optional uint),
    paid-by: (optional principal)
  }
)

(define-map escrow-balances
  { schedule-id: (string-ascii 64) }
  { balance: uint, deposited-by: principal }
)

(define-map persistence-tracking
  { schedule-id: (string-ascii 64), period: uint }
  {
    period-savings: uint,
    cumulative-savings: uint,
    persistence-score: uint,
    check-passed: bool,
    checked-at: uint
  }
)

(define-map authorized-approvers principal bool)

;; Authorization Functions
(define-read-only (is-contract-admin)
  (is-eq tx-sender (var-get contract-admin))
)

(define-read-only (is-authorized-approver (approver principal))
  (default-to false (map-get? authorized-approvers approver))
)

;; Admin Functions
(define-public (set-contract-admin (new-admin principal))
  (begin
    (asserts! (is-contract-admin) err-owner-only)
    (ok (var-set contract-admin new-admin))
  )
)

(define-public (add-approver (approver principal))
  (begin
    (asserts! (is-contract-admin) err-owner-only)
    (map-set authorized-approvers approver true)
    (ok true)
  )
)

(define-public (remove-approver (approver principal))
  (begin
    (asserts! (is-contract-admin) err-owner-only)
    (map-set authorized-approvers approver false)
    (ok true)
  )
)

(define-public (set-default-rates (kwh-rate uint) (therm-rate uint))
  (begin
    (asserts! (is-contract-admin) err-owner-only)
    (asserts! (> kwh-rate u0) err-invalid-data)
    (asserts! (> therm-rate u0) err-invalid-data)
    (var-set default-kwh-rate kwh-rate)
    (var-set default-therm-rate therm-rate)
    (ok true)
  )
)

(define-public (set-persistence-threshold (threshold uint))
  (begin
    (asserts! (is-contract-admin) err-owner-only)
    (asserts! (<= threshold u100) err-invalid-data)
    (ok (var-set persistence-threshold threshold))
  )
)

;; Payment Schedule Management
(define-public (create-payment-schedule
    (schedule-id (string-ascii 64))
    (project-id (string-ascii 64))
    (beneficiary principal)
    (kwh-rate uint)
    (therm-rate uint)
    (payment-frequency uint)
    (total-periods uint)
    (start-period uint)
  )
  (begin
    (asserts! (is-none (map-get? payment-schedules { schedule-id: schedule-id })) err-schedule-exists)
    (asserts! (> kwh-rate u0) err-invalid-data)
    (asserts! (> therm-rate u0) err-invalid-data)
    (asserts! (> total-periods u0) err-invalid-data)
    
    (map-set payment-schedules
      { schedule-id: schedule-id }
      {
        project-id: project-id,
        beneficiary: beneficiary,
        kwh-rate: kwh-rate,
        therm-rate: therm-rate,
        payment-frequency: payment-frequency,
        total-periods: total-periods,
        start-period: start-period,
        escrow-amount: u0,
        created-at: stacks-block-height,
        active: true
      }
    )
    (var-set total-schedules (+ (var-get total-schedules) u1))
    (ok true)
  )
)

;; Escrow Management
(define-public (deposit-to-escrow (schedule-id (string-ascii 64)) (amount uint))
  (let
    (
      (schedule (unwrap! (map-get? payment-schedules { schedule-id: schedule-id }) err-schedule-not-found))
      (current-balance (default-to { balance: u0, deposited-by: tx-sender } 
        (map-get? escrow-balances { schedule-id: schedule-id })))
    )
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set escrow-balances
      { schedule-id: schedule-id }
      { balance: (+ (get balance current-balance) amount), deposited-by: tx-sender }
    )
    (map-set payment-schedules
      { schedule-id: schedule-id }
      (merge schedule { escrow-amount: (+ (get escrow-amount schedule) amount) })
    )
    (ok true)
  )
)

;; Persistence Check
(define-public (check-persistence
    (schedule-id (string-ascii 64))
    (period uint)
    (period-savings uint)
    (cumulative-savings uint)
  )
  (let
    (
      (schedule (unwrap! (map-get? payment-schedules { schedule-id: schedule-id }) err-schedule-not-found))
      (expected-savings (/ (* cumulative-savings (var-get persistence-threshold)) u100))
      (check-passed (>= period-savings expected-savings))
    )
    (asserts! (or (is-contract-admin) (is-authorized-approver tx-sender)) err-unauthorized)
    
    (map-set persistence-tracking
      { schedule-id: schedule-id, period: period }
      {
        period-savings: period-savings,
        cumulative-savings: cumulative-savings,
        persistence-score: (if (> cumulative-savings u0)
          (/ (* period-savings u100) cumulative-savings)
          u0
        ),
        check-passed: check-passed,
        checked-at: stacks-block-height
      }
    )
    (ok check-passed)
  )
)

;; Submit Payment Request
(define-public (submit-payment-request
    (schedule-id (string-ascii 64))
    (period uint)
    (kwh-savings uint)
    (therm-savings uint)
  )
  (let
    (
      (schedule (unwrap! (map-get? payment-schedules { schedule-id: schedule-id }) err-schedule-not-found))
      (kwh-payment (* kwh-savings (get kwh-rate schedule)))
      (therm-payment (* therm-savings (get therm-rate schedule)))
      (total-payment (+ kwh-payment therm-payment))
    )
    (asserts! (is-none (map-get? payment-records { schedule-id: schedule-id, period: period })) err-payment-already-made)
    (asserts! (get active schedule) err-invalid-data)
    
    (map-set payment-records
      { schedule-id: schedule-id, period: period }
      {
        kwh-savings: kwh-savings,
        therm-savings: therm-savings,
        kwh-payment: kwh-payment,
        therm-payment: therm-payment,
        total-payment: total-payment,
        status: status-pending,
        verified-at: stacks-block-height,
        paid-at: none,
        paid-by: none
      }
    )
    (ok total-payment)
  )
)

;; Approve and Process Payment
(define-public (approve-and-pay
    (schedule-id (string-ascii 64))
    (period uint)
  )
  (let
    (
      (schedule (unwrap! (map-get? payment-schedules { schedule-id: schedule-id }) err-schedule-not-found))
      (payment (unwrap! (map-get? payment-records { schedule-id: schedule-id, period: period }) err-schedule-not-found))
      (escrow (unwrap! (map-get? escrow-balances { schedule-id: schedule-id }) err-insufficient-funds))
      (persistence (map-get? persistence-tracking { schedule-id: schedule-id, period: period }))
    )
    (asserts! (is-authorized-approver tx-sender) err-unauthorized)
    (asserts! (is-eq (get status payment) status-pending) err-payment-already-made)
    (asserts! (>= (get balance escrow) (get total-payment payment)) err-insufficient-funds)
    
    ;; Check persistence if tracking exists
    (match persistence
      tracking (asserts! (get check-passed tracking) err-persistence-check-failed)
      true
    )
    
    ;; Transfer payment
    (try! (as-contract (stx-transfer? (get total-payment payment) tx-sender (get beneficiary schedule))))
    
    ;; Update records
    (map-set payment-records
      { schedule-id: schedule-id, period: period }
      (merge payment {
        status: status-paid,
        paid-at: (some stacks-block-height),
        paid-by: (some tx-sender)
      })
    )
    
    (map-set escrow-balances
      { schedule-id: schedule-id }
      (merge escrow { balance: (- (get balance escrow) (get total-payment payment)) })
    )
    
    (var-set total-payments-made (+ (var-get total-payments-made) u1))
    (var-set total-stx-disbursed (+ (var-get total-stx-disbursed) (get total-payment payment)))
    
    (ok (get total-payment payment))
  )
)

;; Deactivate Schedule
(define-public (deactivate-schedule (schedule-id (string-ascii 64)))
  (let
    (
      (schedule (unwrap! (map-get? payment-schedules { schedule-id: schedule-id }) err-schedule-not-found))
    )
    (asserts! (is-contract-admin) err-owner-only)
    (map-set payment-schedules
      { schedule-id: schedule-id }
      (merge schedule { active: false })
    )
    (ok true)
  )
)

;; Read-Only Functions
(define-read-only (get-schedule (schedule-id (string-ascii 64)))
  (map-get? payment-schedules { schedule-id: schedule-id })
)

(define-read-only (get-payment-record (schedule-id (string-ascii 64)) (period uint))
  (map-get? payment-records { schedule-id: schedule-id, period: period })
)

(define-read-only (get-escrow-balance (schedule-id (string-ascii 64)))
  (map-get? escrow-balances { schedule-id: schedule-id })
)

(define-read-only (get-persistence-tracking (schedule-id (string-ascii 64)) (period uint))
  (map-get? persistence-tracking { schedule-id: schedule-id, period: period })
)

(define-read-only (get-total-schedules)
  (ok (var-get total-schedules))
)

(define-read-only (get-total-payments)
  (ok (var-get total-payments-made))
)

(define-read-only (get-total-disbursed)
  (ok (var-get total-stx-disbursed))
)

(define-read-only (calculate-expected-payment
    (schedule-id (string-ascii 64))
    (kwh-savings uint)
    (therm-savings uint)
  )
  (let
    (
      (schedule (unwrap! (map-get? payment-schedules { schedule-id: schedule-id }) err-schedule-not-found))
    )
    (ok {
      kwh-payment: (* kwh-savings (get kwh-rate schedule)),
      therm-payment: (* therm-savings (get therm-rate schedule)),
      total-payment: (+ (* kwh-savings (get kwh-rate schedule)) 
                       (* therm-savings (get therm-rate schedule)))
    })
  )
)

;; title: payout-schedule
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

