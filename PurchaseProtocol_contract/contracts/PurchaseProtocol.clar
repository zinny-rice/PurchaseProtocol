;; title: PurchaseProtocol
;; version: 1.0.0
;; summary: Decentralized purchasing power preservation protocol
;; description: Protocol for minting synthetic basket instruments that hedge against
;;              monetary debasement and maintain real value across economic cycles.

;; ==========================================
;; TRAITS
;; ==========================================

;; ==========================================
;; TOKEN DEFINITIONS
;; ==========================================

;; PPP Token - Purchasing Power Preservation Token
(define-fungible-token ppp-token)

;; ==========================================
;; CONSTANTS
;; ==========================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-BASKET-NOT-FOUND (err u103))
(define-constant ERR-BASKET-ALREADY-EXISTS (err u104))
(define-constant ERR-INVALID-WEIGHT (err u105))
(define-constant ERR-BASKET-INACTIVE (err u106))
(define-constant ERR-INSUFFICIENT-COLLATERAL (err u107))
(define-constant ERR-POSITION-NOT-FOUND (err u108))
(define-constant ERR-COOLDOWN-NOT-MET (err u109))
(define-constant ERR-INVALID-PRICE (err u110))

;; Protocol constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-COLLATERAL-RATIO u150) ;; 150% minimum collateralization
(define-constant LIQUIDATION-THRESHOLD u120) ;; 120% liquidation threshold
(define-constant PROTOCOL-FEE u25) ;; 0.25% fee (basis points / 100)
(define-constant BASIS-POINTS u10000)
(define-constant COOLDOWN-BLOCKS u144) ;; ~24 hours on Stacks
(define-constant MAX-BASKET-ASSETS u10)
(define-constant PRICE-PRECISION u1000000) ;; 6 decimal places for prices

;; ==========================================
;; DATA VARIABLES
;; ==========================================

;; Protocol state
(define-data-var protocol-paused bool false)
(define-data-var total-baskets uint u0)
(define-data-var total-positions uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var next-basket-id uint u1)
(define-data-var next-position-id uint u1)

;; ==========================================
;; DATA MAPS
;; ==========================================

;; Basket definition - synthetic asset basket for hedging
(define-map baskets
  { basket-id: uint }
  {
    name: (string-ascii 32),
    creator: principal,
    total-weight: uint,
    total-minted: uint,
    total-collateral: uint,
    is-active: bool,
    created-at: uint
  }
)

;; Basket asset composition
(define-map basket-assets
  { basket-id: uint, asset-index: uint }
  {
    asset-name: (string-ascii 16),
    weight: uint,
    price-feed-id: uint
  }
)

;; Track number of assets per basket
(define-map basket-asset-count
  { basket-id: uint }
  { count: uint }
)

;; User positions - collateralized minting positions
(define-map positions
  { position-id: uint }
  {
    owner: principal,
    basket-id: uint,
    collateral-amount: uint,
    minted-amount: uint,
    created-at: uint,
    last-updated: uint
  }
)

;; User position index for lookup
(define-map user-positions
  { user: principal, index: uint }
  { position-id: uint }
)

;; Count of user positions
(define-map user-position-count
  { user: principal }
  { count: uint }
)

;; Price feeds (simulated oracle data)
(define-map price-feeds
  { feed-id: uint }
  {
    asset-name: (string-ascii 16),
    price: uint,
    last-updated: uint,
    updater: principal
  }
)

;; Authorized price updaters
(define-map price-updaters
  { updater: principal }
  { is-authorized: bool }
)

;; ==========================================
;; PRIVATE FUNCTIONS
;; ==========================================

;; Check if caller is contract owner
(define-private (is-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if protocol is active
(define-private (is-protocol-active)
  (not (var-get protocol-paused))
)

;; Calculate protocol fee
(define-private (calculate-fee (amount uint))
  (/ (* amount PROTOCOL-FEE) BASIS-POINTS)
)

;; Get basket collateral ratio
(define-private (get-collateral-ratio (collateral uint) (minted uint) (basket-price uint))
  (if (is-eq minted u0)
    u0
    (/ (* collateral PRICE-PRECISION) (* minted basket-price))
  )
)

;; Validate weights sum to 100
(define-private (validate-total-weight (total uint))
  (is-eq total u100)
)

;; ==========================================
;; PUBLIC FUNCTIONS - ADMIN
;; ==========================================

;; Pause/unpause protocol
(define-public (set-protocol-paused (paused bool))
  (begin
    (asserts! (is-owner) ERR-NOT-AUTHORIZED)
    (var-set protocol-paused paused)
    (ok true)
  )
)

;; Authorize price updater
(define-public (authorize-price-updater (updater principal) (authorized bool))
  (begin
    (asserts! (is-owner) ERR-NOT-AUTHORIZED)
    (map-set price-updaters { updater: updater } { is-authorized: authorized })
    (ok true)
  )
)

;; Update price feed
(define-public (update-price-feed (feed-id uint) (asset-name (string-ascii 16)) (price uint))
  (let (
    (updater-info (default-to { is-authorized: false } (map-get? price-updaters { updater: tx-sender })))
  )
    (asserts! (or (is-owner) (get is-authorized updater-info)) ERR-NOT-AUTHORIZED)
    (asserts! (> price u0) ERR-INVALID-PRICE)
    (map-set price-feeds
      { feed-id: feed-id }
      {
        asset-name: asset-name,
        price: price,
        last-updated: stacks-block-height,
        updater: tx-sender
      }
    )
    (ok true)
  )
)

;; Withdraw protocol fees
(define-public (withdraw-treasury (amount uint) (recipient principal))
  (begin
    (asserts! (is-owner) ERR-NOT-AUTHORIZED)
    (asserts! (<= amount (var-get treasury-balance)) ERR-INSUFFICIENT-BALANCE)
    (var-set treasury-balance (- (var-get treasury-balance) amount))
    (try! (stx-transfer? amount (as-contract tx-sender) recipient))
    (ok amount)
  )
)

;; ==========================================
;; PUBLIC FUNCTIONS - BASKET MANAGEMENT
;; ==========================================

;; Create a new synthetic basket
(define-public (create-basket (name (string-ascii 32)))
  (let (
    (basket-id (var-get next-basket-id))
  )
    (asserts! (is-protocol-active) ERR-BASKET-INACTIVE)
    (map-set baskets
      { basket-id: basket-id }
      {
        name: name,
        creator: tx-sender,
        total-weight: u0,
        total-minted: u0,
        total-collateral: u0,
        is-active: false,
        created-at: stacks-block-height
      }
    )
    (map-set basket-asset-count { basket-id: basket-id } { count: u0 })
    (var-set next-basket-id (+ basket-id u1))
    (var-set total-baskets (+ (var-get total-baskets) u1))
    (ok basket-id)
  )
)

;; Add asset to basket
(define-public (add-basket-asset
  (basket-id uint)
  (asset-name (string-ascii 16))
  (weight uint)
  (price-feed-id uint)
)
  (let (
    (basket (unwrap! (map-get? baskets { basket-id: basket-id }) ERR-BASKET-NOT-FOUND))
    (current-count (default-to { count: u0 } (map-get? basket-asset-count { basket-id: basket-id })))
    (asset-index (get count current-count))
  )
    (asserts! (is-eq (get creator basket) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (not (get is-active basket)) ERR-BASKET-ALREADY-EXISTS)
    (asserts! (< asset-index MAX-BASKET-ASSETS) ERR-INVALID-WEIGHT)
    (asserts! (and (> weight u0) (<= weight u100)) ERR-INVALID-WEIGHT)

    ;; Add asset
    (map-set basket-assets
      { basket-id: basket-id, asset-index: asset-index }
      {
        asset-name: asset-name,
        weight: weight,
        price-feed-id: price-feed-id
      }
    )

    ;; Update counts
    (map-set basket-asset-count { basket-id: basket-id } { count: (+ asset-index u1) })

    ;; Update basket total weight
    (map-set baskets
      { basket-id: basket-id }
      (merge basket { total-weight: (+ (get total-weight basket) weight) })
    )

    (ok asset-index)
  )
)

;; Activate basket (must have 100% weight)
(define-public (activate-basket (basket-id uint))
  (let (
    (basket (unwrap! (map-get? baskets { basket-id: basket-id }) ERR-BASKET-NOT-FOUND))
  )
    (asserts! (is-eq (get creator basket) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (validate-total-weight (get total-weight basket)) ERR-INVALID-WEIGHT)

    (map-set baskets
      { basket-id: basket-id }
      (merge basket { is-active: true })
    )
    (ok true)
  )
)

;; Deactivate basket
(define-public (deactivate-basket (basket-id uint))
  (let (
    (basket (unwrap! (map-get? baskets { basket-id: basket-id }) ERR-BASKET-NOT-FOUND))
  )
    (asserts! (or (is-owner) (is-eq (get creator basket) tx-sender)) ERR-NOT-AUTHORIZED)

    (map-set baskets
      { basket-id: basket-id }
      (merge basket { is-active: false })
    )
    (ok true)
  )
)

;; ==========================================
;; PUBLIC FUNCTIONS - MINTING & POSITIONS
;; ==========================================

;; Mint PPP tokens by opening a collateralized position
(define-public (mint-ppp (basket-id uint) (collateral-amount uint) (mint-amount uint))
  (let (
    (basket (unwrap! (map-get? baskets { basket-id: basket-id }) ERR-BASKET-NOT-FOUND))
    (position-id (var-get next-position-id))
    (user-count (default-to { count: u0 } (map-get? user-position-count { user: tx-sender })))
    (fee (calculate-fee mint-amount))
    (basket-price (get-basket-price basket-id))
  )
    (asserts! (is-protocol-active) ERR-BASKET-INACTIVE)
    (asserts! (get is-active basket) ERR-BASKET-INACTIVE)
    (asserts! (> collateral-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (> mint-amount u0) ERR-INVALID-AMOUNT)

    ;; Check collateralization ratio
    (asserts!
      (>= (* collateral-amount u100) (* mint-amount MIN-COLLATERAL-RATIO))
      ERR-INSUFFICIENT-COLLATERAL
    )

    ;; Transfer collateral
    (try! (stx-transfer? collateral-amount tx-sender (as-contract tx-sender)))

    ;; Create position
    (map-set positions
      { position-id: position-id }
      {
        owner: tx-sender,
        basket-id: basket-id,
        collateral-amount: collateral-amount,
        minted-amount: mint-amount,
        created-at: stacks-block-height,
        last-updated: stacks-block-height
      }
    )

    ;; Index user position
    (map-set user-positions
      { user: tx-sender, index: (get count user-count) }
      { position-id: position-id }
    )
    (map-set user-position-count
      { user: tx-sender }
      { count: (+ (get count user-count) u1) }
    )

    ;; Update basket stats
    (map-set baskets
      { basket-id: basket-id }
      (merge basket {
        total-minted: (+ (get total-minted basket) mint-amount),
        total-collateral: (+ (get total-collateral basket) collateral-amount)
      })
    )

    ;; Collect fee
    (var-set treasury-balance (+ (var-get treasury-balance) fee))

    ;; Mint tokens
    (try! (ft-mint? ppp-token (- mint-amount fee) tx-sender))

    ;; Update counters
    (var-set next-position-id (+ position-id u1))
    (var-set total-positions (+ (var-get total-positions) u1))

    (ok position-id)
  )
)

;; Add collateral to existing position
(define-public (add-collateral (position-id uint) (amount uint))
  (let (
    (position (unwrap! (map-get? positions { position-id: position-id }) ERR-POSITION-NOT-FOUND))
    (basket (unwrap! (map-get? baskets { basket-id: (get basket-id position) }) ERR-BASKET-NOT-FOUND))
  )
    (asserts! (is-eq (get owner position) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-AMOUNT)

    ;; Transfer additional collateral
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

    ;; Update position
    (map-set positions
      { position-id: position-id }
      (merge position {
        collateral-amount: (+ (get collateral-amount position) amount),
        last-updated: stacks-block-height
      })
    )

    ;; Update basket collateral
    (map-set baskets
      { basket-id: (get basket-id position) }
      (merge basket {
        total-collateral: (+ (get total-collateral basket) amount)
      })
    )

    (ok true)
  )
)

;; Burn PPP tokens and close/reduce position
(define-public (burn-ppp (position-id uint) (burn-amount uint))
  (let (
    (position (unwrap! (map-get? positions { position-id: position-id }) ERR-POSITION-NOT-FOUND))
    (basket (unwrap! (map-get? baskets { basket-id: (get basket-id position) }) ERR-BASKET-NOT-FOUND))
    (collateral-to-return (/ (* burn-amount (get collateral-amount position)) (get minted-amount position)))
  )
    (asserts! (is-eq (get owner position) tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> burn-amount u0) ERR-INVALID-AMOUNT)
    (asserts! (<= burn-amount (get minted-amount position)) ERR-INVALID-AMOUNT)

    ;; Burn tokens
    (try! (ft-burn? ppp-token burn-amount tx-sender))

    ;; Update position
    (map-set positions
      { position-id: position-id }
      (merge position {
        collateral-amount: (- (get collateral-amount position) collateral-to-return),
        minted-amount: (- (get minted-amount position) burn-amount),
        last-updated: stacks-block-height
      })
    )

    ;; Update basket stats
    (map-set baskets
      { basket-id: (get basket-id position) }
      (merge basket {
        total-minted: (- (get total-minted basket) burn-amount),
        total-collateral: (- (get total-collateral basket) collateral-to-return)
      })
    )

    ;; Return collateral
    (try! (as-contract (stx-transfer? collateral-to-return tx-sender (get owner position))))

    (ok collateral-to-return)
  )
)

;; Liquidate undercollateralized position
(define-public (liquidate-position (position-id uint))
  (let (
    (position (unwrap! (map-get? positions { position-id: position-id }) ERR-POSITION-NOT-FOUND))
    (basket (unwrap! (map-get? baskets { basket-id: (get basket-id position) }) ERR-BASKET-NOT-FOUND))
    (collateral (get collateral-amount position))
    (minted (get minted-amount position))
    (liquidation-bonus (/ (* collateral u10) u100)) ;; 10% liquidation bonus
  )
    ;; Check if position is undercollateralized
    (asserts!
      (< (* collateral u100) (* minted LIQUIDATION-THRESHOLD))
      ERR-INSUFFICIENT-COLLATERAL
    )

    ;; Liquidator must have enough tokens
    (asserts! (>= (ft-get-balance ppp-token tx-sender) minted) ERR-INSUFFICIENT-BALANCE)

    ;; Burn tokens from liquidator
    (try! (ft-burn? ppp-token minted tx-sender))

    ;; Transfer collateral + bonus to liquidator
    (try! (as-contract (stx-transfer? collateral tx-sender tx-sender)))

    ;; Clear position
    (map-set positions
      { position-id: position-id }
      (merge position {
        collateral-amount: u0,
        minted-amount: u0,
        last-updated: stacks-block-height
      })
    )

    ;; Update basket stats
    (map-set baskets
      { basket-id: (get basket-id position) }
      (merge basket {
        total-minted: (- (get total-minted basket) minted),
        total-collateral: (- (get total-collateral basket) collateral)
      })
    )

    (ok collateral)
  )
)

;; ==========================================
;; READ-ONLY FUNCTIONS
;; ==========================================

;; Get basket info
(define-read-only (get-basket (basket-id uint))
  (map-get? baskets { basket-id: basket-id })
)

;; Get basket asset info
(define-read-only (get-basket-asset (basket-id uint) (asset-index uint))
  (map-get? basket-assets { basket-id: basket-id, asset-index: asset-index })
)

;; Get basket asset count
(define-read-only (get-basket-asset-count (basket-id uint))
  (default-to { count: u0 } (map-get? basket-asset-count { basket-id: basket-id }))
)

;; Get position info
(define-read-only (get-position (position-id uint))
  (map-get? positions { position-id: position-id })
)

;; Get user position count
(define-read-only (get-user-position-count (user principal))
  (default-to { count: u0 } (map-get? user-position-count { user: user }))
)

;; Get user position by index
(define-read-only (get-user-position-at (user principal) (index uint))
  (map-get? user-positions { user: user, index: index })
)

;; Get price feed
(define-read-only (get-price-feed (feed-id uint))
  (map-get? price-feeds { feed-id: feed-id })
)

;; Calculate basket price based on weighted assets
(define-read-only (get-basket-price (basket-id uint))
  (let (
    (asset-count (get count (get-basket-asset-count basket-id)))
  )
    ;; Simplified: return base price if no assets or use first asset price
    (if (is-eq asset-count u0)
      PRICE-PRECISION
      (default-to PRICE-PRECISION
        (get price (map-get? price-feeds { feed-id: u1 }))
      )
    )
  )
)

;; Get position collateral ratio
(define-read-only (get-position-collateral-ratio (position-id uint))
  (let (
    (position (map-get? positions { position-id: position-id }))
  )
    (match position
      pos (if (is-eq (get minted-amount pos) u0)
            u0
            (/ (* (get collateral-amount pos) u100) (get minted-amount pos))
          )
      u0
    )
  )
)

;; Check if position is liquidatable
(define-read-only (is-liquidatable (position-id uint))
  (let (
    (ratio (get-position-collateral-ratio position-id))
  )
    (and (> ratio u0) (< ratio LIQUIDATION-THRESHOLD))
  )
)

;; Get protocol stats
(define-read-only (get-protocol-stats)
  {
    total-baskets: (var-get total-baskets),
    total-positions: (var-get total-positions),
    treasury-balance: (var-get treasury-balance),
    is-paused: (var-get protocol-paused)
  }
)

;; Get total PPP supply
(define-read-only (get-total-supply)
  (ft-get-supply ppp-token)
)

;; Get user PPP balance
(define-read-only (get-balance (account principal))
  (ft-get-balance ppp-token account)
)

;; Get contract owner
(define-read-only (get-owner)
  CONTRACT-OWNER
)

;; Check if address is authorized price updater
(define-read-only (is-price-updater (address principal))
  (default-to { is-authorized: false } (map-get? price-updaters { updater: address }))
)

;; ==========================================
;; TOKEN TRANSFER FUNCTIONS
;; ==========================================

;; Transfer PPP tokens
(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  (begin
    (asserts! (is-eq tx-sender sender) ERR-NOT-AUTHORIZED)
    (try! (ft-transfer? ppp-token amount sender recipient))
    (match memo to-print (print to-print) 0x)
    (ok true)
  )
)
