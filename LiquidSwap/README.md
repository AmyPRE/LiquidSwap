# LiquidSwap AMM

**LiquidSwap** is a decentralized Automated Market Maker (AMM) protocol built on the Stacks blockchain, bringing trustless token swaps with Bitcoin-backed security.

## Overview

LiquidSwap enables permissionless token trading through liquidity pools powered by a constant product market maker formula (x × y = k). Users can create trading pairs, provide liquidity to earn fees, and swap tokens without relying on centralized intermediaries.

## Features

- **Bitcoin-Secured Trading**: Leverages Stacks' Proof of Transfer for Bitcoin-level security
- **Constant Product AMM**: Implements the battle-tested x × y = k pricing algorithm
- **0.3% Trading Fee**: Competitive fee structure distributed to liquidity providers
- **Slippage Protection**: Built-in safeguards for all trading and liquidity operations
- **Unlimited Trading Pairs**: Create and manage any token pair combination
- **LP Token System**: Proportional fee distribution through share-based tokens

## Smart Contract Architecture

### Core Functions

#### Pool Initialization

**`initialize-pair`**
Create a new trading pair with initial liquidity.

```clarity
(initialize-pair (asset-a principal) (asset-b principal) (initial-a uint) (initial-b uint))
```

**Parameters:**
- `asset-a`: Contract address for first token
- `asset-b`: Contract address for second token
- `initial-a`: Initial deposit amount of asset A
- `initial-b`: Initial deposit amount of asset B

**Returns:** Pair ID (uint)

**Example:**
```clarity
;; Create STX/USDA pair with 500 STX and 25,000 USDA
(contract-call? .liquidswap-amm initialize-pair 
  .stx-token 
  .usda-token 
  u500000000 
  u25000000000
)
```

#### Liquidity Management

**`deposit-liquidity`**
Add liquidity to an existing pair and receive LP tokens.

```clarity
(deposit-liquidity (pair-id uint) (deposit-a uint) (deposit-b uint) (minimum-lp-tokens uint))
```

**Parameters:**
- `pair-id`: Trading pair identifier
- `deposit-a`: Amount of asset A to deposit
- `deposit-b`: Amount of asset B to deposit
- `minimum-lp-tokens`: Minimum LP tokens to receive (slippage protection)

**Returns:** LP tokens issued

**`withdraw-liquidity`**
Withdraw liquidity by burning LP tokens.

```clarity
(withdraw-liquidity (pair-id uint) (lp-tokens-to-burn uint) (minimum-a uint) (minimum-b uint))
```

**Parameters:**
- `pair-id`: Trading pair identifier
- `lp-tokens-to-burn`: Amount of LP tokens to burn
- `minimum-a`: Minimum asset A to receive
- `minimum-b`: Minimum asset B to receive

**Returns:** Tuple `{ withdrawn-a: uint, withdrawn-b: uint }`

#### Token Trading

**`trade-a-for-b`**
Swap asset A for asset B.

```clarity
(trade-a-for-b (pair-id uint) (input-amount uint) (minimum-output uint))
```

**Parameters:**
- `pair-id`: Trading pair identifier
- `input-amount`: Exact amount of asset A to trade
- `minimum-output`: Minimum asset B to receive (slippage protection)

**Returns:** Actual amount of asset B received

**`trade-b-for-a`**
Swap asset B for asset A.

```clarity
(trade-b-for-a (pair-id uint) (input-amount uint) (minimum-output uint))
```

**Parameters:**
- `pair-id`: Trading pair identifier
- `input-amount`: Exact amount of asset B to trade
- `minimum-output`: Minimum asset A to receive (slippage protection)

**Returns:** Actual amount of asset A received

### Query Functions

**`fetch-pair`**
Retrieve complete trading pair information.

```clarity
(fetch-pair (pair-id uint))
```

**Returns:** Pair data including assets, balances, and LP token supply

**`fetch-provider-balance`**
Check LP token balance for a liquidity provider.

```clarity
(fetch-provider-balance (pair-id uint) (liquidity-provider principal))
```

**Returns:** `{ share-balance: uint }`

**`estimate-swap`**
Calculate expected output for a trade before execution.

```clarity
(estimate-swap (pair-id uint) (input-token principal) (input-amount uint))
```

**Returns:** Estimated output amount

**`lookup-pair-id`**
Find pair ID for a token combination.

```clarity
(lookup-pair-id (asset-a principal) (asset-b principal))
```

**Returns:** `{ pair-id: uint }` or none

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u200 | `err-unauthorized` | Caller lacks permission |
| u201 | `err-forbidden` | Operation not allowed |
| u202 | `err-low-liquidity` | Insufficient pool liquidity |
| u203 | `err-bad-amount` | Invalid amount specified |
| u204 | `err-slippage-too-high` | Slippage exceeds tolerance |
| u205 | `err-cannot-be-zero` | Amount must be greater than zero |
| u206 | `err-pair-exists` | Trading pair already exists |
| u207 | `err-pair-not-found` | Trading pair does not exist |
| u208 | `err-balance-too-low` | Insufficient token balance |

## Economics

### Pricing Formula

LiquidSwap uses the constant product formula:

```
balance-a × balance-b = k
```

This ensures:
- Automatic price discovery based on supply and demand
- Deeper liquidity = less slippage
- Prices adjust with each trade

### Fee Mechanism

- **Trading Fee**: 0.3% on every swap
- **Fee Allocation**: 100% to liquidity providers
- **Distribution**: Proportional to LP token holdings

### LP Token Valuation

LP tokens represent fractional ownership:

```
LP tokens = sqrt(deposit-a × deposit-b)
```

Your share of the pool:
```
share = your-lp-tokens / total-lp-supply
```

## Usage Examples

### Creating a New Pool

```clarity
;; Initialize BTC/STX trading pair
(contract-call? .liquidswap-amm initialize-pair 
  'SP3DX3H4FEYZJZ586MFBS25ZW3HZDMEW92260R2PR.btc-token
  'SP3DX3H4FEYZJZ586MFBS25ZW3HZDMEW92260R2PR.stx-token
  u100000000  ;; 1 BTC
  u1000000000 ;; 10 STX
)
```

### Adding Liquidity

```clarity
;; Add more liquidity to pair 0
(contract-call? .liquidswap-amm deposit-liquidity 
  u0           ;; pair-id
  u50000000    ;; 0.5 BTC
  u500000000   ;; 5 STX
  u70000000    ;; minimum LP tokens (1% slippage)
)
```

### Trading Tokens

```clarity
;; Swap 5 STX for BTC with max 2% slippage
(contract-call? .liquidswap-amm trade-b-for-a 
  u0          ;; pair-id
  u5000000    ;; 5 STX input
  u48000000   ;; minimum BTC output (2% slippage)
)
```

### Checking Estimates

```clarity
;; Get quote before trading
(contract-call? .liquidswap-amm estimate-swap 
  u0 
  'SP3DX3H4FEYZJZ586MFBS25ZW3HZDMEW92260R2PR.stx-token
  u5000000
)
```

## Development Setup

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0+
- [Stacks CLI](https://docs.stacks.co/docs/stacks-cli)
- Node.js 16+ (for integration tests)

### Installation

```bash
# Clone repository
git clone https://github.com/AmyPRE/liquidswap-amm
cd liquidswap-amm

# Install dependencies
clarinet integrate
```

### Testing

```bash
# Run all tests
clarinet test

# Run specific test file
clarinet test tests/liquidswap_test.clar

# Check contract validity
clarinet check
```

### Local Development

```bash
# Start local devnet
clarinet devnet start

# Deploy to devnet
clarinet devnet deploy
```

### Deployment

```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet (ensure thorough testing first!)
clarinet deploy --mainnet
```

## Security Best Practices

### For Traders
- Always set reasonable slippage tolerances
- Check price estimates before large trades
- Be aware of price impact on smaller pools
- Monitor for front-running on valuable trades

### For Liquidity Providers
- Understand impermanent loss risks
- Diversify across multiple pools
- Monitor pool health and volume
- Withdraw liquidity if pool becomes imbalanced

### For Developers
- Audit code thoroughly before mainnet deployment
- Test edge cases (zero amounts, overflow, underflow)
- Implement rate limiting for production use
- Monitor for unusual trading patterns

## Contributing

We welcome contributions! 