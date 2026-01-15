# DelegateGov

A proxy voting solution enabling remote shareholder participation in corporate decisions through tokenized voting rights and delegated voting mechanisms on the Stacks blockchain.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage](#usage)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

DelegateGov is a Clarity smart contract designed to facilitate corporate governance through blockchain-based voting. It provides a transparent, secure, and auditable system for shareholder voting, enabling participants to either vote directly or delegate their voting power to trusted representatives.

The contract implements a fungible token representing voting rights, allowing for proportional voting based on shareholding. This ensures that voting power accurately reflects ownership stakes while enabling flexible participation through delegation.

## Features

### Tokenized Voting Rights
- Fungible token (`voting-rights`) representing shareholder voting power
- Proportional voting weight based on token holdings
- Secure transfer of voting rights between registered shareholders

### Delegation System
- Delegate voting power to trusted representatives
- Revocable delegations at any time
- Automatic tracking of total delegated power per delegate
- Prevention of self-delegation and circular delegations

### Proposal Management
- Create proposals with title and description
- Configurable voting periods (default: ~10 days)
- Three voting options: For, Against, Abstain
- Automatic status tracking (Pending, Active, Passed, Rejected, Executed)

### Quorum and Governance
- Configurable quorum percentage (default: 50%)
- Automatic quorum calculation based on total voting rights supply
- Proposal finalization after voting period ends

### Shareholder Registry
- On-chain registration of shareholders
- Registration block height tracking
- Total shareholder count maintenance

## Technical Specifications

| Specification | Value |
|--------------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Default Voting Period | 1440 blocks (~10 days) |
| Default Quorum | 50% |
| Token Standard | Fungible Token (SIP-010 compatible) |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-PROPOSAL-NOT-FOUND | Specified proposal does not exist |
| u102 | ERR-PROPOSAL-NOT-ACTIVE | Proposal is not in active voting state |
| u103 | ERR-ALREADY-VOTED | Voter has already cast a vote on this proposal |
| u104 | ERR-NO-VOTING-POWER | Caller has no voting power |
| u105 | ERR-INVALID-DELEGATE | Delegate address is not a registered shareholder |
| u106 | ERR-SELF-DELEGATION | Cannot delegate votes to oneself |
| u107 | ERR-PROPOSAL-EXPIRED | Voting period has ended |
| u108 | ERR-INSUFFICIENT-BALANCE | Insufficient voting rights balance |
| u109 | ERR-INVALID-AMOUNT | Amount must be greater than zero |
| u110 | ERR-DELEGATION-EXISTS | Active delegation already exists |
| u111 | ERR-NO-DELEGATION | No active delegation found |

### Proposal Status Values

| Status | Value | Description |
|--------|-------|-------------|
| Pending | u0 | Proposal created but not yet active |
| Active | u1 | Voting is currently open |
| Passed | u2 | Proposal passed with quorum and majority |
| Rejected | u3 | Proposal failed to pass |
| Executed | u4 | Proposal has been executed |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Node.js](https://nodejs.org/) v16 or higher (for testing)
- [Stacks Wallet](https://www.hiro.so/wallet) (for deployment)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/DelegateGov.git
cd DelegateGov
```

2. Install dependencies:
```bash
cd DelegateGov_contract
npm install
```

3. Verify the setup:
```bash
clarinet check
```

### Running Tests

Execute the test suite using Vitest:

```bash
npm test
```

Or run tests with Clarinet:

```bash
clarinet test
```

## Usage

### Registering Shareholders

Only the contract owner can register shareholders and allocate initial voting rights:

```clarity
;; Register a shareholder with 1000 voting rights
(contract-call? .DelegateGov register-shareholder 'ST1SHAREHOLDER... u1000)
```

### Creating a Proposal

Any registered shareholder with voting power can create a proposal:

```clarity
;; Create a new proposal
(contract-call? .DelegateGov create-proposal
    "Quarterly Dividend Distribution"
    "Proposal to distribute Q4 dividends of 0.05 STX per share to all registered shareholders")
```

### Delegating Votes

Shareholders can delegate their voting power to a trusted representative:

```clarity
;; Delegate 500 voting rights to another shareholder
(contract-call? .DelegateGov delegate-votes 'ST1DELEGATE... u500)

;; Later, revoke the delegation
(contract-call? .DelegateGov revoke-delegation)
```

### Casting Votes

Vote on active proposals using vote choice codes (1=For, 2=Against, 3=Abstain):

```clarity
;; Vote FOR proposal #1
(contract-call? .DelegateGov cast-vote u1 u1)

;; Vote AGAINST proposal #1
(contract-call? .DelegateGov cast-vote u1 u2)

;; ABSTAIN on proposal #1
(contract-call? .DelegateGov cast-vote u1 u3)
```

### Finalizing Proposals

After the voting period ends, anyone can finalize the proposal:

```clarity
;; Finalize proposal #1
(contract-call? .DelegateGov finalize-proposal u1)
```

### Querying Contract State

```clarity
;; Get proposal details
(contract-call? .DelegateGov get-proposal u1)

;; Check voting power of an address
(contract-call? .DelegateGov get-voting-power 'ST1ADDRESS...)

;; Check if proposal has reached quorum
(contract-call? .DelegateGov has-quorum u1)

;; Get total voting rights in circulation
(contract-call? .DelegateGov get-total-voting-rights)
```

## Contract Functions

### Public Functions

#### Shareholder Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `register-shareholder` | `shareholder: principal`, `initial-shares: uint` | Register a new shareholder and mint initial voting rights (owner only) |
| `mint-voting-rights` | `recipient: principal`, `amount: uint` | Mint additional voting rights to existing shareholder (owner only) |
| `transfer-voting-rights` | `amount: uint`, `recipient: principal` | Transfer voting rights to another registered shareholder |

#### Delegation

| Function | Parameters | Description |
|----------|------------|-------------|
| `delegate-votes` | `delegate: principal`, `amount: uint` | Delegate specified amount of voting power to another shareholder |
| `revoke-delegation` | None | Revoke existing delegation and reclaim voting power |

#### Proposal Management

| Function | Parameters | Description |
|----------|------------|-------------|
| `create-proposal` | `title: string-ascii(100)`, `description: string-ascii(500)` | Create a new governance proposal |
| `cast-vote` | `proposal-id: uint`, `vote-choice: uint` | Cast a vote on an active proposal (1=For, 2=Against, 3=Abstain) |
| `finalize-proposal` | `proposal-id: uint` | Finalize a proposal after voting period ends |

#### Administration

| Function | Parameters | Description |
|----------|------------|-------------|
| `set-quorum-percentage` | `new-quorum: uint` | Update the quorum percentage requirement (owner only) |
| `set-voting-period` | `new-period: uint` | Update the voting period in blocks (owner only) |

### Read-Only Functions

| Function | Parameters | Returns | Description |
|----------|------------|---------|-------------|
| `get-proposal` | `proposal-id: uint` | Proposal data or none | Get full proposal details |
| `get-voter-record` | `proposal-id: uint`, `voter: principal` | Voter record or none | Get voting record for a specific voter on a proposal |
| `get-delegation` | `delegator: principal` | Delegation data or none | Get delegation info for an address |
| `get-delegate-power` | `delegate: principal` | Power data | Get total delegated power received by a delegate |
| `get-voting-power` | `voter: principal` | uint | Calculate total voting power (own + delegated - delegated away) |
| `is-shareholder` | `address: principal` | bool | Check if address is a registered shareholder |
| `get-voting-rights-balance` | `owner: principal` | uint | Get raw voting rights token balance |
| `get-total-voting-rights` | None | uint | Get total voting rights supply |
| `get-proposal-count` | None | uint | Get current number of proposals |
| `get-total-shareholders` | None | uint | Get total registered shareholder count |
| `get-quorum-percentage` | None | uint | Get current quorum percentage |
| `get-voting-period` | None | uint | Get current voting period in blocks |
| `has-quorum` | `proposal-id: uint` | bool | Check if proposal has reached quorum |
| `get-proposal-status` | `proposal-id: uint` | uint | Get proposal status code |

## Deployment Guide

### Local Development (Devnet)

1. Start the Clarinet console:
```bash
cd DelegateGov_contract
clarinet console
```

2. Deploy and interact with the contract in the REPL environment.

### Testnet Deployment

1. Configure your testnet settings in `settings/Testnet.toml`

2. Ensure you have testnet STX for deployment fees

3. Deploy using Clarinet:
```bash
clarinet deployments generate --testnet
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Generate deployment plan:
```bash
clarinet deployments generate --mainnet
```

3. Review the deployment plan carefully

4. Apply the deployment:
```bash
clarinet deployments apply --mainnet
```

### Post-Deployment Setup

After deploying the contract, the contract owner should:

1. Register initial shareholders with their voting allocations
2. Configure quorum percentage if different from default (50%)
3. Configure voting period if different from default (1440 blocks)
4. Verify contract state through read-only function calls

## Security Notes

### Access Control

- **Contract Owner**: The deploying address becomes the immutable contract owner with exclusive access to:
  - Registering new shareholders
  - Minting voting rights
  - Modifying quorum percentage
  - Adjusting voting period

### Voting Security

- **Single Vote Enforcement**: Each address can only vote once per proposal, preventing double-voting
- **Time-Bound Voting**: Votes can only be cast during the active voting period
- **Weighted Voting**: Vote weight is calculated at the time of voting, including delegated power

### Delegation Security

- **Self-Delegation Prevention**: Users cannot delegate to themselves
- **Single Delegation**: Only one active delegation per address is allowed
- **Revocable Delegations**: Delegators can revoke their delegation at any time
- **Shareholder Validation**: Delegates must be registered shareholders

### Best Practices

1. **Audit Before Deployment**: Have the contract audited by a reputable security firm before mainnet deployment
2. **Multi-Signature Ownership**: Consider using a multi-signature wallet as the contract owner for enhanced security
3. **Gradual Rollout**: Start with testnet deployment and thorough testing before mainnet launch
4. **Monitor Proposals**: Regularly monitor active proposals and vote participation
5. **Backup Keys**: Ensure contract owner keys are securely backed up

### Known Limitations

- Delegation is all-or-nothing for a single delegate; cannot split delegation across multiple delegates
- Once a vote is cast, it cannot be changed
- Voting power is calculated at vote time, not at proposal creation
- No built-in proposal execution mechanism; execution logic must be implemented separately

## License

This project is licensed under the MIT License. See the LICENSE file for details.

---

For questions, issues, or contributions, please open an issue or pull request on the project repository.
