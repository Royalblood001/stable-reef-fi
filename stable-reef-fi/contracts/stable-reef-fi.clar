;; StableReef Protocol - Comprehensive Multi-Chain Liquid Staking Ecosystem

;; Error Constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-REEF (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-REEF-NOT-FOUND (err u103))
(define-constant ERR-INVALID-VALIDATOR-POOL (err u104))
(define-constant ERR-GOVERNANCE-EXPIRED (err u105))
(define-constant ERR-ALREADY-VOTED (err u106))
(define-constant ERR-INSUFFICIENT-GOVERNANCE-TOKENS (err u107))
(define-constant ERR-YIELD-MANIPULATION (err u108))
(define-constant ERR-REEF-LOCKED (err u109))
(define-constant ERR-INVALID-YIELD-LEVEL (err u110))
(define-constant ERR-STAKING-ACTIVE (err u111))
(define-constant ERR-REBALANCE-COOLDOWN (err u112))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u113))

;; Contract Owner
(define-constant CONTRACT-OWNER tx-sender)

;; Data Variables
(define-data-var next-reef-id uint u1)
(define-data-var next-pool-id uint u1)
(define-data-var next-proposal-id uint u1)
(define-data-var governance-quorum uint u1000)
(define-data-var rebalance-cooldown uint u144) ;; blocks
(define-data-var protocol-fee-rate uint u250) ;; 2.5%
(define-data-var yield-multiplier uint u150) ;; 1.5x base rate
(define-data-var anti-whale-threshold uint u10000)

;; Dynamic Reef Structure
(define-map coral-reefs
  { reef-id: uint }
  {
    owner: principal,
    reef-type: (string-ascii 32),
    yield-points: uint,
    staking-level: uint,
    optimization-tier: uint,
    last-used: uint,
    cross-chain-benefits: (list 10 uint),
    is-stakable: bool,
    staking-price: uint,
    is-locked: bool,
    creation-block: uint
  }
)

;; Reef Evolution Pathways
(define-map optimization-paths
  { reef-type: (string-ascii 32), tier: uint }
  {
    required-yield: uint,
    new-abilities: (list 5 (string-ascii 32)),
    stat-bonuses: (list 5 uint),
    unlock-requirements: (list 3 uint)
  }
)

;; Validator Pool Registry
(define-map validator-pools
  { pool-id: uint }
  {
    name: (string-ascii 64),
    chain: (string-ascii 32),
    creator: principal,
    active-stakers: uint,
    total-reefs: uint,
    reward-multiplier: uint,
    is-active: bool,
    creation-block: uint
  }
)

;; Cross-Chain Bridge Mappings
(define-map cross-chain-benefits
  { from-pool: uint, to-pool: uint, reef-type: (string-ascii 32) }
  {
    benefit-type: (string-ascii 32),
    benefit-value: uint,
    requirements: (list 3 uint),
    is-active: bool
  }
)

;; Governance Proposals
(define-map governance-proposals
  { proposal-id: uint }
  {
    proposer: principal,
    proposal-type: (string-ascii 32),
    description: (string-ascii 256),
    voting-power-required: uint,
    votes-for: uint,
    votes-against: uint,
    expiry-block: uint,
    is-executed: bool,
    parameters: (list 5 uint)
  }
)

;; Staker Governance Tokens
(define-map governance-tokens
  { staker: principal }
  {
    balance: uint,
    earned-through-staking: uint,
    voting-power: uint,
    last-earned: uint,
    total-votes-cast: uint
  }
)

;; Staker Yield Levels
(define-map staker-yields
  { staker: principal, yield-type: (string-ascii 32) }
  {
    level: uint,
    experience: uint,
    achievements: (list 10 uint),
    competency-rating: uint,
    last-updated: uint
  }
)

;; Reef Staking
(define-map reef-staking
  { reef-id: uint }
  {
    staker: principal,
    staking-start: uint,
    staking-duration: uint,
    staking-fee: uint,
    auto-renew: bool
  }
)

;; Yield Liquidity Pools
(define-map liquidity-pools
  { reef-type: (string-ascii 32) }
  {
    total-liquidity: uint,
    price: uint,
    volume-24h: uint,
    last-trade: uint,
    whale-protection-active: bool
  }
)

;; Staker Voting Records
(define-map staker-votes
  { staker: principal, proposal-id: uint }
  {
    vote: bool,
    voting-power-used: uint,
    timestamp: uint
  }
)

;; Helper function to calculate yield level based on YP
(define-private (calculate-yield-level (yp uint))
  (if (<= yp u100) u1
    (if (<= yp u500) u2
      (if (<= yp u1500) u3
        (if (<= yp u3500) u4
          (if (<= yp u7500) u5
            u6))))))

;; Helper function to get yield bonus
(define-private (get-yield-bonus (staker principal) (yield-type (string-ascii 32)))
  (let ((yield-data (map-get? staker-yields { staker: staker, yield-type: yield-type })))
    (match yield-data
      yield (get level yield)
      u0)))

;; Helper function to award governance tokens
(define-private (award-governance-tokens (staker principal) (amount uint))
  (let ((current-tokens (default-to 
    { balance: u0, earned-through-staking: u0, voting-power: u0, last-earned: u0, total-votes-cast: u0 }
    (map-get? governance-tokens { staker: staker }))))
    (map-set governance-tokens 
      { staker: staker }
      (merge current-tokens {
        balance: (+ (get balance current-tokens) amount),
        earned-through-staking: (+ (get earned-through-staking current-tokens) amount),
        voting-power: (+ (get voting-power current-tokens) amount),
        last-earned: block-height
      }))
    (ok true)))

;; Create Dynamic Reef Asset
(define-public (create-coral-reef (reef-type (string-ascii 32)) (recipient principal))
  (let ((reef-id (var-get next-reef-id)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> (len reef-type) u0) ERR-INVALID-REEF)
    
    (map-set coral-reefs 
      { reef-id: reef-id }
      {
        owner: recipient,
        reef-type: reef-type,
        yield-points: u0,
        staking-level: u1,
        optimization-tier: u1,
        last-used: block-height,
        cross-chain-benefits: (list),
        is-stakable: false,
        staking-price: u0,
        is-locked: false,
        creation-block: block-height
      }
    )
    
    (var-set next-reef-id (+ reef-id u1))
    (ok reef-id)
  )
)

;; Optimize Reef Through Staking
(define-public (optimize-reef (reef-id uint) (pool-id uint) (yield-gained uint))
  (let (
    (reef (unwrap! (map-get? coral-reefs { reef-id: reef-id }) ERR-REEF-NOT-FOUND))
    (pool (unwrap! (map-get? validator-pools { pool-id: pool-id }) ERR-INVALID-VALIDATOR-POOL))
    (current-yield (get yield-points reef))
    (new-yield (+ current-yield yield-gained))
    (yield-bonus (get-yield-bonus tx-sender (get reef-type reef)))
  )
    (asserts! (is-eq (get owner reef) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-locked reef)) ERR-REEF-LOCKED)
    (asserts! (get is-active pool) ERR-INVALID-VALIDATOR-POOL)
    (asserts! (> (- block-height (get last-used reef)) (var-get rebalance-cooldown)) ERR-REBALANCE-COOLDOWN)
    
    (map-set coral-reefs 
      { reef-id: reef-id }
      (merge reef {
        yield-points: (+ new-yield yield-bonus),
        last-used: block-height,
        staking-level: (calculate-yield-level (+ new-yield yield-bonus))
      })
    )
    
    ;; Award governance tokens based on yield
    (unwrap-panic (award-governance-tokens tx-sender (* yield-gained (/ (var-get yield-multiplier) u100))))
    (ok true)
  )
)

;; Register New Validator Pool
(define-public (register-validator-pool (name (string-ascii 64)) (chain (string-ascii 32)) (reward-multiplier uint))
  (let ((pool-id (var-get next-pool-id)))
    (asserts! (> (len name) u0) ERR-INVALID-VALIDATOR-POOL)
    (asserts! (> reward-multiplier u0) ERR-INVALID-VALIDATOR-POOL)
    
    (map-set validator-pools 
      { pool-id: pool-id }
      {
        name: name,
        chain: chain,
        creator: tx-sender,
        active-stakers: u0,
        total-reefs: u0,
        reward-multiplier: reward-multiplier,
        is-active: true,
        creation-block: block-height
      }
    )
    
    (var-set next-pool-id (+ pool-id u1))
    (ok pool-id)
  )
)

;; Create Governance Proposal
(define-public (create-proposal (proposal-type (string-ascii 32)) (description (string-ascii 256)) (parameters (list 5 uint)))
  (let (
    (proposal-id (var-get next-proposal-id))
    (staker-tokens (default-to { balance: u0, earned-through-staking: u0, voting-power: u0, last-earned: u0, total-votes-cast: u0 } 
                                (map-get? governance-tokens { staker: tx-sender })))
  )
    (asserts! (>= (get voting-power staker-tokens) u100) ERR-INSUFFICIENT-GOVERNANCE-TOKENS)
    (asserts! (> (len description) u10) ERR-NOT-AUTHORIZED)
    
    (map-set governance-proposals 
      { proposal-id: proposal-id }
      {
        proposer: tx-sender,
        proposal-type: proposal-type,
        description: description,
        voting-power-required: (var-get governance-quorum),
        votes-for: u0,
        votes-against: u0,
        expiry-block: (+ block-height u1008), ;; ~1 week
        is-executed: false,
        parameters: parameters
      }
    )
    
    (var-set next-proposal-id (+ proposal-id u1))
    (ok proposal-id)
  )
)

;; Vote on Governance Proposal
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
  (let (
    (proposal (unwrap! (map-get? governance-proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
    (staker-tokens (unwrap! (map-get? governance-tokens { staker: tx-sender }) ERR-INSUFFICIENT-GOVERNANCE-TOKENS))
    (existing-vote (map-get? staker-votes { staker: tx-sender, proposal-id: proposal-id }))
    (voting-power (get voting-power staker-tokens))
  )
    (asserts! (is-none existing-vote) ERR-ALREADY-VOTED)
    (asserts! (< block-height (get expiry-block proposal)) ERR-GOVERNANCE-EXPIRED)
    (asserts! (> voting-power u0) ERR-INSUFFICIENT-GOVERNANCE-TOKENS)
    
    (map-set staker-votes 
      { staker: tx-sender, proposal-id: proposal-id }
      {
        vote: vote-for,
        voting-power-used: voting-power,
        timestamp: block-height
      }
    )
    
    (if vote-for
      (map-set governance-proposals 
        { proposal-id: proposal-id }
        (merge proposal { votes-for: (+ (get votes-for proposal) voting-power) }))
      (map-set governance-proposals 
        { proposal-id: proposal-id }
        (merge proposal { votes-against: (+ (get votes-against proposal) voting-power) })))
    
    ;; Update staker's total votes cast
    (map-set governance-tokens 
      { staker: tx-sender }
      (merge staker-tokens { total-votes-cast: (+ (get total-votes-cast staker-tokens) u1) }))
    
    (ok true)
  )
)

;; Get reef information
(define-read-only (get-coral-reef (reef-id uint))
  (map-get? coral-reefs { reef-id: reef-id })
)

;; Get validator pool information
(define-read-only (get-validator-pool (pool-id uint))
  (map-get? validator-pools { pool-id: pool-id })
)

;; Get governance proposal information
(define-read-only (get-proposal (proposal-id uint))
  (map-get? governance-proposals { proposal-id: proposal-id })
)

;; Get staker governance tokens
(define-read-only (get-governance-tokens (staker principal))
  (map-get? governance-tokens { staker: staker })
)

;; Get staker yields
(define-read-only (get-staker-yield (staker principal) (yield-type (string-ascii 32)))
  (map-get? staker-yields { staker: staker, yield-type: yield-type })
)