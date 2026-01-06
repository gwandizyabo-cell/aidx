
## Overview

AidX is a transparent, blockchain-based donation platform designed to provide direct financial assistance to verified refugees. The system ensures accountability through verification mechanisms, transparent fund tracking, and direct wallet-to-wallet transfers that eliminate intermediaries and reduce overhead costs.

## Problem Statement

Traditional refugee aid systems suffer from:
- High administrative overhead reducing funds reaching beneficiaries
- Lack of transparency in fund distribution
- Delayed processing times
- Limited donor trust due to opaque tracking
- Centralized control vulnerable to corruption

## Solution

AidX leverages blockchain technology to create a trustless donation system where:
- Verified refugees receive funds directly to their digital wallets
- Donors can track their contributions in real-time
- Smart contracts automate distribution based on verification status
- All transactions are immutably recorded on-chain
- Emergency aid can be released rapidly without bureaucratic delays

## Features

### Core Functionality
- **Refugee Registration**: Verified refugees register with unique identifiers
- **Verification System**: Multi-tier verification process ensuring legitimacy
- **Direct Donations**: Donors contribute directly to individual refugees or aid pools
- **Transparent Tracking**: Every donation and withdrawal is recorded on-chain
- **Emergency Disbursement**: Rapid release of funds during crises
- **Withdrawal Limits**: Configurable daily/monthly withdrawal caps to prevent abuse
- **Donation History**: Complete audit trail for donors and recipients
- **Pool Distribution**: Community funds distributed fairly among verified refugees

### Security Features
- Verification requirements before fund access
- Withdrawal rate limiting
- Emergency pause functionality for administrators
- Status-based access control
- Immutable transaction records

## Architecture

### Contract Structure
- Refugee profiles with verification status
- Donation tracking per refugee and donor
- Pooled community funds for general distribution
- Withdrawal history and limits
- Administrative controls

### Data Models
- **Refugee Profile**: ID, wallet address, verification status, total received, withdrawal tracking
- **Donation Record**: Donor address, recipient, amount, timestamp
- **Withdrawal History**: Amount, timestamp, remaining daily limit
- **Pool Balance**: Community funds available for distribution

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Stacks wallet for testing
- Node.js and npm

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd aidx

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
clarinet test
```

### Usage

#### Register as a Refugee
```clarity
(contract-call? .aidx-core register-refugee u12345)
```

#### Donate to Specific Refugee
```clarity
(contract-call? .aidx-core donate-to-refugee u12345 u1000000)
```

#### Donate to Community Pool
```clarity
(contract-call? .aidx-core donate-to-pool u5000000)
```

#### Withdraw Funds (Verified Refugees Only)
```clarity
(contract-call? .aidx-core withdraw-funds u500000)
```

## Configuration

Edit `Clarinet.toml` to adjust:
- Contract deployment addresses
- Network settings (mainnet/testnet/devnet)
- Testing parameters

## Testing

The project includes comprehensive test coverage:

```bash
# Syntax check
clarinet check

# Run all tests
clarinet test

# Run in console for interactive testing
clarinet console
```

## Security Considerations

- Only verified refugees can withdraw funds
- Daily withdrawal limits prevent rapid fund depletion
- Administrative functions restricted to contract owner
- Emergency pause capability for security incidents
- All state changes emit events for monitoring

## Roadmap

- [ ] Multi-signature verification for large withdrawals
- [ ] Integration with identity verification services
- [ ] Mobile wallet application
- [ ] Recurring donation scheduling
- [ ] Multi-currency support
- [ ] Reporting and analytics dashboard

## Contributing

Contributions are welcome. Please ensure:
- Code follows Clarity best practices
- All tests pass before submitting PRs
- Documentation is updated for new features

## License

MIT License - see LICENSE file for details

## Contact

For questions, issues, or verification requests, please open an issue on GitHub.

## Acknowledgments

Built on Stacks blockchain to provide transparent, immutable aid distribution for those who need it most.
