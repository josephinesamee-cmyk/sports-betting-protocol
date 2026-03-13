;; Sports Betting Protocol
;; Decentralized sports betting with proof-of-play rewards

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-betting-closed (err u104))
(define-constant err-betting-not-closed (err u105))
(define-constant err-unauthorized (err u106))
(define-constant err-already-settled (err u107))
(define-constant err-not-settled (err u108))
(define-constant err-no-winnings (err u109))
(define-constant err-already-claimed (err u110))
(define-constant err-invalid-outcome (err u111))
(define-constant err-match-started (err u112))
(define-constant err-paused (err u113))
(define-constant err-insufficient-balance (err u114))

;; Minimum bet amount (1 STX)
(define-constant min-bet-amount u1000000)

;; Platform fee (2%)
(define-constant platform-fee-percent u2)

;; Participation reward rate (0.5% of stake)
(define-constant participation-reward-rate u50)

;; Data Variables
(define-data-var match-counter uint u0)
(define-data-var contract-paused bool false)
(define-data-var oracle-address principal tx-sender)
(define-data-var total-fees-collected uint u0)

;; Data Maps
(define-map matches
  uint
  {
    match-id: uint,
    match-name: (string-ascii 100),
    start-time: uint,
    betting-close-time: uint,
    status: (string-ascii 20),
    winning-outcome: (optional uint),
    total-pool: uint,
    team-a-pool: uint,
    team-b-pool: uint,
    draw-pool: uint,
    creator: principal,
    settled: bool
  }
)

(define-map user-bets
  { match-id: uint, bettor: principal }
  {
    outcome: uint,
    amount: uint,
    claimed: bool,
    timestamp: uint
  }
)

(define-map user-statistics
  principal
  {
    total-bets: uint,
    total-wagered: uint,
    total-won: uint,
    total-lost: uint,
    participation-rewards: uint,
    win-streak: uint,
    last-bet-timestamp: uint
  }
)

(define-map outcome-bettors
  { match-id: uint, outcome: uint }
  { bettor-count: uint }
)

;; Private Functions

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount platform-fee-percent) u100)
)

(define-private (calculate-participation-reward (amount uint) (multiplier uint))
  (/ (* (* amount participation-reward-rate) multiplier) u10000)
)

(define-private (update-user-stats (user principal) (amount uint) (is-win bool))
  (let
    (
      (current-stats (default-to
        { 
          total-bets: u0, 
          total-wagered: u0, 
          total-won: u0, 
          total-lost: u0,
          participation-rewards: u0,
          win-streak: u0,
          last-bet-timestamp: u0
        }
        (map-get? user-statistics user)
      ))
    )
    (map-set user-statistics user
      (merge current-stats {
        total-bets: (+ (get total-bets current-stats) u1),
        total-wagered: (+ (get total-wagered current-stats) amount),
        total-won: (if is-win (+ (get total-won current-stats) amount) (get total-won current-stats)),
        total-lost: (if is-win (get total-lost current-stats) (+ (get total-lost current-stats) amount)),
        win-streak: (if is-win (+ (get win-streak current-stats) u1) u0),
        last-bet-timestamp: stacks-block-height
      })
    )
  )
)

(define-private (calculate-payout-for-bet (match-id uint) (bettor principal))
  (let
    (
      (match (unwrap! (map-get? matches match-id) u0))
      (bet (unwrap! (map-get? user-bets { match-id: match-id, bettor: bettor }) u0))
      (winning-outcome (unwrap! (get winning-outcome match) u0))
      (bet-outcome (get outcome bet))
      (bet-amount (get amount bet))
      (total-pool (get total-pool match))
      (winning-pool (if (is-eq winning-outcome u0)
        (get team-a-pool match)
        (if (is-eq winning-outcome u1)
          (get team-b-pool match)
          (get draw-pool match)
        )
      ))
    )
    (if (is-eq bet-outcome winning-outcome)
      (if (> winning-pool u0)
        (let
          (
            (fee (calculate-platform-fee total-pool))
            (net-pool (- total-pool fee))
            (bettor-share (/ (* net-pool bet-amount) winning-pool))
          )
          bettor-share
        )
        u0
      )
      u0
    )
  )
)

;; Read-Only Functions

(define-read-only (get-match-info (match-id uint))
  (map-get? matches match-id)
)

(define-read-only (get-bet-info (match-id uint) (bettor principal))
  (map-get? user-bets { match-id: match-id, bettor: bettor })
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-statistics user)
)

(define-read-only (calculate-potential-payout (match-id uint) (bettor principal))
  (ok (calculate-payout-for-bet match-id bettor))
)

(define-read-only (get-contract-paused)
  (var-get contract-paused)
)

(define-read-only (get-oracle-address)
  (var-get oracle-address)
)

(define-read-only (get-total-fees-collected)
  (var-get total-fees-collected)
)

(define-read-only (get-match-counter)
  (var-get match-counter)
)

(define-read-only (is-betting-open (match-id uint))
  (match (map-get? matches match-id)
    match-data (ok (and 
      (< stacks-block-height (get betting-close-time match-data))
      (is-eq (get status match-data) "open")
    ))
    (err err-not-found)
  )
)

;; Public Functions

(define-public (create-match (name (string-ascii 100)) (start-time uint) (betting-close-time uint))
  (let
    (
      (new-match-id (+ (var-get match-counter) u1))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (> betting-close-time stacks-block-height) err-invalid-amount)
    (asserts! (> start-time betting-close-time) err-invalid-amount)
    
    (map-set matches new-match-id
      {
        match-id: new-match-id,
        match-name: name,
        start-time: start-time,
        betting-close-time: betting-close-time,
        status: "open",
        winning-outcome: none,
        total-pool: u0,
        team-a-pool: u0,
        team-b-pool: u0,
        draw-pool: u0,
        creator: tx-sender,
        settled: false
      }
    )
    
    (var-set match-counter new-match-id)
    (ok new-match-id)
  )
)

(define-public (place-bet (match-id uint) (outcome uint) (amount uint))
  (let
    (
      (match (unwrap! (map-get? matches match-id) err-not-found))
      (bettor tx-sender)
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (>= amount min-bet-amount) err-invalid-amount)
    (asserts! (< stacks-block-height (get betting-close-time match)) err-betting-closed)
    (asserts! (is-eq (get status match) "open") err-betting-closed)
    (asserts! (<= outcome u2) err-invalid-outcome)
    (asserts! (is-none (map-get? user-bets { match-id: match-id, bettor: bettor })) err-already-exists)
    
    ;; Transfer STX from bettor to contract
    (try! (stx-transfer? amount bettor (as-contract tx-sender)))
    
    ;; Record the bet
    (map-set user-bets
      { match-id: match-id, bettor: bettor }
      {
        outcome: outcome,
        amount: amount,
        claimed: false,
        timestamp: stacks-block-height
      }
    )
    
    ;; Update match pools
    (map-set matches match-id
      (merge match {
        total-pool: (+ (get total-pool match) amount),
        team-a-pool: (if (is-eq outcome u0) (+ (get team-a-pool match) amount) (get team-a-pool match)),
        team-b-pool: (if (is-eq outcome u1) (+ (get team-b-pool match) amount) (get team-b-pool match)),
        draw-pool: (if (is-eq outcome u2) (+ (get draw-pool match) amount) (get draw-pool match))
      })
    )
    
    ;; Update user statistics
    (update-user-stats bettor amount false)
    
    (ok true)
  )
)

(define-public (submit-result (match-id uint) (winning-outcome uint))
  (let
    (
      (match (unwrap! (map-get? matches match-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (var-get oracle-address)) err-unauthorized)
    (asserts! (>= stacks-block-height (get betting-close-time match)) err-betting-not-closed)
    (asserts! (not (get settled match)) err-already-settled)
    (asserts! (<= winning-outcome u2) err-invalid-outcome)
    
    ;; Update match with result
    (map-set matches match-id
      (merge match {
        winning-outcome: (some winning-outcome),
        settled: true,
        status: "settled"
      })
    )
    
    (ok true)
  )
)

(define-public (claim-winnings (match-id uint))
  (let
    (
      (match (unwrap! (map-get? matches match-id) err-not-found))
      (bet (unwrap! (map-get? user-bets { match-id: match-id, bettor: tx-sender }) err-not-found))
      (payout (calculate-payout-for-bet match-id tx-sender))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (get settled match) err-not-settled)
    (asserts! (not (get claimed bet)) err-already-claimed)
    (asserts! (> payout u0) err-no-winnings)
    
    ;; Mark bet as claimed
    (map-set user-bets
      { match-id: match-id, bettor: tx-sender }
      (merge bet { claimed: true })
    )
    
    ;; Calculate and add participation reward
    (let
      (
        (user-stats (unwrap! (map-get? user-statistics tx-sender) err-not-found))
        (streak-multiplier (if (> (get win-streak user-stats) u5) u2 u1))
        (participation-reward (calculate-participation-reward (get amount bet) streak-multiplier))
        (total-payout (+ payout participation-reward))
      )
      
      ;; Update user stats for win
      (update-user-stats tx-sender payout true)
      
      ;; Update participation rewards
      (map-set user-statistics tx-sender
        (merge user-stats {
          participation-rewards: (+ (get participation-rewards user-stats) participation-reward)
        })
      )
      
      ;; Transfer winnings to bettor
      (try! (as-contract (stx-transfer? total-payout tx-sender tx-sender)))
      
      (ok total-payout)
    )
  )
)

(define-public (claim-participation-reward)
  (let
    (
      (user-stats (unwrap! (map-get? user-statistics tx-sender) err-not-found))
      (reward-amount (get participation-rewards user-stats))
    )
    (asserts! (not (var-get contract-paused)) err-paused)
    (asserts! (> reward-amount u0) err-no-winnings)
    
    ;; Reset participation rewards
    (map-set user-statistics tx-sender
      (merge user-stats { participation-rewards: u0 })
    )
    
    ;; Transfer rewards
    (try! (as-contract (stx-transfer? reward-amount tx-sender tx-sender)))
    
    (ok reward-amount)
  )
)

(define-public (set-oracle (new-oracle principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set oracle-address new-oracle)
    (ok true)
  )
)

(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

(define-public (withdraw-fees)
  (let
    (
      (fees (var-get total-fees-collected))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> fees u0) err-invalid-amount)
    
    (var-set total-fees-collected u0)
    (try! (as-contract (stx-transfer? fees tx-sender contract-owner)))
    
    (ok fees)
  )
)

(define-public (close-betting (match-id uint))
  (let
    (
      (match (unwrap! (map-get? matches match-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator match)) err-unauthorized)
    (asserts! (is-eq (get status match) "open") err-already-settled)
    (asserts! (< stacks-block-height (get start-time match)) err-match-started)
    
    (map-set matches match-id
      (merge match { status: "closed" })
    )
    
    (ok true)
  )
)

;; title: sports-betting-protocol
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

