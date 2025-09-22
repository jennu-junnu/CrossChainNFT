# CrossChainNFT

A cross-chain Automated Market Maker (AMM) liquidity pool for Bitcoin NFTs and Stacks digital assets, enabling seamless cross-chain trading and liquidity provision.

## Overview

CrossChainNFT is a sophisticated smart contract built on the Stacks blockchain that facilitates cross-chain liquidity pooling and trading of Bitcoin NFTs and Stacks digital assets. The contract implements an AMM-style liquidity pool with features for bridging Bitcoin NFTs, price oracles, and efficient token swapping mechanisms.

## Features

- **Cross-Chain NFT Bridging**: Bridge Bitcoin NFTs to the Stacks ecosystem with secure mapping and tracking
- **AMM Liquidity Pools**: Create and manage liquidity pools between different digital assets
- **Liquidity Mining**: Provide liquidity and earn trading fees through liquidity token rewards
- **Token Swapping**: Execute efficient swaps with automated market making algorithms
- **Price Oracle Integration**: Real-time NFT price feeds with volume tracking
- **Slippage Protection**: Built-in slippage protection for all trading operations
- **Fee Management**: Configurable trading fees with protocol fee distribution
- **Multi-Asset Support**: Support for various Stacks digital assets and bridged Bitcoin NFTs

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Clarity Version**: 2
- **Epoch**: 2.5
- **Token Standard**: Custom fungible token for liquidity representation
- **Trading Fee**: 0.3% (30 basis points) with configurable fee structure
- **Minimum Liquidity**: 1,000 units to prevent division by zero attacks

## Architecture

### Core Components

1. **Liquidity Pools**: Store asset reserves, total supply, and fee rates
2. **Liquidity Positions**: Track individual user contributions to pools
3. **NFT Price Oracle**: Maintain price feeds and volume data for NFTs
4. **Cross-Chain Bridge**: Map Bitcoin NFTs to Stacks representations
5. **Pool Lookup**: Efficient asset pair to pool ID mapping

### Data Structures

- **Pool Data**: Asset pairs, reserves, total supply, and fee configuration
- **Liquidity Positions**: User-specific liquidity amounts and update timestamps
- **NFT Prices**: Price, last update, and 24-hour volume data
- **Bitcoin Mappings**: Transaction ID, output index, and bridging status

## Installation

### Prerequisites

- [Clarinet](https://docs.hiro.so/clarinet) - Stacks smart contract development tool
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Stacks CLI](https://docs.stacks.co/docs/cli)

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd CrossChainNFT
```

2. Navigate to the contract directory:
```bash
cd CrossChainNFT_contract
```

3. Install dependencies:
```bash
npm install
```

4. Initialize Clarinet (if not already done):
```bash
clarinet new .
```

## Usage Examples

### Creating a Liquidity Pool

```clarity
;; Create a new pool between two assets
(contract-call? .CrossChainNFT create-pool
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7.token-a
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7.token-b
  u1000000  ;; initial amount A
  u2000000) ;; initial amount B
```

### Adding Liquidity

```clarity
;; Add liquidity to an existing pool
(contract-call? .CrossChainNFT add-liquidity
  u1        ;; pool ID
  u500000   ;; desired amount A
  u1000000  ;; desired amount B
  u450000   ;; minimum amount A (slippage protection)
  u900000)  ;; minimum amount B (slippage protection)
```

### Removing Liquidity

```clarity
;; Remove liquidity from a pool
(contract-call? .CrossChainNFT remove-liquidity
  u1      ;; pool ID
  u100000 ;; liquidity tokens to burn
  u50000  ;; minimum amount A to receive
  u100000) ;; minimum amount B to receive
```

### Token Swapping

```clarity
;; Swap exact amount of asset A for asset B
(contract-call? .CrossChainNFT swap-exact-a-for-b
  u1      ;; pool ID
  u100000 ;; amount in
  u95000) ;; minimum amount out (slippage protection)
```

### Bridging Bitcoin NFTs

```clarity
;; Bridge a Bitcoin NFT to Stacks (owner only)
(contract-call? .CrossChainNFT bridge-bitcoin-nft
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef ;; Bitcoin transaction ID
  u0 ;; Bitcoin output index
  'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7.bitcoin-nft ;; Stacks NFT contract
  u1) ;; Token ID
```

## Contract Functions Documentation

### Public Functions

#### Pool Management

- **`create-pool`**: Initialize a new liquidity pool between two assets
  - Parameters: `asset-a`, `asset-b`, `initial-a`, `initial-b`
  - Returns: Pool ID on success

- **`add-liquidity`**: Add liquidity to an existing pool
  - Parameters: `pool-id`, `amount-a-desired`, `amount-b-desired`, `amount-a-min`, `amount-b-min`
  - Returns: Actual amounts added and liquidity tokens minted

- **`remove-liquidity`**: Remove liquidity from a pool
  - Parameters: `pool-id`, `liquidity`, `amount-a-min`, `amount-b-min`
  - Returns: Amounts withdrawn

#### Trading Functions

- **`swap-exact-a-for-b`**: Swap exact amount of asset A for asset B
  - Parameters: `pool-id`, `amount-in`, `amount-out-min`
  - Returns: Amount of asset B received

#### Cross-Chain Functions

- **`bridge-bitcoin-nft`**: Bridge Bitcoin NFT to Stacks (owner only)
  - Parameters: `bitcoin-txid`, `bitcoin-vout`, `stacks-nft`, `token-id`
  - Returns: Success confirmation

- **`update-nft-price`**: Update NFT price oracle (owner only)
  - Parameters: `nft-contract`, `price`, `volume-24h`
  - Returns: Success confirmation

### Read-Only Functions

- **`get-pool`**: Retrieve pool information by ID
- **`get-pool-by-assets`**: Find pool by asset pair
- **`get-liquidity-position`**: Get user's liquidity position
- **`get-amount-out`**: Calculate swap output amount
- **`get-nft-price`**: Retrieve NFT price data
- **`get-bitcoin-mapping`**: Get Bitcoin NFT bridge mapping

## Testing

Run the test suite:

```bash
npm test
```

Run tests with coverage:

```bash
npm run test:report
```

Watch mode for development:

```bash
npm run test:watch
```

## Deployment Guide

### Local Development

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy contract in console:
```clarity
::deploy_contract CrossChainNFT
```

### Testnet Deployment

1. Configure testnet settings in `settings/Testnet.toml`

2. Deploy to testnet:
```bash
clarinet deployment generate --testnet
clarinet deployment apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Deploy to mainnet:
```bash
clarinet deployment generate --mainnet
clarinet deployment apply --mainnet
```

## Security Considerations

### Access Controls

- Contract owner privileges are limited to bridge operations and price oracle updates
- All trading functions are permissionless and decentralized
- Liquidity operations are user-controlled with no admin intervention

### Economic Security

- Minimum liquidity requirements prevent manipulation of small pools
- Slippage protection on all user-facing operations
- Trading fees discourage excessive arbitrage and provide sustainable revenue

### Technical Security

- Input validation on all parameters
- Integer overflow protection through Clarity's built-in safety features
- Consistent asset ordering prevents duplicate pools
- Comprehensive error handling with descriptive error codes

### Known Limitations

- Price oracle requires trusted updates (consider implementing decentralized oracle solutions)
- Cross-chain bridge operations require manual intervention for security
- No flash loan protection (consider implementing time locks for large operations)

## Error Codes

- `u100`: Owner-only operation attempted by non-owner
- `u101`: Pool or resource not found
- `u102`: Insufficient balance for operation
- `u103`: Insufficient liquidity in pool
- `u104`: Invalid amount (zero or negative)
- `u105`: Slippage tolerance exceeded
- `u106`: Pool already exists for asset pair
- `u107`: Unauthorized operation

## Contributing

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass
5. Submit a pull request

## License

This project is licensed under the ISC License.

## Support

For questions and support, please open an issue in the repository or contact the development team.