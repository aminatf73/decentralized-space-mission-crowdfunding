# Decentralized Space Mission Crowdfunding

A blockchain-based platform that enables transparent and decentralized crowdfunding for space exploration missions using smart contracts on the Stacks blockchain.

## Overview

This project creates a decentralized ecosystem where space enthusiasts, researchers, and organizations can crowdfund space missions through transparent smart contracts. The platform ensures accountability, milestone tracking, and fair distribution of funds based on mission progress.

## Features

### 🚀 Mission Funding
- Create crowdfunding campaigns for space missions
- Set funding goals and deadlines
- Transparent fund collection and management
- Refund mechanisms for failed missions

### 📊 Milestone Tracking
- Define mission milestones and deliverables  
- Track progress through verifiable checkpoints
- Release funds based on milestone completion
- Community verification of achievements

### 🔒 Smart Contract Security
- Immutable funding rules and conditions
- Automated fund release based on milestones
- Transparent transaction history
- Built-in dispute resolution mechanisms

## Architecture

The project consists of two main smart contracts:

- **`milestone-tracker`**: Manages mission milestones, progress tracking, and verification
- **`mission-fund`**: Handles crowdfunding, fund collection, and automated disbursements

## Directory Structure

```
decentralized-space-mission-crowdfunding/
├── contracts/                  # Smart contracts
│   ├── milestone-tracker.clar  # Milestone tracking contract
│   └── mission-fund.clar       # Mission funding contract
├── tests/                      # Contract tests
├── settings/                   # Network configurations
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml              # Project configuration
├── package.json               # Node.js dependencies
└── README.md                  # This file
```

## Quick Start

### Prerequisites

- [Clarinet](https://docs.hiro.so/clarinet) - Stacks smart contract development tool
- [Node.js](https://nodejs.org/) - For running tests and utilities

### Installation

1. Clone the repository:
```bash
git clone https://github.com/aminatf73/decentralized-space-mission-crowdfunding.git
cd decentralized-space-mission-crowdfunding
```

2. Install dependencies:
```bash
npm install
```

### Development

#### Check Contract Syntax
```bash
clarinet check
```

#### Run Tests
```bash
clarinet test
```

#### Deploy to Devnet
```bash
clarinet integrate
```

### Smart Contract Functions

#### Mission Fund Contract
- `create-mission(title, goal, deadline)` - Create new funding campaign
- `contribute(mission-id, amount)` - Contribute to a mission
- `withdraw-funds(mission-id)` - Withdraw funds after milestone completion
- `request-refund(mission-id)` - Request refund for failed missions

#### Milestone Tracker Contract
- `add-milestone(mission-id, description, target-date)` - Add mission milestone
- `complete-milestone(mission-id, milestone-id)` - Mark milestone as complete
- `verify-milestone(mission-id, milestone-id)` - Community verification
- `get-mission-progress(mission-id)` - Check current progress

## Usage Examples

### Creating a Space Mission

```clarity
;; Create a Mars rover mission with $1M funding goal
(contract-call? .mission-fund create-mission 
  "Mars Exploration Rover 2025" 
  u1000000000000 
  u8640000)  ;; 100 days from now
```

### Contributing to a Mission

```clarity
;; Contribute 1000 STX to mission #1
(contract-call? .mission-fund contribute u1 u1000000000)
```

### Tracking Milestones

```clarity
;; Add a milestone for rover landing
(contract-call? .milestone-tracker add-milestone 
  u1 
  "Successful Mars landing and initial communication" 
  u4320000)  ;; 50 days from now
```

## Testing

Run the test suite to verify contract functionality:

```bash
clarinet test
```

Individual test files are located in the `tests/` directory and cover:
- Mission creation and funding flows
- Milestone tracking and verification
- Edge cases and error conditions
- Security and access controls

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

### Development Guidelines

- Follow existing code style and conventions
- Add tests for new features
- Update documentation as needed
- Ensure all tests pass before submitting

## Security Considerations

- All funds are held in smart contracts with predefined rules
- Milestone verification requires community consensus
- Emergency pause functionality for critical issues
- Regular security audits recommended for mainnet deployment

## License

This project is open source and available under the [MIT License](LICENSE).

## Roadmap

- [ ] Enhanced milestone verification system
- [ ] Integration with space agency APIs
- [ ] Mobile app for easy contributions
- [ ] DAO governance for platform decisions
- [ ] Multi-token support (Bitcoin, other assets)

## Support

For questions, issues, or contributions, please:
- Open an issue on GitHub
- Join our community discussions
- Refer to the [Clarinet documentation](https://docs.hiro.so/clarinet)

---

*Empowering the future of space exploration through decentralized funding.* 🚀
