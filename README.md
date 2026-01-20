# PurchaseProtocol

Decentralized protocol for minting purchasing power preservation instruments through synthetic baskets that hedge against monetary debasement and maintain real value across economic cycles.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage Examples](#usage-examples)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

PurchaseProtocol is a decentralized finance (DeFi) protocol built on the Stacks blockchain using the Clarity smart contract language. The protocol enables users to mint PPP (Purchasing Power Preservation) tokens by depositing collateral against synthetic baskets of assets designed to hedge against monetary debasement.

The protocol implements a collateralized debt position (CDP) model where users must maintain adequate collateralization ratios to ensure system solvency. Undercollateralized positions can be liquidated by other participants, creating a self-sustaining ecosystem.

## Features

### Core Functionality

- **Synthetic Basket Creation**: Create customizable baskets composed of up to 10 weighted assets for diversified hedging strategies
- **Collateralized Minting**: Mint PPP tokens by depositing STX collateral against selected baskets
- **Position Management**: Add collateral, burn tokens, and manage positions with real-time collateral ratio tracking
- **Liquidation Mechanism**: Automated liquidation system for undercollateralized positions with liquidator incentives

### Protocol Mechanics

- **Minimum Collateralization**: 150% collateral ratio required for minting new positions
- **Liquidation Threshold**: Positions below 120% collateralization are eligible for liquidation
- **Protocol Fees**: 0.25% fee on minting operations directed to protocol treasury
- **Cooldown Period**: 144 blocks (~24 hours) for certain operations
- **Price Precision**: 6 decimal places for accurate price calculations

### Administrative Controls

- **Protocol Pause/Unpause**: Emergency circuit breaker functionality
- **Price Feed Management**: Authorized updaters can maintain oracle price data
- **Treasury Management**: Protocol fee collection and withdrawal capabilities

## Technical Specifications

| Parameter | Value | Description |
|-----------|-------|-------------|
| Blockchain | Stacks | Bitcoin L2 with smart contracts |
| Language | Clarity | Decidable smart contract language |
| Token Standard | SIP-010 Compatible | Fungible token standard |
| Min Collateral Ratio | 150% | Required for new positions |
| Liquidation Threshold | 120% | Below this ratio, positions can be liquidated |
| Protocol Fee | 0.25% | Fee on minting operations (25 basis points) |
| Max Basket Assets | 10 | Maximum assets per synthetic basket |
| Price Precision | 1,000,000 | 6 decimal places |
| Cooldown Period | 144 blocks | Approximately 24 hours |

### Token: PPP (Purchasing Power Preservation Token)

The PPP token is a fungible token representing a claim on the underlying collateral through synthetic basket exposure. It follows the SIP-010 fungible token standard and can be transferred between accounts.

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- [npm](https://www.npmjs.com/) or [yarn](https://yarnpkg.com/)

### Setup

1. Clone the repository:

```bash
git clone https://github.com/your-org/PurchaseProtocol.git
cd PurchaseProtocol
```

2. Install dependencies:

```bash
cd PurchaseProtocol_contract
npm install
```

3. Run tests:

```bash
clarinet test
```

4. Start local development console:

```bash
clarinet console
```

## Usage Examples

### Creating a Synthetic Basket

```clarity
;; Create a new basket
(contract-call? .PurchaseProtocol create-basket "Inflation-Hedge-Basket")

;; Add assets to the basket (weights must sum to 100)
(contract-call? .PurchaseProtocol add-basket-asset u1 "GOLD" u40 u1)
(contract-call? .PurchaseProtocol add-basket-asset u1 "SILVER" u30 u2)
(contract-call? .PurchaseProtocol add-basket-asset u1 "BTC" u30 u3)

;; Activate the basket (requires 100% total weight)
(contract-call? .PurchaseProtocol activate-basket u1)
```

### Minting PPP Tokens

```clarity
;; Mint PPP tokens with 200% collateralization
;; Depositing 200 STX to mint 100 PPP tokens
(contract-call? .PurchaseProtocol mint-ppp u1 u200000000 u100000000)
```

### Managing Positions

```clarity
;; Add more collateral to position
(contract-call? .PurchaseProtocol add-collateral u1 u50000000)

;; Burn PPP tokens to reduce position and reclaim collateral
(contract-call? .PurchaseProtocol burn-ppp u1 u25000000)

;; Transfer PPP tokens
(contract-call? .PurchaseProtocol transfer u10000000 tx-sender 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7 none)
```

### Liquidating Undercollateralized Positions

```clarity
;; Check if position is liquidatable
(contract-call? .PurchaseProtocol is-liquidatable u1)

;; Liquidate an undercollateralized position
(contract-call? .PurchaseProtocol liquidate-position u1)
```

### Reading Protocol State

```clarity
;; Get protocol statistics
(contract-call? .PurchaseProtocol get-protocol-stats)

;; Get basket information
(contract-call? .PurchaseProtocol get-basket u1)

;; Get position details
(contract-call? .PurchaseProtocol get-position u1)

;; Get position collateral ratio
(contract-call? .PurchaseProtocol get-position-collateral-ratio u1)

;; Get user's PPP token balance
(contract-call? .PurchaseProtocol get-balance tx-sender)
```

## Contract Functions

### Administrative Functions

| Function | Access | Description |
|----------|--------|-------------|
| `set-protocol-paused` | Owner | Pause or unpause the protocol |
| `authorize-price-updater` | Owner | Grant or revoke price update privileges |
| `update-price-feed` | Owner/Authorized | Update asset price data |
| `withdraw-treasury` | Owner | Withdraw accumulated protocol fees |

### Basket Management Functions

| Function | Access | Description |
|----------|--------|-------------|
| `create-basket` | Public | Create a new synthetic basket |
| `add-basket-asset` | Creator | Add an asset to a basket with weight and price feed |
| `activate-basket` | Creator | Activate a basket (requires 100% weight allocation) |
| `deactivate-basket` | Owner/Creator | Deactivate a basket |

### Position Management Functions

| Function | Access | Description |
|----------|--------|-------------|
| `mint-ppp` | Public | Mint PPP tokens by depositing collateral |
| `add-collateral` | Position Owner | Add collateral to an existing position |
| `burn-ppp` | Position Owner | Burn PPP tokens to reclaim collateral |
| `liquidate-position` | Public | Liquidate an undercollateralized position |

### Token Functions

| Function | Access | Description |
|----------|--------|-------------|
| `transfer` | Token Holder | Transfer PPP tokens to another address |

### Read-Only Functions

| Function | Description |
|----------|-------------|
| `get-basket` | Get basket information by ID |
| `get-basket-asset` | Get specific asset details within a basket |
| `get-basket-asset-count` | Get number of assets in a basket |
| `get-basket-price` | Calculate basket price based on weighted assets |
| `get-position` | Get position details by ID |
| `get-position-collateral-ratio` | Calculate current collateral ratio |
| `get-user-position-count` | Get number of positions for a user |
| `get-user-position-at` | Get user position by index |
| `get-price-feed` | Get price feed data by ID |
| `get-protocol-stats` | Get overall protocol statistics |
| `get-total-supply` | Get total PPP token supply |
| `get-balance` | Get PPP token balance for an account |
| `get-owner` | Get contract owner address |
| `is-price-updater` | Check if address is authorized price updater |
| `is-liquidatable` | Check if position can be liquidated |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-INVALID-AMOUNT | Invalid amount specified |
| u102 | ERR-INSUFFICIENT-BALANCE | Insufficient token or STX balance |
| u103 | ERR-BASKET-NOT-FOUND | Specified basket does not exist |
| u104 | ERR-BASKET-ALREADY-EXISTS | Basket configuration conflict |
| u105 | ERR-INVALID-WEIGHT | Invalid asset weight (must be 1-100) |
| u106 | ERR-BASKET-INACTIVE | Basket is not active |
| u107 | ERR-INSUFFICIENT-COLLATERAL | Collateral ratio below minimum |
| u108 | ERR-POSITION-NOT-FOUND | Specified position does not exist |
| u109 | ERR-COOLDOWN-NOT-MET | Cooldown period not elapsed |
| u110 | ERR-INVALID-PRICE | Invalid price value (must be > 0) |

## Deployment Guide

### Testnet Deployment

1. Configure your wallet in `settings/Devnet.toml`:

```toml
[accounts.deployer]
mnemonic = "your-testnet-mnemonic-here"
```

2. Deploy to testnet:

```bash
clarinet deployments apply -p deployments/default.testnet-plan.yaml
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Generate deployment plan:

```bash
clarinet deployments generate --mainnet
```

3. Review and apply deployment:

```bash
clarinet deployments apply -p deployments/default.mainnet-plan.yaml
```

### Post-Deployment Setup

1. Set up initial price feeds:

```clarity
(contract-call? .PurchaseProtocol update-price-feed u1 "GOLD" u1950000000)
(contract-call? .PurchaseProtocol update-price-feed u2 "SILVER" u24000000)
(contract-call? .PurchaseProtocol update-price-feed u3 "BTC" u45000000000)
```

2. Authorize trusted price updaters:

```clarity
(contract-call? .PurchaseProtocol authorize-price-updater 'SP2ORACLE... true)
```

3. Create initial baskets for users

## Security Notes

### Audit Status

This contract has not been audited. Use at your own risk. A professional security audit is recommended before mainnet deployment with significant value.

### Known Considerations

1. **Oracle Dependency**: The protocol relies on price feeds that must be updated by authorized updaters. Stale or manipulated price data could affect liquidations and collateral calculations.

2. **Collateralization Risk**: Users must monitor their positions to maintain adequate collateralization. Market volatility could trigger liquidations.

3. **Contract Owner Privileges**: The contract owner has significant control including:
   - Pausing the protocol
   - Authorizing price updaters
   - Withdrawing treasury funds
   - Deactivating baskets

4. **Liquidation Mechanics**: Liquidators receive the full collateral of undercollateralized positions. Position owners may lose their entire collateral if liquidated.

5. **No Upgrade Mechanism**: Clarity contracts are immutable once deployed. Any bugs or required changes would necessitate deploying a new contract and migrating state.

### Best Practices for Users

- Maintain collateral ratios well above the 150% minimum (200%+ recommended)
- Monitor positions regularly, especially during market volatility
- Understand the liquidation threshold (120%) and maintain adequate buffer
- Verify basket compositions and price feed reliability before minting
- Start with small positions to understand protocol mechanics

### Best Practices for Operators

- Implement redundant price feed sources
- Set up monitoring for undercollateralized positions
- Maintain a security incident response plan
- Consider implementing a time-lock for administrative actions
- Regularly review authorized price updaters

## License

This project is licensed under the MIT License. See the LICENSE file for details.

---

Built on Stacks | Powered by Clarity
