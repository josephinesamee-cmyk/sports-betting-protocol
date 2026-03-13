## Core Functionality

### Match Management
- Oracle-based match result verification
- Pre-match betting windows with locked odds
- Support for multiple outcome types (win/loss/draw)
- Automated settlement after result confirmation

### Betting Mechanics
- Direct wager placement with STX tokens
- Dynamic pool allocation per match
- Proportional reward calculation based on stake
- Minimum bet requirements to prevent spam

### Proof-of-Play Rewards
- Participation bonuses for consistent bettors
- Loyalty multipliers for active users
- Achievement-based reward tiers
- Automated distribution on bet settlement

### Security Features
- Time-locked betting periods
- Oracle authorization for result submission
- Emergency pause mechanism
- Protected fund withdrawal

## Technical Architecture

The protocol consists of a single smart contract managing:
- Match registry and lifecycle
- Betting pool management
- User position tracking
- Reward calculation and distribution
- Oracle integration for results

## Contract Functions

### Public Functions
- `create-match`: Initialize new betting opportunity
- `place-bet`: Submit wager on match outcome
- `submit-result`: Oracle reports final outcome
- `claim-winnings`: Withdraw successful bet rewards
- `claim-participation-reward`: Collect loyalty bonuses

### Read-Only Functions
- `get-match-info`: Retrieve match details
- `get-bet-info`: Check user's wager position
- `calculate-potential-payout`: Preview winning amount
- `get-user-stats`: View betting history and rewards

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing

### Installation
```bash
clarinet check
clarinet test
```

### Deployment
```bash
clarinet integrate
```

## Usage Example

```clarity
;; Create a match
(contract-call? .sports-betting-protocol create-match 
  "Lakers vs Warriors" 
  u1000000 
  u2000000)

;; Place a bet
(contract-call? .sports-betting-protocol place-bet 
  u1 
  u0 
  u50000000)

;; Claim winnings
(contract-call? .sports-betting-protocol claim-winnings u1)
```

## Configuration

- Minimum bet: 1 STX
- Platform fee: 2%
- Participation reward rate: 0.5% of stake
- Oracle confirmation required for settlement

## Development

Built with Clarity language and tested using Clarinet framework.

## License

MIT
