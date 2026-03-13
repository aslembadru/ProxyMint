# ProxyMint

**Version:** 1.0.0

ProxyMint is a blockchain-native system for shareholder proposal submission and board-nominee endorsement, built on the Stacks blockchain using the Clarity smart contract language. It enables shareholders to submit proposals, nominate board candidates, and endorse nominees through on-chain voting with stake-weighted governance.

---

## Table of Contents

- [Features](#features)
- [Architecture Overview](#architecture-overview)
- [Contract Functions](#contract-functions)
  - [Shareholder Management](#shareholder-management)
  - [Proposal Management](#proposal-management)
  - [Nominee Management](#nominee-management)
  - [Read-Only Functions](#read-only-functions)
- [Error Codes](#error-codes)
- [Installation](#installation)
- [Testing](#testing)
- [Deployment](#deployment)
- [Usage Examples](#usage-examples)
- [Security Considerations](#security-considerations)
- [License](#license)

---

## Features

- **Shareholder Registry** -- On-chain registry mapping principals to share counts, managed by the contract owner.
- **Stake-Weighted Voting** -- Votes on proposals are weighted by the number of shares a shareholder holds, ensuring proportional influence.
- **Proposal Lifecycle** -- Shareholders can submit proposals, vote for or against them, and close them with automatic quorum and majority evaluation.
- **Board Nominee Endorsement** -- Shareholders can nominate board candidates and endorse nominees with stake-weighted support.
- **Configurable Quorum** -- The contract owner can adjust the quorum threshold (1-100%) required for proposal approval.
- **Double-Vote Prevention** -- The contract enforces that each shareholder can only vote once per proposal and endorse once per nominee.

---

## Architecture Overview

ProxyMint uses the following on-chain data structures:

| Data Structure | Type | Purpose |
|---|---|---|
| `shareholders` | Map (principal -> uint) | Tracks registered shareholders and their share counts |
| `proposals` | Map (uint -> record) | Stores proposal details, vote tallies, and status |
| `proposal-votes` | Map (proposal-id, voter -> bool) | Tracks whether a shareholder has voted on a given proposal |
| `nominees` | Map (uint -> record) | Stores nominee details and endorsement counts |
| `nominee-endorsements` | Map (nominee-id, endorser -> bool) | Tracks whether a shareholder has endorsed a given nominee |

### Proposal Statuses

| Status | Value | Description |
|---|---|---|
| `STATUS-ACTIVE` | `u1` | Proposal is open for voting |
| `STATUS-CLOSED` | `u2` | Reserved status code |
| `STATUS-APPROVED` | `u3` | Proposal passed quorum and majority |
| `STATUS-REJECTED` | `u4` | Proposal failed quorum or majority |

---

## Contract Functions

### Shareholder Management

These functions are restricted to the contract owner.

#### `register-shareholder`

```
(define-public (register-shareholder (who principal) (shares uint)) => (response bool uint))
```

Registers a new shareholder with a specified number of shares. Fails if the principal is already registered or if shares is zero.

| Parameter | Type | Description |
|---|---|---|
| `who` | `principal` | The address to register as a shareholder |
| `shares` | `uint` | The number of shares to assign |

#### `update-shares`

```
(define-public (update-shares (who principal) (new-shares uint)) => (response bool uint))
```

Updates the share count of an existing shareholder. Automatically adjusts the global `total-shares` counter.

| Parameter | Type | Description |
|---|---|---|
| `who` | `principal` | The shareholder address to update |
| `new-shares` | `uint` | The new share count (must be greater than zero) |

#### `remove-shareholder`

```
(define-public (remove-shareholder (who principal)) => (response bool uint))
```

Removes a shareholder from the registry and decrements the global `total-shares` counter by their share count.

| Parameter | Type | Description |
|---|---|---|
| `who` | `principal` | The shareholder address to remove |

#### `set-quorum-threshold`

```
(define-public (set-quorum-threshold (new-threshold uint)) => (response bool uint))
```

Sets the quorum threshold percentage required for proposal approval. Must be between 1 and 100 inclusive.

| Parameter | Type | Description |
|---|---|---|
| `new-threshold` | `uint` | The new quorum percentage (1-100) |

---

### Proposal Management

#### `submit-proposal`

```
(define-public (submit-proposal (title (string-ascii 80)) (description (string-ascii 256))) => (response uint uint))
```

Submits a new shareholder proposal. Only registered shareholders may submit proposals. Returns the new proposal ID.

| Parameter | Type | Description |
|---|---|---|
| `title` | `string-ascii 80` | The proposal title |
| `description` | `string-ascii 256` | The proposal description |

#### `vote-on-proposal`

```
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool)) => (response bool uint))
```

Casts a stake-weighted vote on an active proposal. Each shareholder may vote only once per proposal. The vote weight equals the voter's share count.

| Parameter | Type | Description |
|---|---|---|
| `proposal-id` | `uint` | The ID of the proposal to vote on |
| `vote-for` | `bool` | `true` to vote in favor, `false` to vote against |

#### `close-proposal`

```
(define-public (close-proposal (proposal-id uint)) => (response uint uint))
```

Closes an active proposal and determines its outcome. Can only be called by the contract owner or the original proposer. A proposal is approved if both conditions are met:

1. **Quorum**: `(total-votes * 100) >= (total-shares * quorum-threshold)`
2. **Majority**: `votes-for > votes-against`

Returns the resulting status (`u3` for approved, `u4` for rejected).

| Parameter | Type | Description |
|---|---|---|
| `proposal-id` | `uint` | The ID of the proposal to close |

---

### Nominee Management

#### `nominate-candidate`

```
(define-public (nominate-candidate (name (string-ascii 80)) (candidate-address principal)) => (response uint uint))
```

Nominates a board candidate. Only registered shareholders may nominate candidates. Returns the new nominee ID.

| Parameter | Type | Description |
|---|---|---|
| `name` | `string-ascii 80` | The candidate's name |
| `candidate-address` | `principal` | The candidate's Stacks address |

#### `endorse-nominee`

```
(define-public (endorse-nominee (nominee-id uint)) => (response bool uint))
```

Endorses a board nominee with stake-weighted support. Each shareholder may endorse a given nominee only once. The endorsement weight equals the endorser's share count.

| Parameter | Type | Description |
|---|---|---|
| `nominee-id` | `uint` | The ID of the nominee to endorse |

---

### Read-Only Functions

| Function | Parameters | Returns | Description |
|---|---|---|---|
| `get-proposal` | `(proposal-id uint)` | `(optional {...})` | Returns full proposal details |
| `get-nominee` | `(nominee-id uint)` | `(optional {...})` | Returns full nominee details |
| `get-shares` | `(who principal)` | `(optional uint)` | Returns the share count for a principal |
| `get-total-shares` | -- | `uint` | Returns the total shares issued across all shareholders |
| `get-proposal-count` | -- | `uint` | Returns the current number of proposals submitted |
| `get-nominee-count` | -- | `uint` | Returns the current number of nominees |
| `get-quorum-threshold` | -- | `uint` | Returns the current quorum threshold percentage |
| `has-voted` | `(proposal-id uint, voter principal)` | `bool` | Checks if a shareholder has voted on a proposal |
| `has-endorsed` | `(nominee-id uint, endorser principal)` | `bool` | Checks if a shareholder has endorsed a nominee |
| `is-proposal-approved` | `(proposal-id uint)` | `bool` | Checks if a proposal has been approved |

---

## Error Codes

| Code | Constant | Description |
|---|---|---|
| `u100` | `ERR-NOT-AUTHORIZED` | Caller is not authorized to perform the action |
| `u101` | `ERR-ALREADY-REGISTERED` | Principal is already registered as a shareholder |
| `u102` | `ERR-NOT-SHAREHOLDER` | Principal is not a registered shareholder |
| `u103` | `ERR-PROPOSAL-NOT-FOUND` | No proposal exists with the given ID |
| `u104` | `ERR-NOMINEE-NOT-FOUND` | No nominee exists with the given ID |
| `u105` | `ERR-ALREADY-VOTED` | Shareholder has already voted on this proposal |
| `u106` | `ERR-PROPOSAL-CLOSED` | Proposal is not in active status |
| `u107` | `ERR-INVALID-AMOUNT` | Provided amount is out of the valid range |
| `u108` | `ERR-NOMINEE-ALREADY-EXISTS` | Nominee already exists (reserved) |
| `u109` | `ERR-ALREADY-ENDORSED` | Shareholder has already endorsed this nominee |
| `u110` | `ERR-PROPOSAL-ACTIVE` | Proposal is still active (reserved) |
| `u111` | `ERR-ZERO-SHARES` | Share count must be greater than zero |

---

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or later)
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (optional, for mainnet deployment)

### Setup

1. Install Clarinet if you have not already:

```bash
brew install clarinet
```

Or via cargo:

```bash
cargo install clarinet-cli
```

2. Create a new Clarinet project:

```bash
clarinet new proxymint
cd proxymint
```

3. Add the contract to the project:

```bash
cp proxy-mint.clar contracts/proxy-mint.clar
```

4. Register the contract in `Clarinet.toml` under the `[contracts]` section:

```toml
[contracts.proxy-mint]
path = "contracts/proxy-mint.clar"
clarity_version = 2
epoch = 2.5
```

5. Verify the contract syntax:

```bash
clarinet check
```

---

## Testing

### Run the Clarinet Console

Launch an interactive REPL session to test contract functions manually:

```bash
clarinet console
```

Example session:

```clarity
;; Register a shareholder with 1000 shares
(contract-call? .proxy-mint register-shareholder 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM u1000)

;; Submit a proposal as that shareholder (switch sender)
;; In console, use ::set_tx_sender to change the caller
::set_tx_sender ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
(contract-call? .proxy-mint submit-proposal "Increase dividends" "Proposal to increase annual dividends by 5 percent")

;; Vote in favor of proposal #1
(contract-call? .proxy-mint vote-on-proposal u1 true)

;; Check proposal details
(contract-call? .proxy-mint get-proposal u1)
```

### Unit Tests

Write unit tests in the `tests/` directory using Clarinet's testing framework with TypeScript/Vitest:

```bash
clarinet test
```

---

## Deployment

### Testnet Deployment

1. Configure your testnet account in `settings/Devnet.toml` or `settings/Testnet.toml` with a funded deployer address.

2. Generate a deployment plan:

```bash
clarinet deployments generate --testnet
```

3. Apply the deployment:

```bash
clarinet deployments apply --testnet
```

### Mainnet Deployment

1. Configure your mainnet deployer account in `settings/Mainnet.toml`.

2. Generate a mainnet deployment plan:

```bash
clarinet deployments generate --mainnet
```

3. Review the generated deployment plan carefully, then apply:

```bash
clarinet deployments apply --mainnet
```

After deployment, the deploying address becomes the `CONTRACT-OWNER` and is the only principal authorized to manage shareholders and configure the quorum threshold.

---

## Usage Examples

### Full Governance Workflow

1. **Contract owner registers shareholders:**
   - `register-shareholder(alice, u500)` -- Alice holds 500 shares
   - `register-shareholder(bob, u300)` -- Bob holds 300 shares
   - `register-shareholder(carol, u200)` -- Carol holds 200 shares

2. **Alice submits a proposal:**
   - `submit-proposal("Expand operations", "Open a new regional office")` -- Returns proposal ID `u1`

3. **Shareholders vote:**
   - Alice calls `vote-on-proposal(u1, true)` -- 500 shares in favor
   - Bob calls `vote-on-proposal(u1, true)` -- 300 shares in favor
   - Carol calls `vote-on-proposal(u1, false)` -- 200 shares against

4. **Close the proposal:**
   - Alice (as proposer) calls `close-proposal(u1)`
   - Total votes: 1000 / 1000 shares = 100% participation (quorum met at default 50%)
   - Votes for: 800 > Votes against: 200 (majority met)
   - Result: `STATUS-APPROVED (u3)`

### Board Nominee Workflow

1. **Bob nominates a candidate:**
   - `nominate-candidate("Jane Doe", 'ST_JANE_ADDRESS)` -- Returns nominee ID `u1`

2. **Shareholders endorse:**
   - Alice calls `endorse-nominee(u1)` -- Adds 500 endorsement weight
   - Carol calls `endorse-nominee(u1)` -- Adds 200 endorsement weight
   - Total endorsements: 700 out of 1000 total shares

3. **Query endorsement status:**
   - `get-nominee(u1)` -- Returns nominee record with `endorsements: u700`

---

## Security Considerations

- **Owner Privilege**: The contract owner (deployer) has exclusive authority to register/remove shareholders and adjust the quorum threshold. There is no mechanism to transfer ownership. Ensure the deploying wallet is secured appropriately.
- **Immutable Votes**: Once a vote is cast or an endorsement is made, it cannot be changed or revoked.
- **No Time-Based Expiry**: Proposals do not automatically expire. They remain active until explicitly closed by the owner or the proposer.
- **Share Updates After Voting**: If a shareholder's shares are updated after they have voted on a proposal, their previously cast vote retains the original weight. The updated share count only applies to future votes.
- **No Duplicate Nominee Check by Address**: The contract does not prevent the same candidate address from being nominated multiple times under different nominee IDs.

---

## License

This project is open source. See the repository for license details.