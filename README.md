# Git Commit Message Degradation Tracker

## Overview

The Git Commit Message Degradation Tracker is a blockchain-based system that chronicles the evolution of developer commit messages from semantic, well-structured commits to the inevitable "fix stuff" phase. This smart contract platform provides transparency and accountability for commit message quality degradation patterns.

## Description

Chronicles evolution from semantic commits to 'fix stuff'. This project uses Clarity smart contracts on the Stacks blockchain to permanently record and analyze the quality degradation of git commit messages over time.

## Smart Contracts

### 1. wip-commit-permanence-analyzer

Measures how many 'WIP' (Work In Progress) commits make it to the main branch. This contract tracks:
- Total WIP commits per repository
- WIP commits that survive to production
- Developer patterns and trends
- Repository-level statistics

**Key Features:**
- Record WIP commit occurrences
- Track merge-to-main events
- Calculate permanence rates
- Generate developer accountability scores

### 2. 3am-commit-coherence-scorer

Rates late-night message quality on a gibberish scale. This contract analyzes:
- Commit timestamp analysis
- Message coherence scoring
- Late-night pattern detection
- Quality degradation metrics

**Key Features:**
- Timestamp-based commit tracking
- Coherence scoring algorithm (0-100 scale)
- Developer fatigue correlation
- Historical trend analysis

## Architecture

```
Git-Commit-Message-Degradation-Tracker/
├── contracts/
│   ├── wip-commit-permanence-analyzer.clar
│   └── 3am-commit-coherence-scorer.clar
├── tests/
│   ├── wip-commit-permanence-analyzer.test.ts
│   └── 3am-commit-coherence-scorer.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Technology Stack

- **Blockchain:** Stacks Blockchain
- **Smart Contract Language:** Clarity
- **Development Framework:** Clarinet
- **Testing:** Vitest + TypeScript

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) - Clarity smart contract development tool
- Node.js (v16 or higher)
- Git

### Setup

```bash
# Clone the repository
git clone https://github.com/bawamusa5337-hash/Git-Commit-Message-Degradation-Tracker.git

# Navigate to project directory
cd Git-Commit-Message-Degradation-Tracker

# Install dependencies
npm install
```

## Usage

### Check Contract Syntax

```bash
clarinet check
```

### Run Tests

```bash
npm test
```

### Console Testing

```bash
clarinet console
```

### Deploy Contracts

```bash
# Devnet deployment
clarinet deploy --devnet

# Testnet deployment
clarinet deploy --testnet
```

## Contract Functions

### WIP Commit Permanence Analyzer

- `record-wip-commit`: Record a WIP commit occurrence
- `mark-merged-to-main`: Mark a WIP commit as merged to main
- `get-wip-stats`: Retrieve statistics for a repository
- `get-developer-wip-score`: Get developer's WIP permanence score
- `calculate-permanence-rate`: Calculate the percentage of WIP commits that made it to main

### 3AM Commit Coherence Scorer

- `record-commit`: Record a commit with timestamp and message
- `calculate-coherence-score`: Analyze message coherence (0-100)
- `get-late-night-stats`: Get statistics for commits after midnight
- `get-developer-coherence-average`: Get developer's average coherence score
- `flag-gibberish-commit`: Flag commits below coherence threshold

## Data Structures

### WIP Commit Record
```clarity
{
  repo-id: (string-ascii 256),
  commit-hash: (string-ascii 40),
  developer: principal,
  timestamp: uint,
  merged-to-main: bool
}
```

### Coherence Score Record
```clarity
{
  commit-hash: (string-ascii 40),
  timestamp: uint,
  hour: uint,
  coherence-score: uint,
  developer: principal,
  message-length: uint
}
```

## Development

### Running Local Development Environment

```bash
# Start Clarinet console
clarinet console

# In console, call contract functions
(contract-call? .wip-commit-permanence-analyzer record-wip-commit "repo-1" "abc123" tx-sender)
```

### Testing

All contracts include comprehensive test suites:

```bash
# Run all tests
npm test

# Run specific test file
npm test wip-commit-permanence-analyzer.test.ts
```

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

MIT License

## Acknowledgments

- Built with Clarinet by Hiro Systems
- Deployed on Stacks Blockchain
- Inspired by real developer commit message patterns

## Contact

**Developer:** bawamusa5337-hash
**GitHub:** https://github.com/bawamusa5337-hash

---

*Remember: Good commit messages are a sign of a healthy codebase. Track your degradation before it's too late!*
