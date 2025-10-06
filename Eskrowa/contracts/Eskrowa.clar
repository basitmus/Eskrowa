;; Eskrowa Smart Contract
;; A comprehensive freelance talent marketplace and escrow system

;; Constants
(define-constant platform-owner tx-sender)
(define-constant err-owner-required (err u300))
(define-constant err-record-missing (err u301))
(define-constant err-access-denied (err u302))
(define-constant err-invalid-input (err u303))
(define-constant err-already-registered (err u304))
(define-constant err-wrong-phase (err u305))
(define-constant err-insufficient-balance (err u306))
(define-constant err-platform-paused (err u307))

;; Data Variables
(define-data-var next-gig-id uint u1)
(define-data-var next-deliverable-id uint u1)
(define-data-var platform-paused bool false)
(define-data-var reviewer-payment uint u1000000) ;; 1 STX in microSTX

;; Gig Phase Enum
(define-constant phase-posted u0)
(define-constant phase-ongoing u1)
(define-constant phase-delivered u2)
(define-constant phase-approved u3)
(define-constant phase-cancelled u4)

;; Data Maps
(define-map freelance-gigs
  { gig-id: uint }
  {
    client: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    skill-category: (string-ascii 50),
    budget: uint,
    escrowed: uint,
    phase: uint,
    posted-at: uint,
    approved-at: (optional uint),
    reviewer: (optional principal)
  }
)

(define-map gig-deliverables
  { gig-id: uint, deliverable-id: uint }
  {
    description: (string-ascii 100),
    quality-score: uint,
    measurement-unit: (string-ascii 20),
    submitted-at: uint,
    approved: bool,
    reviewer: (optional principal)
  }
)

(define-map gig-freelancers
  { gig-id: uint, freelancer: principal }
  {
    payment: uint,
    paid-at: uint
  }
)

(define-map vetted-agencies
  { agency: principal }
  {
    agency-name: (string-ascii 100),
    vetted-at: uint,
    reviewer: principal
  }
)

(define-map talent-profiles
  { talent: principal }
  {
    username: (string-ascii 100),
    rating: uint,
    total-earned: uint,
    gigs-posted: uint,
    gigs-delivered: uint
  }
)

;; Authorization Maps
(define-map quality-reviewers
  { reviewer: principal }
  { authorized: bool }
)

;; Public Functions

;; Post a new freelance gig
(define-public (post-gig (title (string-ascii 100)) (description (string-ascii 500)) (skill-category (string-ascii 50)) (budget uint))
  (let (
    (gig-id (var-get next-gig-id))
    (current-height burn-block-height)
  )
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (> budget u0) err-invalid-input)
    
    (map-set freelance-gigs
      { gig-id: gig-id }
      {
        client: tx-sender,
        title: title,
        description: description,
        skill-category: skill-category,
        budget: budget,
        escrowed: u0,
        phase: phase-posted,
        posted-at: current-height,
        approved-at: none,
        reviewer: none
      }
    )
    
    ;; Update talent profile
    (update-talent-profile-gigs tx-sender)
    
    ;; Increment next gig ID
    (var-set next-gig-id (+ gig-id u1))
    
    (ok gig-id)
  )
)

;; Escrow payment for gig
(define-public (escrow-payment (gig-id uint) (payment uint))
  (let (
    (gig (unwrap! (map-get? freelance-gigs { gig-id: gig-id }) err-record-missing))
    (current-height burn-block-height)
  )
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (> payment u0) err-invalid-input)
    (asserts! (is-eq (get phase gig) phase-ongoing) err-wrong-phase)
    
    ;; Transfer STX from sender to contract
    (try! (stx-transfer? payment tx-sender (as-contract tx-sender)))
    
    ;; Update gig escrow
    (map-set freelance-gigs
      { gig-id: gig-id }
      (merge gig { escrowed: (+ (get escrowed gig) payment) })
    )
    
    ;; Record freelancer payment
    (map-set gig-freelancers
      { gig-id: gig-id, freelancer: tx-sender }
      {
        payment: (+ payment (default-to u0 (get payment (map-get? gig-freelancers { gig-id: gig-id, freelancer: tx-sender })))),
        paid-at: current-height
      }
    )
    
    ;; Update talent profile
    (update-talent-profile-earnings tx-sender payment)
    
    (ok true)
  )
)

;; Submit deliverable
(define-public (submit-deliverable (gig-id uint) (description (string-ascii 100)) (quality-score uint) (measurement-unit (string-ascii 20)))
  (let (
    (gig (unwrap! (map-get? freelance-gigs { gig-id: gig-id }) err-record-missing))
    (deliverable-id (var-get next-deliverable-id))
    (current-height burn-block-height)
  )
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (is-eq (get client gig) tx-sender) err-access-denied)
    (asserts! (>= (get phase gig) phase-ongoing) err-wrong-phase)
    
    (map-set gig-deliverables
      { gig-id: gig-id, deliverable-id: deliverable-id }
      {
        description: description,
        quality-score: quality-score,
        measurement-unit: measurement-unit,
        submitted-at: current-height,
        approved: false,
        reviewer: none
      }
    )
    
    (var-set next-deliverable-id (+ deliverable-id u1))
    
    (ok deliverable-id)
  )
)

;; Approve deliverable (only authorized reviewers)
(define-public (approve-deliverable (gig-id uint) (deliverable-id uint))
  (let (
    (deliverable (unwrap! (map-get? gig-deliverables { gig-id: gig-id, deliverable-id: deliverable-id }) err-record-missing))
    (reviewer-auth (default-to { authorized: false } (map-get? quality-reviewers { reviewer: tx-sender })))
  )
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (get authorized reviewer-auth) err-access-denied)
    
    (map-set gig-deliverables
      { gig-id: gig-id, deliverable-id: deliverable-id }
      (merge deliverable { approved: true, reviewer: (some tx-sender) })
    )
    
    (ok true)
  )
)

;; Approve gig completion (only authorized reviewers)
(define-public (approve-gig (gig-id uint))
  (let (
    (gig (unwrap! (map-get? freelance-gigs { gig-id: gig-id }) err-record-missing))
    (reviewer-auth (default-to { authorized: false } (map-get? quality-reviewers { reviewer: tx-sender })))
    (current-height burn-block-height)
  )
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (get authorized reviewer-auth) err-access-denied)
    (asserts! (is-eq (get phase gig) phase-delivered) err-wrong-phase)
    
    ;; Pay reviewer payment
    (try! (stx-transfer? (var-get reviewer-payment) tx-sender (as-contract tx-sender)))
    
    (map-set freelance-gigs
      { gig-id: gig-id }
      (merge gig { 
        phase: phase-approved,
        approved-at: (some current-height),
        reviewer: (some tx-sender)
      })
    )
    
    ;; Update client's rating
    (boost-talent-rating (get client gig) u10)
    
    (ok true)
  )
)

;; Start gig work (client only)
(define-public (start-gig (gig-id uint))
  (let (
    (gig (unwrap! (map-get? freelance-gigs { gig-id: gig-id }) err-record-missing))
  )
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (is-eq (get client gig) tx-sender) err-access-denied)
    (asserts! (is-eq (get phase gig) phase-posted) err-wrong-phase)
    
    (map-set freelance-gigs
      { gig-id: gig-id }
      (merge gig { phase: phase-ongoing })
    )
    
    (ok true)
  )
)

;; Mark gig as delivered (client only)
(define-public (mark-delivered (gig-id uint))
  (let (
    (gig (unwrap! (map-get? freelance-gigs { gig-id: gig-id }) err-record-missing))
  )
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (is-eq (get client gig) tx-sender) err-access-denied)
    (asserts! (is-eq (get phase gig) phase-ongoing) err-wrong-phase)
    
    (map-set freelance-gigs
      { gig-id: gig-id }
      (merge gig { phase: phase-delivered })
    )
    
    ;; Update talent profile
    (update-talent-profile-delivery tx-sender)
    
    (ok true)
  )
)

;; Release escrow (client only, for delivered gigs)
(define-public (release-escrow (gig-id uint) (amount uint))
  (let (
    (gig (unwrap! (map-get? freelance-gigs { gig-id: gig-id }) err-record-missing))
  )
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (is-eq (get client gig) tx-sender) err-access-denied)
    (asserts! (>= (get phase gig) phase-delivered) err-wrong-phase)
    (asserts! (<= amount (get escrowed gig)) err-insufficient-balance)
    
    ;; Transfer STX from contract to client
    (try! (as-contract (stx-transfer? amount tx-sender (get client gig))))
    
    ;; Update escrowed amount
    (map-set freelance-gigs
      { gig-id: gig-id }
      (merge gig { escrowed: (- (get escrowed gig) amount) })
    )
    
    (ok true)
  )
)

;; Register talent profile
(define-public (register-talent (username (string-ascii 100)))
  (begin
    (asserts! (not (var-get platform-paused)) err-platform-paused)
    (asserts! (is-none (map-get? talent-profiles { talent: tx-sender })) err-already-registered)
    
    (map-set talent-profiles
      { talent: tx-sender }
      {
        username: username,
        rating: u0,
        total-earned: u0,
        gigs-posted: u0,
        gigs-delivered: u0
      }
    )
    
    (ok true)
  )
)

;; Admin Functions

;; Authorize reviewer (platform owner only)
(define-public (authorize-reviewer (reviewer principal))
  (begin
    (asserts! (is-eq tx-sender platform-owner) err-owner-required)
    
    (map-set quality-reviewers
      { reviewer: reviewer }
      { authorized: true }
    )
    
    (ok true)
  )
)

;; Revoke reviewer (platform owner only)
(define-public (revoke-reviewer (reviewer principal))
  (begin
    (asserts! (is-eq tx-sender platform-owner) err-owner-required)
    
    (map-set quality-reviewers
      { reviewer: reviewer }
      { authorized: false }
    )
    
    (ok true)
  )
)

;; Set reviewer payment (platform owner only)
(define-public (set-reviewer-payment (payment uint))
  (begin
    (asserts! (is-eq tx-sender platform-owner) err-owner-required)
    (var-set reviewer-payment payment)
    (ok true)
  )
)

;; Pause/unpause platform (platform owner only)
(define-public (toggle-platform-pause (paused bool))
  (begin
    (asserts! (is-eq tx-sender platform-owner) err-owner-required)
    (var-set platform-paused paused)
    (ok true)
  )
)

;; Private Functions

;; Update talent profile for new gig
(define-private (update-talent-profile-gigs (talent principal))
  (let (
    (profile (default-to { username: "", rating: u0, total-earned: u0, gigs-posted: u0, gigs-delivered: u0 } 
                        (map-get? talent-profiles { talent: talent })))
  )
    (map-set talent-profiles
      { talent: talent }
      (merge profile { gigs-posted: (+ (get gigs-posted profile) u1) })
    )
  )
)

;; Update talent profile for earnings
(define-private (update-talent-profile-earnings (talent principal) (amount uint))
  (let (
    (profile (default-to { username: "", rating: u0, total-earned: u0, gigs-posted: u0, gigs-delivered: u0 } 
                        (map-get? talent-profiles { talent: talent })))
  )
    (map-set talent-profiles
      { talent: talent }
      (merge profile { 
        total-earned: (+ (get total-earned profile) amount),
        rating: (+ (get rating profile) u1)
      })
    )
  )
)

;; Update talent profile for delivery
(define-private (update-talent-profile-delivery (talent principal))
  (let (
    (profile (default-to { username: "", rating: u0, total-earned: u0, gigs-posted: u0, gigs-delivered: u0 } 
                        (map-get? talent-profiles { talent: talent })))
  )
    (map-set talent-profiles
      { talent: talent }
      (merge profile { 
        gigs-delivered: (+ (get gigs-delivered profile) u1),
        rating: (+ (get rating profile) u5)
      })
    )
  )
)

;; Boost talent rating
(define-private (boost-talent-rating (talent principal) (points uint))
  (let (
    (profile (default-to { username: "", rating: u0, total-earned: u0, gigs-posted: u0, gigs-delivered: u0 } 
                        (map-get? talent-profiles { talent: talent })))
  )
    (map-set talent-profiles
      { talent: talent }
      (merge profile { rating: (+ (get rating profile) points) })
    )
  )
)

;; Read-only Functions

;; Get gig details
(define-read-only (get-gig (gig-id uint))
  (map-get? freelance-gigs { gig-id: gig-id })
)

;; Get gig deliverable
(define-read-only (get-deliverable (gig-id uint) (deliverable-id uint))
  (map-get? gig-deliverables { gig-id: gig-id, deliverable-id: deliverable-id })
)

;; Get freelancer payment
(define-read-only (get-freelancer-payment (gig-id uint) (freelancer principal))
  (map-get? gig-freelancers { gig-id: gig-id, freelancer: freelancer })
)

;; Get talent profile
(define-read-only (get-talent-profile (talent principal))
  (map-get? talent-profiles { talent: talent })
)

;; Check if reviewer is authorized
(define-read-only (is-authorized-reviewer (reviewer principal))
  (default-to false (get authorized (map-get? quality-reviewers { reviewer: reviewer })))
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-gigs: (- (var-get next-gig-id) u1),
    total-deliverables: (- (var-get next-deliverable-id) u1),
    reviewer-payment: (var-get reviewer-payment),
    platform-paused: (var-get platform-paused)
  }
)

;; Get platform treasury
(define-read-only (get-platform-treasury)
  (stx-get-balance (as-contract tx-sender))
)