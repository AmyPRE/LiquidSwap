;; LiquidSwap - Decentralized Automated Market Maker
;; Built on Stacks blockchain with Bitcoin-secured liquidity pools

;; Constants
(define-constant deployer tx-sender)
(define-constant err-unauthorized (err u200))
(define-constant err-forbidden (err u201))
(define-constant err-low-liquidity (err u202))
(define-constant err-bad-amount (err u203))
(define-constant err-slippage-too-high (err u204))
(define-constant err-cannot-be-zero (err u205))
(define-constant err-pair-exists (err u206))
(define-constant err-pair-not-found (err u207))
(define-constant err-balance-too-low (err u208))

(define-constant swap-fee-divisor u1000)
(define-constant swap-fee-rate u3) ;; 0.3% trading fee

;; State Variables
(define-data-var pair-counter uint u0)

;; Storage Maps
(define-map trading-pairs
  { pair-id: uint }
  {
    asset-a: principal,
    asset-b: principal,
    balance-a: uint,
    balance-b: uint,
    lp-token-supply: uint
  }
)

(define-map provider-shares
  { pair-id: uint, liquidity-provider: principal }
  { share-balance: uint }
)

(define-map pair-registry
  { creator: principal, asset-a: principal, asset-b: principal }
  { pair-id: uint }
)

;; Read-only Functions

(define-read-only (fetch-pair (pair-id uint))
  (map-get? trading-pairs { pair-id: pair-id })
)

(define-read-only (fetch-provider-balance (pair-id uint) (liquidity-provider principal))
  (default-to 
    { share-balance: u0 }
    (map-get? provider-shares { pair-id: pair-id, liquidity-provider: liquidity-provider })
  )
)

(define-read-only (lookup-pair-id (asset-a principal) (asset-b principal))
  (map-get? pair-registry { creator: deployer, asset-a: asset-a, asset-b: asset-b })
)

(define-read-only (compute-output-amount (input-amount uint) (input-reserve uint) (output-reserve uint))
  (let
    (
      (fee-adjusted-input (- (* input-amount (- swap-fee-divisor swap-fee-rate)) u0))
      (output-numerator (* fee-adjusted-input output-reserve))
      (output-denominator (+ (* input-reserve swap-fee-divisor) fee-adjusted-input))
    )
    (ok (/ output-numerator output-denominator))
  )
)

(define-read-only (estimate-swap (pair-id uint) (input-token principal) (input-amount uint))
  (let
    (
      (pair-data (unwrap! (fetch-pair pair-id) err-pair-not-found))
      (asset-a (get asset-a pair-data))
      (asset-b (get asset-b pair-data))
      (balance-a (get balance-a pair-data))
      (balance-b (get balance-b pair-data))
    )
    (if (is-eq input-token asset-a)
      (compute-output-amount input-amount balance-a balance-b)
      (if (is-eq input-token asset-b)
        (compute-output-amount input-amount balance-b balance-a)
        err-pair-not-found
      )
    )
  )
)

;; Helper Functions

(define-private (select-minimum (value-a uint) (value-b uint))
  (if (< value-a value-b) value-a value-b)
)

;; Public Functions

(define-public (initialize-pair (asset-a principal) (asset-b principal) (initial-a uint) (initial-b uint))
  (let
    (
      (next-pair-id (var-get pair-counter))
      (lp-tokens (sqrti (* initial-a initial-b)))
    )
    (asserts! (> initial-a u0) err-cannot-be-zero)
    (asserts! (> initial-b u0) err-cannot-be-zero)
    (asserts! (is-none (lookup-pair-id asset-a asset-b)) err-pair-exists)
    
    ;; Initialize trading pair
    (map-set trading-pairs
      { pair-id: next-pair-id }
      {
        asset-a: asset-a,
        asset-b: asset-b,
        balance-a: initial-a,
        balance-b: initial-b,
        lp-token-supply: lp-tokens
      }
    )
    
    ;; Register pair lookup
    (map-set pair-registry
      { creator: deployer, asset-a: asset-a, asset-b: asset-b }
      { pair-id: next-pair-id }
    )
    
    ;; Issue LP tokens to creator
    (map-set provider-shares
      { pair-id: next-pair-id, liquidity-provider: tx-sender }
      { share-balance: lp-tokens }
    )
    
    ;; Update pair counter
    (var-set pair-counter (+ next-pair-id u1))
    
    (ok next-pair-id)
  )
)

(define-public (deposit-liquidity (pair-id uint) (deposit-a uint) (deposit-b uint) (minimum-lp-tokens uint))
  (let
    (
      (pair-data (unwrap! (fetch-pair pair-id) err-pair-not-found))
      (balance-a (get balance-a pair-data))
      (balance-b (get balance-b pair-data))
      (lp-token-supply (get lp-token-supply pair-data))
      (lp-tokens-issued (select-minimum 
        (/ (* deposit-a lp-token-supply) balance-a)
        (/ (* deposit-b lp-token-supply) balance-b)
      ))
      (provider-balance (get share-balance (fetch-provider-balance pair-id tx-sender)))
    )
    (asserts! (> deposit-a u0) err-cannot-be-zero)
    (asserts! (> deposit-b u0) err-cannot-be-zero)
    (asserts! (>= lp-tokens-issued minimum-lp-tokens) err-slippage-too-high)
    
    ;; Update pair balances
    (map-set trading-pairs
      { pair-id: pair-id }
      (merge pair-data {
        balance-a: (+ balance-a deposit-a),
        balance-b: (+ balance-b deposit-b),
        lp-token-supply: (+ lp-token-supply lp-tokens-issued)
      })
    )
    
    ;; Update provider balance
    (map-set provider-shares
      { pair-id: pair-id, liquidity-provider: tx-sender }
      { share-balance: (+ provider-balance lp-tokens-issued) }
    )
    
    (ok lp-tokens-issued)
  )
)

(define-public (withdraw-liquidity (pair-id uint) (lp-tokens-to-burn uint) (minimum-a uint) (minimum-b uint))
  (let
    (
      (pair-data (unwrap! (fetch-pair pair-id) err-pair-not-found))
      (balance-a (get balance-a pair-data))
      (balance-b (get balance-b pair-data))
      (lp-token-supply (get lp-token-supply pair-data))
      (provider-balance (get share-balance (fetch-provider-balance pair-id tx-sender)))
      (withdrawn-a (/ (* lp-tokens-to-burn balance-a) lp-token-supply))
      (withdrawn-b (/ (* lp-tokens-to-burn balance-b) lp-token-supply))
    )
    (asserts! (> lp-tokens-to-burn u0) err-cannot-be-zero)
    (asserts! (>= provider-balance lp-tokens-to-burn) err-balance-too-low)
    (asserts! (>= withdrawn-a minimum-a) err-slippage-too-high)
    (asserts! (>= withdrawn-b minimum-b) err-slippage-too-high)
    
    ;; Update pair balances
    (map-set trading-pairs
      { pair-id: pair-id }
      (merge pair-data {
        balance-a: (- balance-a withdrawn-a),
        balance-b: (- balance-b withdrawn-b),
        lp-token-supply: (- lp-token-supply lp-tokens-to-burn)
      })
    )
    
    ;; Update provider balance
    (map-set provider-shares
      { pair-id: pair-id, liquidity-provider: tx-sender }
      { share-balance: (- provider-balance lp-tokens-to-burn) }
    )
    
    (ok { withdrawn-a: withdrawn-a, withdrawn-b: withdrawn-b })
  )
)

(define-public (trade-a-for-b (pair-id uint) (input-amount uint) (minimum-output uint))
  (let
    (
      (pair-data (unwrap! (fetch-pair pair-id) err-pair-not-found))
      (balance-a (get balance-a pair-data))
      (balance-b (get balance-b pair-data))
      (output-amount (unwrap! (compute-output-amount input-amount balance-a balance-b) err-bad-amount))
    )
    (asserts! (> input-amount u0) err-cannot-be-zero)
    (asserts! (>= output-amount minimum-output) err-slippage-too-high)
    
    ;; Update pair balances
    (map-set trading-pairs
      { pair-id: pair-id }
      (merge pair-data {
        balance-a: (+ balance-a input-amount),
        balance-b: (- balance-b output-amount)
      })
    )
    
    (ok output-amount)
  )
)

(define-public (trade-b-for-a (pair-id uint) (input-amount uint) (minimum-output uint))
  (let
    (
      (pair-data (unwrap! (fetch-pair pair-id) err-pair-not-found))
      (balance-a (get balance-a pair-data))
      (balance-b (get balance-b pair-data))
      (output-amount (unwrap! (compute-output-amount input-amount balance-b balance-a) err-bad-amount))
    )
    (asserts! (> input-amount u0) err-cannot-be-zero)
    (asserts! (>= output-amount minimum-output) err-slippage-too-high)
    
    ;; Update pair balances
    (map-set trading-pairs
      { pair-id: pair-id }
      (merge pair-data {
        balance-a: (- balance-a output-amount),
        balance-b: (+ balance-b input-amount)
      })
    )
    
    (ok output-amount)
  )
)
