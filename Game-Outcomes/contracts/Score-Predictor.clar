;; Multi-Sport Prediction Market: Advanced Decentralized Betting Protocol Smart Contract
;; A sophisticated smart contract platform enabling multi-outcome sports betting
;; with flexible payout mechanisms including winner-take-all pools, proportional
;; distributions, and fixed-odds wagering systems

;; CORE SYSTEM CONSTANTS

(define-constant contract-owner tx-sender)
(define-constant minimum-bet-threshold u1)
(define-constant maximum-outcomes-per-market u10)
(define-constant maximum-winning-selections u5)

;; ERROR CODE DEFINITIONS

;; Access Control Errors
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-PAYOUT-FAILED (err u118))

;; Market Lifecycle Errors
(define-constant ERR-MARKET-ALREADY-EXISTS (err u101))
(define-constant ERR-MARKET-NOT-FOUND (err u102))
(define-constant ERR-MARKET-CLOSED (err u103))
(define-constant ERR-MARKET-ALREADY-RESOLVED (err u105))
(define-constant ERR-CANNOT-CLOSE-ACTIVE-MARKET (err u106))
(define-constant ERR-CANNOT-CANCEL-EXPIRED-MARKET (err u107))
(define-constant ERR-MARKET-PAST-DEADLINE (err u113))
(define-constant ERR-REFUND-ALREADY-PROCESSED (err u119))

;; Input Validation Errors
(define-constant ERR-INVALID-OUTCOME-COUNT (err u108))
(define-constant ERR-INVALID-DEADLINE (err u109))
(define-constant ERR-INVALID-PAYOUT-TYPE (err u110))
(define-constant ERR-MISSING-ODDS-DATA (err u111))
(define-constant ERR-INVALID-OUTCOME-SELECTION (err u112))
(define-constant ERR-NO-WINNERS-DECLARED (err u114))
(define-constant ERR-TOO-MANY-WINNERS (err u115))
(define-constant ERR-INVALID-WINNER-DECLARATION (err u116))
(define-constant ERR-NOT-A-WINNING-OUTCOME (err u117))
(define-constant ERR-EMPTY-DESCRIPTION (err u120))
(define-constant ERR-INVALID-WAGER-AMOUNT (err u121))

;; SYSTEM STATE VARIABLES

(define-data-var next-market-id uint u1)
(define-data-var supported-payout-types (list 10 (string-ascii 20)) 
  (list "winner-take-all" "proportional-share" "fixed-odds"))

;; CORE DATA STRUCTURES

;; Primary market registry storing all betting market information
(define-map prediction-markets
  { market-id: uint }
  {
    creator-address: principal,
    event-title: (string-ascii 256),
    possible-outcomes: (list 10 (string-ascii 64)),
    total-prize-pool: uint,
    is-active: bool,
    winning-outcome-indices: (list 5 uint),
    betting-deadline: uint,
    payout-distribution-type: (string-ascii 20),
    outcome-odds-multipliers: (optional (list 10 uint))
  }
)

;; Individual participant betting positions and stake amounts
(define-map bettor-positions
  { market-id: uint, bettor-address: principal }
  { chosen-outcome-index: uint, total-stake: uint }
)

;; READ-ONLY ACCESSOR FUNCTIONS

(define-read-only (fetch-market-details (market-id uint))
  (map-get? prediction-markets { market-id: market-id })
)

(define-read-only (fetch-bettor-position (market-id uint) (bettor-address principal))
  (map-get? bettor-positions { market-id: market-id, bettor-address: bettor-address })
)

(define-read-only (get-current-block-height)
  block-height
)

(define-read-only (get-upcoming-market-id)
  (var-get next-market-id)
)

(define-read-only (list-supported-payout-mechanisms)
  (var-get supported-payout-types)
)

(define-read-only (calculate-potential-winnings 
  (market-id uint) 
  (bettor-address principal))
  (let
    (
      (market-info (unwrap! (fetch-market-details market-id) (err "Market not found")))
      (bettor-info (unwrap! (fetch-bettor-position market-id bettor-address) (err "No position found")))
      (winning-indices (get winning-outcome-indices market-info))
    )
    (if (> (len winning-indices) u0)
      (ok (determine-payout-amount market-info bettor-info winning-indices))
      (err "Market not yet resolved")
    )
  )
)

;; PRIVATE HELPER FUNCTIONS

(define-private (determine-payout-amount 
  (market-info { creator-address: principal, event-title: (string-ascii 256), possible-outcomes: (list 10 (string-ascii 64)), total-prize-pool: uint, is-active: bool, winning-outcome-indices: (list 5 uint), betting-deadline: uint, payout-distribution-type: (string-ascii 20), outcome-odds-multipliers: (optional (list 10 uint)) }) 
  (bettor-info { chosen-outcome-index: uint, total-stake: uint }) 
  (winner-list (list 5 uint)))
  (let
    (
      (distribution-method (get payout-distribution-type market-info))
      (total-pool (get total-prize-pool market-info))
      (bettor-stake (get total-stake bettor-info))
      (number-of-winners (len winner-list))
    )
    (if (is-eq distribution-method "winner-take-all")
      ;; Equal distribution of total pool among all winners
      (/ total-pool number-of-winners)
      (if (is-eq distribution-method "proportional-share")
        ;; Return original stake plus proportional bonus
        bettor-stake
        ;; Fixed odds calculation using predetermined multipliers
        (let
          (
            (odds-list (unwrap! (get outcome-odds-multipliers market-info) u0))
            (selected-outcome-odds (unwrap! (element-at odds-list (- (get chosen-outcome-index bettor-info) u1)) u0))
          )
          (+ bettor-stake (* bettor-stake (/ selected-outcome-odds u100)))
        )
      )
    )
  )
)

(define-private (calculate-bettor-stake-for-outcome (outcome-index uint) (market-id uint))
  (let
    (
      (bettor-info (fetch-bettor-position market-id tx-sender))
    )
    (match bettor-info
      position-data
        (if (is-eq (get chosen-outcome-index position-data) outcome-index)
          (get total-stake position-data)
          u0
        )
      u0
    )
  )
)

(define-private (process-bettor-refund (market-id uint))
  (let
    ((bettor-info (fetch-bettor-position market-id tx-sender)))
    (match bettor-info
      position-data 
        (match (as-contract (stx-transfer? (get total-stake position-data) tx-sender tx-sender))
          transfer-success (begin
            (map-delete bettor-positions { market-id: market-id, bettor-address: tx-sender })
            (ok true)
          )
          transfer-error ERR-PAYOUT-FAILED
        )
      ERR-REFUND-ALREADY-PROCESSED
    )
  )
)

(define-private (validate-winner-indices (winner-indices (list 5 uint)) (max-valid-index uint))
  (let
    (
      (first-winner (element-at winner-indices u0))
      (second-winner (element-at winner-indices u1))
      (third-winner (element-at winner-indices u2))
      (fourth-winner (element-at winner-indices u3))
      (fifth-winner (element-at winner-indices u4))
    )
    (and
      ;; Validate first winner (required)
      (match first-winner
        index-value (and (> index-value u0) (<= index-value max-valid-index))
        true)
      ;; Validate additional winners (optional)
      (match second-winner
        index-value (and (> index-value u0) (<= index-value max-valid-index))
        true)
      (match third-winner
        index-value (and (> index-value u0) (<= index-value max-valid-index))
        true)
      (match fourth-winner
        index-value (and (> index-value u0) (<= index-value max-valid-index))
        true)
      (match fifth-winner
        index-value (and (> index-value u0) (<= index-value max-valid-index))
        true)
    )
  )
)

(define-private (is-supported-payout-type (payout-type (string-ascii 20)))
  (is-some (index-of (var-get supported-payout-types) payout-type))
)

(define-private (payout-type-requires-odds (payout-type (string-ascii 20)))
  (and 
    (not (is-eq payout-type "winner-take-all")) 
    (not (is-eq payout-type "proportional-share"))
  )
)

(define-private (is-market-creator-or-owner (market-creator principal))
  (or (is-eq market-creator tx-sender) (is-eq contract-owner tx-sender))
)

(define-private (is-bettor-winner (bettor-outcome uint) (winning-outcomes (list 5 uint)))
  (is-some (index-of winning-outcomes bettor-outcome))
)

;; PUBLIC MARKET CREATION AND MANAGEMENT

(define-public (create-prediction-market 
  (event-title (string-ascii 256)) 
  (possible-outcomes (list 10 (string-ascii 64))) 
  (betting-deadline uint) 
  (payout-type (string-ascii 20)) 
  (odds-multipliers (optional (list 10 uint))))
  (let
    (
      (new-market-id (var-get next-market-id))
    )
    ;; Comprehensive input validation
    (asserts! (> (len event-title) u0) ERR-EMPTY-DESCRIPTION)
    (asserts! (> (len possible-outcomes) u1) ERR-INVALID-OUTCOME-COUNT)
    (asserts! (<= (len possible-outcomes) maximum-outcomes-per-market) ERR-INVALID-OUTCOME-COUNT)
    (asserts! (> betting-deadline block-height) ERR-INVALID-DEADLINE)
    (asserts! (is-supported-payout-type payout-type) ERR-INVALID-PAYOUT-TYPE)
    (asserts! (or (not (payout-type-requires-odds payout-type)) (is-some odds-multipliers)) ERR-MISSING-ODDS-DATA)
    
    ;; Initialize new prediction market
    (map-set prediction-markets
      { market-id: new-market-id }
      {
        creator-address: tx-sender,
        event-title: event-title,
        possible-outcomes: possible-outcomes,
        total-prize-pool: u0,
        is-active: true,
        winning-outcome-indices: (list),
        betting-deadline: betting-deadline,
        payout-distribution-type: payout-type,
        outcome-odds-multipliers: odds-multipliers
      }
    )
    
    ;; Update market counter
    (var-set next-market-id (+ new-market-id u1))
    (ok new-market-id)
  )
)

(define-public (place-wager (market-id uint) (selected-outcome uint) (stake-amount uint))
  (let
    (
      (market-info (unwrap! (fetch-market-details market-id) ERR-MARKET-NOT-FOUND))
      (existing-position (default-to { chosen-outcome-index: u0, total-stake: u0 } 
                                   (fetch-bettor-position market-id tx-sender)))
    )
    ;; Validation checks
    (asserts! (>= stake-amount minimum-bet-threshold) ERR-INVALID-WAGER-AMOUNT)
    (asserts! (get is-active market-info) ERR-MARKET-CLOSED)
    (asserts! (and (> selected-outcome u0) (<= selected-outcome (len (get possible-outcomes market-info)))) ERR-INVALID-OUTCOME-SELECTION)
    (asserts! (< block-height (get betting-deadline market-info)) ERR-MARKET-PAST-DEADLINE)
    
    ;; Transfer stake to contract custody
    (try! (stx-transfer? stake-amount tx-sender (as-contract tx-sender)))
    
    ;; Update or create bettor position
    (map-set bettor-positions
      { market-id: market-id, bettor-address: tx-sender }
      {
        chosen-outcome-index: selected-outcome,
        total-stake: (+ stake-amount (get total-stake existing-position))
      }
    )
    
    ;; Update market prize pool
    (map-set prediction-markets
      { market-id: market-id }
      (merge market-info { total-prize-pool: (+ (get total-prize-pool market-info) stake-amount) })
    )
    
    (ok true)
  )
)

(define-public (close-prediction-market (market-id uint))
  (let
    (
      (market-info (unwrap! (fetch-market-details market-id) ERR-MARKET-NOT-FOUND))
    )
    ;; Authorization and state validation
    (asserts! (is-market-creator-or-owner (get creator-address market-info)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get is-active market-info) ERR-MARKET-CLOSED)
    (asserts! (>= block-height (get betting-deadline market-info)) ERR-CANNOT-CLOSE-ACTIVE-MARKET)
    
    ;; Close market for new bets
    (map-set prediction-markets
      { market-id: market-id }
      (merge market-info { is-active: false })
    )
    (ok true)
  )
)

(define-public (cancel-prediction-market (market-id uint))
  (let
    (
      (market-info (unwrap! (fetch-market-details market-id) ERR-MARKET-NOT-FOUND))
    )
    ;; Only market creator can cancel before deadline
    (asserts! (is-eq (get creator-address market-info) tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (get is-active market-info) ERR-MARKET-CLOSED)
    (asserts! (< block-height (get betting-deadline market-info)) ERR-CANNOT-CANCEL-EXPIRED-MARKET)
    
    ;; Deactivate market
    (map-set prediction-markets
      { market-id: market-id }
      (merge market-info { is-active: false })
    )
    
    ;; Process refund for calling bettor
    (process-bettor-refund market-id)
  )
)

(define-public (claim-winnings (market-id uint))
  (let
    (
      (market-info (unwrap! (fetch-market-details market-id) ERR-MARKET-NOT-FOUND))
      (bettor-info (unwrap! (fetch-bettor-position market-id tx-sender) ERR-MARKET-NOT-FOUND))
      (winning-indices (get winning-outcome-indices market-info))
    )
    ;; Verify bettor selected a winning outcome
    (asserts! (is-bettor-winner (get chosen-outcome-index bettor-info) winning-indices) ERR-NOT-A-WINNING-OUTCOME)
    
    ;; Calculate and transfer winnings
    (let
      (
        (payout-amount (determine-payout-amount market-info bettor-info winning-indices))
      )
      (try! (as-contract (stx-transfer? payout-amount tx-sender tx-sender)))
      (map-delete bettor-positions { market-id: market-id, bettor-address: tx-sender })
      (ok payout-amount)
    )
  )
)

(define-public (declare-market-winners (market-id uint) (winning-outcome-indices (list 5 uint)))
  (let
    (
      (market-info (unwrap! (fetch-market-details market-id) ERR-MARKET-NOT-FOUND))
    )
    ;; Only contract owner can declare winners
    (asserts! (is-eq contract-owner tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (get is-active market-info)) ERR-MARKET-CLOSED)
    (asserts! (is-eq (len (get winning-outcome-indices market-info)) u0) ERR-MARKET-ALREADY-RESOLVED)
    (asserts! (> (len winning-outcome-indices) u0) ERR-NO-WINNERS-DECLARED)
    (asserts! (<= (len winning-outcome-indices) maximum-winning-selections) ERR-TOO-MANY-WINNERS)
    
    ;; Validate winner selections against available outcomes
    (asserts! (validate-winner-indices winning-outcome-indices (len (get possible-outcomes market-info))) ERR-INVALID-WINNER-DECLARATION)
    
    ;; Record winning outcomes
    (map-set prediction-markets
      { market-id: market-id }
      (merge market-info { winning-outcome-indices: winning-outcome-indices })
    )
    (ok true)
  )
)

;; UTILITY AND INFORMATION FUNCTIONS

(define-public (get-contract-metadata)
  (ok {
    contract-name: "Multi-Sport Prediction Market",
    contract-owner: contract-owner,
    total-markets-created: (- (var-get next-market-id) u1),
    supported-payout-mechanisms: (var-get supported-payout-types)
  })
)

(define-public (get-market-statistics (market-id uint))
  (let
    (
      (market-info (unwrap! (fetch-market-details market-id) ERR-MARKET-NOT-FOUND))
    )
    (ok {
      total-prize-pool: (get total-prize-pool market-info),
      number-of-outcomes: (len (get possible-outcomes market-info)),
      is-resolved: (> (len (get winning-outcome-indices market-info)) u0),
      blocks-until-deadline: (- (get betting-deadline market-info) block-height)
    })
  )
)

;; CONTRACT INITIALIZATION
(begin
  (var-set next-market-id u1)
)