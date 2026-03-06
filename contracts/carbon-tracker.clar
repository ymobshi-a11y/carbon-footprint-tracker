;; Tokenized Carbon Footprint Tracker
;; A blockchain system where users earn green tokens for verified emission reduction actions

;; Constants for error handling
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-not-registered (err u102))
(define-constant err-already-registered (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-invalid-action-type (err u105))
(define-constant err-action-not-found (err u106))
(define-constant err-already-verified (err u107))
(define-constant err-not-pending (err u108))
(define-constant err-insufficient-tokens (err u109))
(define-constant err-invalid-reduction (err u110))
(define-constant err-duplicate-submission (err u111))
(define-constant err-contract-paused (err u112))
(define-constant err-verifier-exists (err u113))
(define-constant err-not-verifier (err u114))
(define-constant err-self-verification (err u115))

;; Action type constants
(define-constant action-type-public-transit u1)
(define-constant action-type-cycling u2)
(define-constant action-type-carpooling u3)
(define-constant action-type-solar-install u4)
(define-constant action-type-energy-efficient u5)
(define-constant action-type-recycling u6)
(define-constant action-type-composting u7)
(define-constant action-type-plant-based-meal u8)
(define-constant action-type-ev-charging u9)
(define-constant action-type-zero-waste u10)

;; Verification status constants
(define-constant status-pending u0)
(define-constant status-approved u1)
(define-constant status-rejected u2)

;; Global data variables
(define-data-var total-users uint u0)
(define-data-var total-actions-submitted uint u0)
(define-data-var total-actions-verified uint u0)
(define-data-var total-emissions-reduced uint u0)
(define-data-var total-green-tokens-distributed uint u0)
(define-data-var action-counter uint u0)
(define-data-var contract-paused bool false)
(define-data-var token-per-kg-co2 uint u10)

;; Data Maps

;; User profile storage with comprehensive tracking
(define-map user-profiles
  principal
  {
    registered-at: uint,
    total-emissions-reduced: uint,
    total-green-tokens: uint,
    tokens-earned: uint,
    tokens-spent: uint,
    actions-submitted: uint,
    actions-verified: uint,
    last-action-at: uint,
    reputation-score: uint
  }
)

;; Action submissions for verification
(define-map action-submissions
  uint
  {
    user: principal,
    action-type: uint,
    emission-reduction-kg: uint,
    description: (string-ascii 200),
    proof-hash: (string-ascii 64),
    submitted-at: uint,
    verification-status: uint,
    verified-by: (optional principal),
    verified-at: (optional uint),
    tokens-awarded: uint,
    rejection-reason: (optional (string-ascii 100))
  }
)

;; Verifier authorization list
(define-map authorized-verifiers
  principal
  {
    authorized-at: uint,
    total-verifications: uint,
    approved-count: uint,
    rejected-count: uint,
    is-active: bool
  }
)

;; Action type configuration with reward rates
(define-map action-type-config
  uint
  {
    name: (string-ascii 50),
    base-reward-multiplier: uint,
    min-reduction-kg: uint,
    max-reduction-kg: uint,
    is-active: bool
  }
)

;; User action history for duplicate detection
(define-map user-action-history
  { user: principal, action-id: uint }
  bool
)

;; Leaderboard tracking
(define-map leaderboard-entries
  principal
  uint
)

;; Daily action limits per user
(define-map daily-action-count
  { user: principal, day: uint }
  uint
)

;; Read-only functions

(define-read-only (get-user-profile (user principal))
  (map-get? user-profiles user)
)

(define-read-only (get-action-submission (action-id uint))
  (map-get? action-submissions action-id)
)

(define-read-only (is-user-registered (user principal))
  (is-some (map-get? user-profiles user))
)

(define-read-only (is-verifier (user principal))
  (match (map-get? authorized-verifiers user)
    verifier (get is-active verifier)
    false
  )
)

(define-read-only (get-user-token-balance (user principal))
  (match (map-get? user-profiles user)
    profile (ok (get total-green-tokens profile))
    err-not-registered
  )
)

(define-read-only (get-total-emissions-reduced-globally)
  (ok (var-get total-emissions-reduced))
)

(define-read-only (get-total-tokens-distributed)
  (ok (var-get total-green-tokens-distributed))
)

(define-read-only (get-total-verified-actions)
  (ok (var-get total-actions-verified))
)

(define-read-only (get-contract-stats)
  (ok {
    total-users: (var-get total-users),
    total-actions-submitted: (var-get total-actions-submitted),
    total-actions-verified: (var-get total-actions-verified),
    total-emissions-reduced: (var-get total-emissions-reduced),
    total-tokens-distributed: (var-get total-green-tokens-distributed),
    contract-paused: (var-get contract-paused)
  })
)

(define-read-only (get-action-type-details (action-type uint))
  (map-get? action-type-config action-type)
)

(define-read-only (get-verifier-stats (verifier principal))
  (map-get? authorized-verifiers verifier)
)

(define-read-only (calculate-token-reward (emission-reduction-kg uint) (action-type uint))
  (let
    (
      (config (unwrap! (map-get? action-type-config action-type) (err err-invalid-action-type)))
      (multiplier (get base-reward-multiplier config))
      (base-tokens (* emission-reduction-kg (var-get token-per-kg-co2)))
    )
    (ok (* base-tokens multiplier))
  )
)

(define-read-only (get-leaderboard-position (user principal))
  (ok (default-to u0 (map-get? leaderboard-entries user)))
)

(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

;; Public functions

;; User registration
(define-public (register-user)
  (let
    (
      (caller tx-sender)
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (is-none (map-get? user-profiles caller)) err-already-registered)
    
    (map-set user-profiles caller {
      registered-at: stacks-block-height,
      total-emissions-reduced: u0,
      total-green-tokens: u0,
      tokens-earned: u0,
      tokens-spent: u0,
      actions-submitted: u0,
      actions-verified: u0,
      last-action-at: u0,
      reputation-score: u100
    })
    
    (map-set leaderboard-entries caller u0)
    (var-set total-users (+ (var-get total-users) u1))
    (ok true)
  )
)

;; Submit emission reduction action for verification
(define-public (submit-action (action-type uint) (emission-reduction-kg uint) (description (string-ascii 200)) (proof-hash (string-ascii 64)))
  (let
    (
      (caller tx-sender)
      (profile (unwrap! (map-get? user-profiles caller) err-not-registered))
      (action-config (unwrap! (map-get? action-type-config action-type) err-invalid-action-type))
      (action-id (+ (var-get action-counter) u1))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (> emission-reduction-kg u0) err-invalid-amount)
    (asserts! (get is-active action-config) err-invalid-action-type)
    (asserts! (>= emission-reduction-kg (get min-reduction-kg action-config)) err-invalid-reduction)
    (asserts! (<= emission-reduction-kg (get max-reduction-kg action-config)) err-invalid-reduction)
    
    (map-set action-submissions action-id {
      user: caller,
      action-type: action-type,
      emission-reduction-kg: emission-reduction-kg,
      description: description,
      proof-hash: proof-hash,
      submitted-at: stacks-block-height,
      verification-status: status-pending,
      verified-by: none,
      verified-at: none,
      tokens-awarded: u0,
      rejection-reason: none
    })
    
    (map-set user-profiles caller
      (merge profile {
        actions-submitted: (+ (get actions-submitted profile) u1),
        last-action-at: stacks-block-height
      })
    )
    
    (var-set action-counter action-id)
    (var-set total-actions-submitted (+ (var-get total-actions-submitted) u1))
    (ok action-id)
  )
)

;; Verify submitted action (verifier only)
(define-public (verify-action (action-id uint) (approve bool) (rejection-reason (optional (string-ascii 100))))
  (let
    (
      (caller tx-sender)
      (verifier-info (unwrap! (map-get? authorized-verifiers caller) err-not-verifier))
      (action (unwrap! (map-get? action-submissions action-id) err-action-not-found))
      (user (get user action))
      (user-profile (unwrap! (map-get? user-profiles user) err-not-registered))
      (action-config (unwrap! (map-get? action-type-config (get action-type action)) err-invalid-action-type))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (get is-active verifier-info) err-not-authorized)
    (asserts! (is-eq (get verification-status action) status-pending) err-not-pending)
    (asserts! (not (is-eq caller user)) err-self-verification)
    
    (if approve
      (let
        (
          (emission-reduction (get emission-reduction-kg action))
          (multiplier (get base-reward-multiplier action-config))
          (tokens-to-award (* (* emission-reduction (var-get token-per-kg-co2)) multiplier))
        )
        (map-set action-submissions action-id
          (merge action {
            verification-status: status-approved,
            verified-by: (some caller),
            verified-at: (some stacks-block-height),
            tokens-awarded: tokens-to-award
          })
        )
        
        (map-set user-profiles user
          (merge user-profile {
            total-emissions-reduced: (+ (get total-emissions-reduced user-profile) emission-reduction),
            total-green-tokens: (+ (get total-green-tokens user-profile) tokens-to-award),
            tokens-earned: (+ (get tokens-earned user-profile) tokens-to-award),
            actions-verified: (+ (get actions-verified user-profile) u1),
            reputation-score: (+ (get reputation-score user-profile) u10)
          })
        )
        
        (map-set leaderboard-entries user (+ (get total-emissions-reduced user-profile) emission-reduction))
        
        (map-set authorized-verifiers caller
          (merge verifier-info {
            total-verifications: (+ (get total-verifications verifier-info) u1),
            approved-count: (+ (get approved-count verifier-info) u1)
          })
        )
        
        (var-set total-actions-verified (+ (var-get total-actions-verified) u1))
        (var-set total-emissions-reduced (+ (var-get total-emissions-reduced) emission-reduction))
        (var-set total-green-tokens-distributed (+ (var-get total-green-tokens-distributed) tokens-to-award))
        (ok true)
      )
      (begin
        (map-set action-submissions action-id
          (merge action {
            verification-status: status-rejected,
            verified-by: (some caller),
            verified-at: (some stacks-block-height),
            rejection-reason: rejection-reason
          })
        )
        
        (map-set authorized-verifiers caller
          (merge verifier-info {
            total-verifications: (+ (get total-verifications verifier-info) u1),
            rejected-count: (+ (get rejected-count verifier-info) u1)
          })
        )
        
        (ok false)
      )
    )
  )
)

;; Spend green tokens (placeholder for future marketplace)
(define-public (spend-tokens (amount uint))
  (let
    (
      (caller tx-sender)
      (profile (unwrap! (map-get? user-profiles caller) err-not-registered))
    )
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (get total-green-tokens profile) amount) err-insufficient-tokens)
    
    (map-set user-profiles caller
      (merge profile {
        total-green-tokens: (- (get total-green-tokens profile) amount),
        tokens-spent: (+ (get tokens-spent profile) amount)
      })
    )
    
    (ok true)
  )
)

;; Admin functions

;; Add authorized verifier
(define-public (add-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (map-get? authorized-verifiers verifier)) err-verifier-exists)
    
    (map-set authorized-verifiers verifier {
      authorized-at: stacks-block-height,
      total-verifications: u0,
      approved-count: u0,
      rejected-count: u0,
      is-active: true
    })
    
    (ok true)
  )
)

;; Remove or deactivate verifier
(define-public (deactivate-verifier (verifier principal))
  (let
    (
      (verifier-info (unwrap! (map-get? authorized-verifiers verifier) err-not-verifier))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-verifiers verifier
      (merge verifier-info {
        is-active: false
      })
    )
    
    (ok true)
  )
)

;; Pause contract in emergency
(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused true)
    (ok true)
  )
)

;; Resume contract
(define-public (resume-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused false)
    (ok true)
  )
)

;; Update token reward rate
(define-public (update-token-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-rate u0) err-invalid-amount)
    (var-set token-per-kg-co2 new-rate)
    (ok true)
  )
)

;; Configure action type
(define-public (configure-action-type (action-type uint) (name (string-ascii 50)) (multiplier uint) (min-kg uint) (max-kg uint) (active bool))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> action-type u0) err-invalid-action-type)
    (asserts! (> multiplier u0) err-invalid-amount)
    
    (map-set action-type-config action-type {
      name: name,
      base-reward-multiplier: multiplier,
      min-reduction-kg: min-kg,
      max-reduction-kg: max-kg,
      is-active: active
    })
    
    (ok true)
  )
)

;; Initialize default action types
(define-public (initialize-action-types)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set action-type-config action-type-public-transit {
      name: "Public Transit",
      base-reward-multiplier: u1,
      min-reduction-kg: u1,
      max-reduction-kg: u50,
      is-active: true
    })
    
    (map-set action-type-config action-type-cycling {
      name: "Cycling",
      base-reward-multiplier: u1,
      min-reduction-kg: u1,
      max-reduction-kg: u30,
      is-active: true
    })
    
    (map-set action-type-config action-type-carpooling {
      name: "Carpooling",
      base-reward-multiplier: u1,
      min-reduction-kg: u2,
      max-reduction-kg: u100,
      is-active: true
    })
    
    (map-set action-type-config action-type-solar-install {
      name: "Solar Installation",
      base-reward-multiplier: u5,
      min-reduction-kg: u100,
      max-reduction-kg: u5000,
      is-active: true
    })
    
    (map-set action-type-config action-type-energy-efficient {
      name: "Energy Efficiency",
      base-reward-multiplier: u2,
      min-reduction-kg: u10,
      max-reduction-kg: u500,
      is-active: true
    })
    
    (map-set action-type-config action-type-recycling {
      name: "Recycling",
      base-reward-multiplier: u1,
      min-reduction-kg: u1,
      max-reduction-kg: u20,
      is-active: true
    })
    
    (map-set action-type-config action-type-composting {
      name: "Composting",
      base-reward-multiplier: u1,
      min-reduction-kg: u1,
      max-reduction-kg: u15,
      is-active: true
    })
    
    (map-set action-type-config action-type-plant-based-meal {
      name: "Plant-Based Meal",
      base-reward-multiplier: u1,
      min-reduction-kg: u1,
      max-reduction-kg: u10,
      is-active: true
    })
    
    (map-set action-type-config action-type-ev-charging {
      name: "EV Charging",
      base-reward-multiplier: u2,
      min-reduction-kg: u5,
      max-reduction-kg: u200,
      is-active: true
    })
    
    (map-set action-type-config action-type-zero-waste {
      name: "Zero Waste Initiative",
      base-reward-multiplier: u2,
      min-reduction-kg: u5,
      max-reduction-kg: u100,
      is-active: true
    })
    
    (ok true)
  )
)

