;; Customer Loyalty Punch Card Smart Contract
;; Robust implementation with full feature set

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant PUNCHES-PER-REWARD u10)
(define-constant REWARD-AMOUNT u100)
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INVALID-CUSTOMER (err u101))
(define-constant ERR-INSUFFICIENT-PUNCHES (err u102))
(define-constant ERR-ALREADY-REGISTERED (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))

;; Data Maps
(define-map customers
  { customer: principal }
  {
    punches: uint,
    rewards-redeemed: uint,
    registration-block: uint,
    active: bool
  }
)

(define-map punch-history
  { customer: principal, punch-id: uint }
  {
    amount: uint,
    timestamp: uint,
    merchant: principal
  }
)

(define-data-var punch-counter uint u0)
(define-data-var total-punches-issued uint u0)
(define-data-var total-rewards-redeemed uint u0)

;; Register new customer
(define-public (register-customer)
  (let ((customer tx-sender))
    (asserts! (is-none (map-get? customers { customer: customer })) ERR-ALREADY-REGISTERED)
    (ok (map-set customers
      { customer: customer }
      {
        punches: u0,
        rewards-redeemed: u0,
        registration-block: block-height,
        active: true
      }
    ))
  )
)

;; Add punches to customer account
(define-public (add-punches (customer principal) (amount uint))
  (let (
    (customer-data (map-get? customers { customer: customer }))
    (punch-id (var-get punch-counter))
  )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-some customer-data) ERR-INVALID-CUSTOMER)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)
    (let ((data (unwrap! customer-data ERR-INVALID-CUSTOMER)))
      (asserts! (get active data) ERR-INVALID-CUSTOMER)
      (map-set customers
        { customer: customer }
        (merge data { punches: (+ (get punches data) amount) })
      )
      (map-set punch-history
        { customer: customer, punch-id: punch-id }
        {
          amount: amount,
          timestamp: block-height,
          merchant: tx-sender
        }
      )
      (var-set punch-counter (+ punch-id u1))
      (var-set total-punches-issued (+ (var-get total-punches-issued) amount))
      (ok punch-id)
    )
  )
)

;; Redeem reward when customer reaches threshold
(define-public (redeem-reward (customer principal))
  (let (
    (customer-data (map-get? customers { customer: customer }))
  )
    (asserts! (is-eq tx-sender customer) ERR-UNAUTHORIZED)
    (asserts! (is-some customer-data) ERR-INVALID-CUSTOMER)
    (let ((data (unwrap! customer-data ERR-INVALID-CUSTOMER)))
      (asserts! (>= (get punches data) PUNCHES-PER-REWARD) ERR-INSUFFICIENT-PUNCHES)
      (map-set customers
        { customer: customer }
        (merge data {
          punches: (- (get punches data) PUNCHES-PER-REWARD),
          rewards-redeemed: (+ (get rewards-redeemed data) u1)
        })
      )
      (var-set total-rewards-redeemed (+ (var-get total-rewards-redeemed) u1))
      (ok REWARD-AMOUNT)
    )
  )
)

;; Get customer punch balance
(define-read-only (get-customer-punches (customer principal))
  (match (map-get? customers { customer: customer })
    data (ok (get punches data))
    (err ERR-INVALID-CUSTOMER)
  )
)

;; Get customer rewards redeemed
(define-read-only (get-rewards-redeemed (customer principal))
  (match (map-get? customers { customer: customer })
    data (ok (get rewards-redeemed data))
    (err ERR-INVALID-CUSTOMER)
  )
)

;; Get customer registration info
(define-read-only (get-customer-info (customer principal))
  (match (map-get? customers { customer: customer })
    data (ok data)
    (err ERR-INVALID-CUSTOMER)
  )
)

;; Get punch history entry
(define-read-only (get-punch-history (customer principal) (punch-id uint))
  (match (map-get? punch-history { customer: customer, punch-id: punch-id })
    history (ok history)
    (err ERR-INVALID-CUSTOMER)
  )
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  (ok {
    total-punches: (var-get total-punches-issued),
    total-rewards: (var-get total-rewards-redeemed),
    active-punch-counter: (var-get punch-counter)
  })
)

;; Deactivate customer account
(define-public (deactivate-customer (customer principal))
  (let ((customer-data (map-get? customers { customer: customer })))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-some customer-data) ERR-INVALID-CUSTOMER)
    (let ((data (unwrap! customer-data ERR-INVALID-CUSTOMER)))
      (ok (map-set customers
        { customer: customer }
        (merge data { active: false })
      ))
    )
  )
)

;; Check if customer is active
(define-read-only (is-customer-active (customer principal))
  (match (map-get? customers { customer: customer })
    data (ok (get active data))
    (err ERR-INVALID-CUSTOMER)
  )
)

;; Calculate rewards available
(define-read-only (get-available-rewards (customer principal))
  (match (map-get? customers { customer: customer })
    data (ok (/ (get punches data) PUNCHES-PER-REWARD))
    (err ERR-INVALID-CUSTOMER)
  )
)
