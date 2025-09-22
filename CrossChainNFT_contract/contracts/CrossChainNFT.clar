
;; title: CrossChainNFT
;; version: 1.0.0
;; summary: Cross-chain AMM liquidity pool for Bitcoin NFTs and Stacks digital assets
;; description: This contract enables cross-chain liquidity pooling and trading of Bitcoin NFTs and Stacks digital assets

;; traits
;; SIP009 NFT trait would be used for NFT interactions when available

;; token definitions
(define-fungible-token liquidity-token)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-insufficient-liquidity (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-slippage-exceeded (err u105))
(define-constant err-pool-exists (err u106))
(define-constant err-unauthorized (err u107))

;; Minimum liquidity to prevent division by zero
(define-constant minimum-liquidity u1000)

;; Fee in basis points (0.3% = 30 basis points)
(define-constant trading-fee-bps u30)
(define-constant fee-denominator u10000)

;; data vars
(define-data-var next-pool-id uint u1)
(define-data-var protocol-fee-recipient principal contract-owner)

;; data maps
;; Pool data structure
(define-map pools
  uint
  {
    asset-a: principal,
    asset-b: principal,
    reserve-a: uint,
    reserve-b: uint,
    total-supply: uint,
    fee-rate: uint
  })

;; User liquidity positions
(define-map liquidity-positions
  { pool-id: uint, provider: principal }
  { liquidity: uint, last-update: uint })

;; Pool lookup by asset pair
(define-map pool-lookup
  { asset-a: principal, asset-b: principal }
  uint)

;; NFT price oracle data
(define-map nft-prices
  principal
  { price: uint, last-update: uint, volume-24h: uint })

;; Cross-chain bridge mappings
(define-map bitcoin-nft-mappings
  { bitcoin-txid: (buff 32), bitcoin-vout: uint }
  { stacks-nft: principal, token-id: uint, status: (string-ascii 20) })

;; public functions

;; Create a new liquidity pool
(define-public (create-pool (asset-a principal) (asset-b principal) (initial-a uint) (initial-b uint))
  (let ((pool-id (var-get next-pool-id))
        (sorted-assets (sort-assets asset-a asset-b)))
    (asserts! (> initial-a u0) err-invalid-amount)
    (asserts! (> initial-b u0) err-invalid-amount)
    (asserts! (is-none (map-get? pool-lookup sorted-assets)) err-pool-exists)

    ;; Calculate initial liquidity (simple average to avoid sqrt complexity)
    (let ((initial-liquidity (/ (+ initial-a initial-b) u2)))
      (asserts! (>= initial-liquidity minimum-liquidity) err-insufficient-liquidity)

      ;; Create the pool
      (map-set pools pool-id {
        asset-a: (get asset-a sorted-assets),
        asset-b: (get asset-b sorted-assets),
        reserve-a: initial-a,
        reserve-b: initial-b,
        total-supply: initial-liquidity,
        fee-rate: trading-fee-bps
      })

      ;; Set pool lookup
      (map-set pool-lookup sorted-assets pool-id)

      ;; Record liquidity position
      (map-set liquidity-positions
        { pool-id: pool-id, provider: tx-sender }
        { liquidity: initial-liquidity, last-update: block-height })

      ;; Mint liquidity tokens
      (try! (ft-mint? liquidity-token initial-liquidity tx-sender))

      ;; Update next pool ID
      (var-set next-pool-id (+ pool-id u1))

      (ok pool-id))))

;; Add liquidity to existing pool
(define-public (add-liquidity (pool-id uint) (amount-a-desired uint) (amount-b-desired uint) (amount-a-min uint) (amount-b-min uint))
  (let ((pool (unwrap! (map-get? pools pool-id) err-not-found)))
    (let ((reserve-a (get reserve-a pool))
          (reserve-b (get reserve-b pool))
          (total-supply (get total-supply pool)))

      ;; Calculate optimal amounts
      (let ((amount-b-optimal (/ (* amount-a-desired reserve-b) reserve-a))
            (amount-a-optimal (/ (* amount-b-desired reserve-a) reserve-b)))

        (let ((amount-a (if (<= amount-b-optimal amount-b-desired)
                           amount-a-desired
                           amount-a-optimal))
              (amount-b (if (<= amount-b-optimal amount-b-desired)
                           amount-b-optimal
                           amount-b-desired)))

          ;; Check slippage
          (asserts! (>= amount-a amount-a-min) err-slippage-exceeded)
          (asserts! (>= amount-b amount-b-min) err-slippage-exceeded)

          ;; Calculate liquidity to mint
          (let ((liquidity (min (/ (* amount-a total-supply) reserve-a)
                               (/ (* amount-b total-supply) reserve-b))))

            ;; Update pool reserves
            (map-set pools pool-id (merge pool {
              reserve-a: (+ reserve-a amount-a),
              reserve-b: (+ reserve-b amount-b),
              total-supply: (+ total-supply liquidity)
            }))

            ;; Update liquidity position
            (let ((current-position (default-to { liquidity: u0, last-update: u0 }
                                                (map-get? liquidity-positions { pool-id: pool-id, provider: tx-sender }))))
              (map-set liquidity-positions
                { pool-id: pool-id, provider: tx-sender }
                { liquidity: (+ (get liquidity current-position) liquidity),
                  last-update: block-height }))

            ;; Mint liquidity tokens
            (try! (ft-mint? liquidity-token liquidity tx-sender))

            (ok { amount-a: amount-a, amount-b: amount-b, liquidity: liquidity })))))))

;; Remove liquidity from pool
(define-public (remove-liquidity (pool-id uint) (liquidity uint) (amount-a-min uint) (amount-b-min uint))
  (let ((pool (unwrap! (map-get? pools pool-id) err-not-found))
        (position (unwrap! (map-get? liquidity-positions { pool-id: pool-id, provider: tx-sender }) err-not-found)))

    (asserts! (>= (get liquidity position) liquidity) err-insufficient-balance)

    (let ((total-supply (get total-supply pool))
          (reserve-a (get reserve-a pool))
          (reserve-b (get reserve-b pool)))

      ;; Calculate amounts to return
      (let ((amount-a (/ (* liquidity reserve-a) total-supply))
            (amount-b (/ (* liquidity reserve-b) total-supply)))

        ;; Check slippage
        (asserts! (>= amount-a amount-a-min) err-slippage-exceeded)
        (asserts! (>= amount-b amount-b-min) err-slippage-exceeded)

        ;; Update pool
        (map-set pools pool-id (merge pool {
          reserve-a: (- reserve-a amount-a),
          reserve-b: (- reserve-b amount-b),
          total-supply: (- total-supply liquidity)
        }))

        ;; Update position
        (map-set liquidity-positions
          { pool-id: pool-id, provider: tx-sender }
          { liquidity: (- (get liquidity position) liquidity),
            last-update: block-height })

        ;; Burn liquidity tokens
        (try! (ft-burn? liquidity-token liquidity tx-sender))

        (ok { amount-a: amount-a, amount-b: amount-b })))))

;; Swap exact amount of asset A for asset B
(define-public (swap-exact-a-for-b (pool-id uint) (amount-in uint) (amount-out-min uint))
  (let ((pool (unwrap! (map-get? pools pool-id) err-not-found)))
    (let ((reserve-a (get reserve-a pool))
          (reserve-b (get reserve-b pool))
          (fee-rate (get fee-rate pool)))

      ;; Calculate output amount with fee
      (let ((amount-in-with-fee (- amount-in (/ (* amount-in fee-rate) fee-denominator)))
            (numerator (* amount-in-with-fee reserve-b))
            (denominator (+ reserve-a amount-in-with-fee))
            (amount-out (/ numerator denominator)))

        (asserts! (>= amount-out amount-out-min) err-slippage-exceeded)
        (asserts! (> amount-out u0) err-invalid-amount)

        ;; Update reserves
        (map-set pools pool-id (merge pool {
          reserve-a: (+ reserve-a amount-in),
          reserve-b: (- reserve-b amount-out)
        }))

        (ok amount-out)))))

;; Bridge Bitcoin NFT to Stacks
(define-public (bridge-bitcoin-nft (bitcoin-txid (buff 32)) (bitcoin-vout uint) (stacks-nft principal) (token-id uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (asserts! (is-none (map-get? bitcoin-nft-mappings { bitcoin-txid: bitcoin-txid, bitcoin-vout: bitcoin-vout })) err-pool-exists)

    (map-set bitcoin-nft-mappings
      { bitcoin-txid: bitcoin-txid, bitcoin-vout: bitcoin-vout }
      { stacks-nft: stacks-nft, token-id: token-id, status: "bridged" })

    (ok true)))

;; Update NFT price oracle
(define-public (update-nft-price (nft-contract principal) (price uint) (volume-24h uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (map-set nft-prices nft-contract {
      price: price,
      last-update: block-height,
      volume-24h: volume-24h
    })
    (ok true)))

;; read only functions

;; Get pool information
(define-read-only (get-pool (pool-id uint))
  (map-get? pools pool-id))

;; Get pool by asset pair
(define-read-only (get-pool-by-assets (asset-a principal) (asset-b principal))
  (let ((sorted-assets (sort-assets asset-a asset-b)))
    (match (map-get? pool-lookup sorted-assets)
      pool-id (map-get? pools pool-id)
      none)))

;; Get liquidity position
(define-read-only (get-liquidity-position (pool-id uint) (provider principal))
  (map-get? liquidity-positions { pool-id: pool-id, provider: provider }))

;; Get output amount for swap
(define-read-only (get-amount-out (amount-in uint) (reserve-in uint) (reserve-out uint) (fee-rate uint))
  (let ((amount-in-with-fee (- amount-in (/ (* amount-in fee-rate) fee-denominator)))
        (numerator (* amount-in-with-fee reserve-out))
        (denominator (+ reserve-in amount-in-with-fee)))
    (if (> denominator u0)
      (some (/ numerator denominator))
      none)))

;; Get NFT price
(define-read-only (get-nft-price (nft-contract principal))
  (map-get? nft-prices nft-contract))

;; Get Bitcoin NFT mapping
(define-read-only (get-bitcoin-mapping (bitcoin-txid (buff 32)) (bitcoin-vout uint))
  (map-get? bitcoin-nft-mappings { bitcoin-txid: bitcoin-txid, bitcoin-vout: bitcoin-vout }))

;; private functions

;; Min function
(define-private (min (a uint) (b uint))
  (if (<= a b) a b))

;; Convert buffer to uint (little-endian)
(define-private (byte-to-uint (byte (buff 1)))
  (unwrap-panic (index-of 0x000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f202122232425262728292a2b2c2d2e2f303132333435363738393a3b3c3d3e3f404142434445464748494a4b4c4d4e4f505152535455565758595a5b5c5d5e5f606162636465666768696a6b6c6d6e6f707172737475767778797a7b7c7d7e7f808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9fa0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebfc0c1c2c3c4c5c6c7c8c9cacbcccdcecfd0d1d2d3d4d5d6d7d8d9dadbdcdddedfe0e1e2e3e4e5e6e7e8e9eaebecedeeeff0f1f2f3f4f5f6f7f8f9fafbfcfdfeff byte)))

;; Convert buffer to uint (big-endian) fold helper
(define-private (convert-buff-fold (byte (buff 1)) (acc uint))
  (+ (* acc u256) (byte-to-uint byte)))

;; Convert buffer to uint (big-endian)
(define-private (convert-buff-to-uint (buff (buff 8)))
  (fold convert-buff-fold buff u0))


;; Convert principal to uint for comparison
(define-private (principal-to-uint (p principal))
  (let ((hash (keccak256 (unwrap-panic (to-consensus-buff? p)))))
    (convert-buff-to-uint (unwrap-panic (as-max-len? (unwrap-panic (slice? hash u0 u8)) u8)))))

;; Sort asset pairs for consistent ordering
(define-private (sort-assets (asset-a principal) (asset-b principal))
  (if (< (principal-to-uint asset-a) (principal-to-uint asset-b))
    { asset-a: asset-a, asset-b: asset-b }
    { asset-a: asset-b, asset-b: asset-a }))
