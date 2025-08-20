# Multi-Sport Prediction Market Smart Contract

## Overview

The Multi-Sport Prediction Market is an advanced decentralized betting protocol smart contract built on the Stacks blockchain. This sophisticated platform enables multi-outcome sports betting with flexible payout mechanisms, providing a trustless and transparent environment for prediction markets.

## Features

### Core Functionality
- **Multi-outcome betting markets**: Support for up to 10 different outcomes per market
- **Flexible payout mechanisms**: Three different distribution types available
- **Automated prize pool management**: Secure handling of all stakes and payouts
- **Deadline-based betting**: Time-limited betting windows for each market
- **Multiple winner support**: Up to 5 winning outcomes per market

### Payout Distribution Types
1. **Winner-Take-All**: Equal distribution of total pool among all winners
2. **Proportional-Share**: Participants receive their original stake plus proportional bonus
3. **Fixed-Odds**: Predetermined multipliers determine payout amounts

## Smart Contract Architecture

### Constants
- Minimum bet threshold: 1 STX
- Maximum outcomes per market: 10
- Maximum winning selections: 5

### Data Structures
- **Prediction Markets Map**: Stores market information including creator, outcomes, prize pool, and status
- **Bettor Positions Map**: Tracks individual betting positions and stake amounts

### Key Functions

#### Market Creation
```clarity
(create-prediction-market event-title possible-outcomes betting-deadline payout-type odds-multipliers)
```
Creates a new prediction market with specified parameters.

#### Betting
```clarity
(place-wager market-id selected-outcome stake-amount)
```
Places a bet on a specific outcome in an active market.

#### Market Management
```clarity
(close-prediction-market market-id)
(cancel-prediction-market market-id)
(declare-market-winners market-id winning-outcome-indices)
```
Administrative functions for market lifecycle management.

#### Payout
```clarity
(claim-winnings market-id)
```
Allows winning participants to claim their rewards.

## Usage Instructions

### Creating a Market
1. Call `create-prediction-market` with:
   - Event title (max 256 characters)
   - List of possible outcomes (2-10 options)
   - Betting deadline (block height)
   - Payout type ("winner-take-all", "proportional-share", or "fixed-odds")
   - Odds multipliers (required for fixed-odds markets)

### Placing Bets
1. Ensure the market is active and before deadline
2. Call `place-wager` with market ID, outcome selection, and stake amount
3. STX tokens will be transferred to the contract

### Claiming Winnings
1. Wait for market resolution by contract owner
2. Call `claim-winnings` if you selected a winning outcome
3. Winnings will be automatically transferred to your wallet

## Access Control

### Market Creator Rights
- Close markets after deadline
- Cancel markets before deadline (triggers refunds)

### Contract Owner Rights
- Declare winning outcomes
- Close any market after deadline

### Participant Rights
- Place bets on active markets
- Claim winnings on resolved markets
- Receive refunds on cancelled markets

## Error Codes

### Access Control (100-199)
- 100: Unauthorized access
- 104: Insufficient funds
- 118: Payout failed

### Market Lifecycle (100-199)
- 101: Market already exists
- 102: Market not found
- 103: Market closed
- 105: Market already resolved
- 106: Cannot close active market
- 107: Cannot cancel expired market
- 113: Market past deadline
- 119: Refund already processed

### Input Validation (100-199)
- 108: Invalid outcome count
- 109: Invalid deadline
- 110: Invalid payout type
- 111: Missing odds data
- 112: Invalid outcome selection
- 114: No winners declared
- 115: Too many winners
- 116: Invalid winner declaration
- 117: Not a winning outcome
- 120: Empty description
- 121: Invalid wager amount

## Read-Only Functions

### Market Information
- `fetch-market-details`: Get complete market information
- `fetch-bettor-position`: Get specific bettor's position
- `get-market-statistics`: Get market statistics and status

### System Information
- `get-upcoming-market-id`: Next available market ID
- `list-supported-payout-mechanisms`: Available payout types
- `get-contract-metadata`: Contract version and statistics

### Calculations
- `calculate-potential-winnings`: Estimate potential payout for a bettor

## Security Features

- **Input validation**: Comprehensive validation of all parameters
- **Access control**: Role-based permissions for different operations
- **Deadline enforcement**: Automatic prevention of late bets
- **Duplicate prevention**: Protection against double claims and refunds
- **Secure transfers**: All STX transfers handled through contract custody