# CommunityVault 

A decentralized peer-to-peer microloan platform built on the Stacks blockchain, enabling Bitcoin-backed lending with smart contract security.

## Overview

CommunityVault connects borrowers and lenders directly through transparent, trustless smart contracts. Borrowers can request loans by providing STX collateral, while lenders can fund these requests and earn interest. The platform uses over-collateralization to protect lenders and automated liquidation for defaulted loans.

## Features

- **Collateralized Loans**: Borrowers provide 150% collateral in STX to secure loans
- **Peer-to-Peer Lending**: Direct connection between borrowers and lenders
- **Transparent Interest Rates**: Borrowers set their own interest rates
- **Automated Default Handling**: Smart contracts automatically handle loan defaults
- **User Reputation System**: Track successful repayments and defaults
- **Low Platform Fees**: Only 2.5% fee on successful loans

## How It Works

### For Borrowers

1. **Create Loan Request**: Specify loan amount, interest rate, and duration
2. **Provide Collateral**: Deposit 150% of loan value in STX as collateral
3. **Wait for Funding**: Lenders review and fund your request
4. **Repay Loan**: Repay principal + interest before the deadline
5. **Reclaim Collateral**: Get your collateral back upon successful repayment

### For Lenders

1. **Browse Loan Requests**: View available loan requests with terms
2. **Fund a Loan**: Transfer loan amount to fund a borrower
3. **Earn Interest**: Receive principal + interest when borrower repays
4. **Claim Collateral**: If borrower defaults, claim the collateral

## Smart Contract Functions

### Read-Only Functions

- `get-loan(loan-id)` - Get loan details by ID
- `get-user-stats(user)` - Get user's lending/borrowing statistics
- `calculate-collateral-required(amount)` - Calculate required collateral for loan amount
- `calculate-repayment-amount(loan-id)` - Calculate total repayment including interest and fees
- `is-loan-defaulted(loan-id)` - Check if a loan has defaulted

### Public Functions

#### Borrower Functions
- `create-loan-request(amount, interest-rate, duration)` - Create a new loan request
- `repay-loan(loan-id)` - Repay an active loan
- `cancel-loan-request(loan-id)` - Cancel an unfunded loan request

#### Lender Functions
- `fund-loan(loan-id)` - Fund a loan request
- `claim-defaulted-collateral(loan-id)` - Claim collateral from defaulted loan

#### Admin Functions
- `set-platform-fee(new-fee)` - Update platform fee (owner only)
- `set-collateral-ratio(new-ratio)` - Update collateral ratio (owner only)

## Contract Parameters

- **Collateral Ratio**: 150% (15000 basis points)
- **Platform Fee**: 2.5% (250 basis points)
- **Default Period**: ~30 days (4320 blocks)

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Stacks wallet (Hiro Wallet or Xverse)

### Installation

```bash
# Clone the repository
git clone https://github.com/porsh792/Community-Vault.git
cd communityvault

# Install dependencies
clarinet integrate

# Run tests
clarinet test

# Check contract
clarinet check
```

### Deployment

```bash
# Deploy to testnet
clarinet deploy --testnet

# Deploy to mainnet
clarinet deploy --mainnet
```


## Example Usage

### Create a Loan Request

```clarity
;; Request 1000 STX loan with 10% interest for ~7 days
(contract-call? .communityvault create-loan-request u1000000000 u1000 u1008)
```

### Fund a Loan

```clarity
;; Fund loan with ID 1
(contract-call? .communityvault fund-loan u1)
```

### Repay a Loan

```clarity
;; Repay loan with ID 1
(contract-call? .communityvault repay-loan u1)
```

## Security Considerations

- All loans require 150% collateralization to protect lenders
- Smart contracts are immutable once deployed
- Platform fees are minimal (2.5%) and transparent
- Default handling is automated and fair to both parties
- Collateral is held in the contract, not by any individual

## Roadmap

- [ ] Multi-collateral support (BTC via sBTC)
- [ ] Reputation-based interest rates
- [ ] Installment payment options
- [ ] Insurance pool for lender protection
- [ ] Mobile app interface
- [ ] Integration with DeFi protocols for yield optimization