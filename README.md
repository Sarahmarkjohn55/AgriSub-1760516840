# AgriSub - Tokenized Agricultural Subsidy DAO 🌾

## Overview

AgriSub is a decentralized autonomous organization (DAO) built on Stacks blockchain that provides transparent and efficient agricultural subsidy distribution to farmers. The system tokenizes agricultural subsidies, enabling democratic governance, transparent fund allocation, and automated payouts to registered farmers.

## Key Features

### 🗳️ Democratic Governance
- Token-based voting system for subsidy allocation decisions
- Proposal creation and voting mechanisms
- Transparent decision-making process
- Member-driven governance structure

### 👨‍🌾 Farmer Registry System
- Secure farmer registration and verification
- Land ownership and crop type tracking
- Subsidy eligibility management
- Payout history and transparency

### 💰 Treasury Management
- Automated fund distribution based on approved proposals
- Multi-signature treasury controls
- Real-time balance tracking
- Transparent financial operations

### 📊 Transparency Features
- Public proposal and voting records
- Real-time subsidy distribution tracking
- Farmer payout history
- Open financial reporting

## Smart Contracts

### 1. agri-subsidy-dao.clar
The main DAO contract that handles:
- Governance token management
- Proposal creation and voting
- Treasury operations
- Member management
- Voting power calculations

### 2. farmer-registry.clar
The farmer management contract that handles:
- Farmer registration and verification
- Land and crop information storage
- Subsidy distribution tracking
- Payout history management

## Architecture

```
AgriSub DAO
├── Governance Layer (agri-subsidy-dao.clar)
│   ├── Token Management
│   ├── Proposal System
│   ├── Voting Mechanisms
│   └── Treasury Controls
│
└── Farmer Layer (farmer-registry.clar)
    ├── Registration System
    ├── Verification Process
    ├── Payout Distribution
    └── History Tracking
```

## Use Cases

1. **Democratic Subsidy Allocation**: DAO members vote on which agricultural sectors or regions receive subsidies
2. **Transparent Distribution**: All farmers can see exactly how funds are distributed
3. **Automated Payouts**: Smart contracts automatically distribute approved subsidies
4. **Fraud Prevention**: On-chain verification reduces subsidy fraud
5. **Real-time Tracking**: Stakeholders can monitor fund flow in real-time

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet
- Basic understanding of Clarity smart contracts

### Installation

1. Clone the repository:
```bash
git clone https://github.com/your-org/AgriSub
cd AgriSub
```

2. Check contract syntax:
```bash
clarinet check
```

3. Run tests:
```bash
clarinet test
```

### Deployment

1. Deploy to devnet:
```bash
clarinet deploy --devnet
```

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

## Contract Functions

### agri-subsidy-dao.clar
- `initialize-dao`: Set up the DAO with initial parameters
- `create-proposal`: Create new subsidy allocation proposals
- `vote-on-proposal`: Cast votes on active proposals
- `execute-proposal`: Execute approved proposals
- `add-member`: Add new DAO members
- `deposit-funds`: Add funds to treasury

### farmer-registry.clar
- `register-farmer`: Register new farmers in the system
- `update-farmer-info`: Update farmer information
- `distribute-subsidy`: Distribute subsidies to eligible farmers
- `get-farmer-info`: Retrieve farmer details
- `get-payout-history`: View farmer's subsidy history

## Governance Process

1. **Proposal Creation**: DAO members create proposals for subsidy allocation
2. **Voting Period**: Members vote on proposals using governance tokens
3. **Execution**: Approved proposals are automatically executed
4. **Distribution**: Subsidies are distributed to registered farmers
5. **Reporting**: All activities are recorded on-chain for transparency

## Security Features

- Multi-signature treasury controls
- Time-locked proposal execution
- Farmer verification requirements
- Anti-fraud mechanisms
- Emergency pause functionality

## Testing

The project includes comprehensive tests for:
- DAO governance functions
- Farmer registration processes
- Subsidy distribution mechanisms
- Edge cases and error handling

Run tests with:
```bash
clarinet test
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Add tests for new functionality
5. Run `clarinet check` to validate syntax
6. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Contact

For questions, suggestions, or contributions, please reach out to the AgriSub development team.

---

Built with ❤️ for sustainable agriculture and transparent governance.