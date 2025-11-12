# Building Envelope Performance Note

## Overview

The Building Envelope Performance Note is a blockchain-based smart contract system designed to track and incentivize building envelope retrofits through outcome-based payments. This system ties payments to verified, normalized HVAC load reductions achieved after envelope upgrades, creating a transparent and verifiable mechanism for energy efficiency financing.

## Project Description

Outcome payments tied to normalized HVAC load reduction post envelope upgrades.

This project implements a decentralized system for managing building performance contracts where payments are directly linked to measured energy savings. By using smart contracts on the Stacks blockchain, all parties can trust that payments will be made automatically when verified performance targets are met.

## Smart Contracts

### 1. Interval Data Oracle

**Purpose**: AMI 15-min data with weather regression

This contract serves as the data ingestion point for Advanced Metering Infrastructure (AMI) interval data. It processes 15-minute interval energy consumption readings and correlates them with weather data to establish baseline energy usage patterns.

**Key Features**:
- Store and validate 15-minute interval meter readings
- Weather data integration for normalization
- Regression analysis for baseline establishment
- Data quality checks and validation

### 2. Retrofit Baseliner

**Purpose**: Pre/post ECM M&V using IPMVP Option C

This contract implements measurement and verification (M&V) protocols following the International Performance Measurement and Verification Protocol (IPMVP) Option C. It establishes baseline energy consumption before Energy Conservation Measures (ECM) and tracks actual performance post-retrofit.

**Key Features**:
- Pre-retrofit baseline establishment
- Post-retrofit performance tracking
- IPMVP Option C compliance
- Adjustment for weather and operational changes
- Savings calculations with confidence intervals

### 3. Payout Schedule

**Purpose**: Payments per verified kWh/therm savings with persistence checks

This contract manages the payment schedule based on verified energy savings. It ensures that payments are made only when savings targets are met and persist over time, protecting investors from performance degradation.

**Key Features**:
- Automated payment calculations based on verified savings
- Persistence verification to ensure sustained performance
- Per-unit pricing for kWh and therm savings
- Payment milestones and schedules
- Escrow and disbursement management

## Technical Stack

- **Blockchain**: Stacks (Bitcoin Layer-2)
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Vitest

## System Architecture

```
┌─────────────────────────┐
│  Interval Data Oracle   │  ← AMI meter data + weather data
└───────────┬─────────────┘
            │
            ↓
┌─────────────────────────┐
│  Retrofit Baseliner     │  ← IPMVP Option C M&V
└───────────┬─────────────┘
            │
            ↓
┌─────────────────────────┐
│   Payout Schedule       │  → Automated payments
└─────────────────────────┘
```

## Use Cases

1. **Energy Service Companies (ESCOs)**: Secure financing for building retrofits with performance-based payment structures
2. **Building Owners**: Invest in envelope upgrades with reduced upfront risk through outcome-based payments
3. **Investors**: Fund energy efficiency projects with verifiable ROI tied to actual energy savings
4. **Utilities**: Support demand-side management programs with transparent verification

## Benefits

- **Transparency**: All energy data and calculations recorded on-chain
- **Automation**: Smart contracts execute payments automatically when targets are met
- **Trust**: Blockchain provides immutable record of performance
- **Risk Mitigation**: Payments tied to actual verified savings, not projections
- **Persistence Verification**: Ensures long-term performance maintenance

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/whitesuccess566-max/Building-Envelope-Performance-Note.git

# Navigate to the project directory
cd Building-Envelope-Performance-Note

# Install dependencies
npm install
```

### Development

```bash
# Check contract syntax
clarinet check

# Run tests
clarinet test

# Open Clarinet console
clarinet console
```

## Project Structure

```
Building-Envelope-Performance-Note/
├── contracts/
│   ├── interval-data-oracle.clar
│   ├── retrofit-baseliner.clar
│   └── payout-schedule.clar
├── tests/
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Energy Savings Verification Process

1. **Baseline Period**: Collect pre-retrofit energy data (typically 12 months)
2. **Weather Normalization**: Apply regression models to account for weather variations
3. **Retrofit Implementation**: Complete building envelope improvements
4. **Performance Period**: Monitor post-retrofit energy consumption
5. **Savings Calculation**: Compare actual vs. baseline usage (weather-adjusted)
6. **Verification**: Validate savings using IPMVP protocols
7. **Payment Execution**: Smart contract releases payments based on verified savings

## IPMVP Option C

This project follows IPMVP Option C (Whole Building) methodology:
- Analyzes utility billing data for entire facility
- Weather-normalizes consumption
- Appropriate for envelope retrofits affecting whole-building energy use
- Accounts for changes in building operation and occupancy

## Payment Structure

Payments are calculated based on:
- **Verified Savings**: kWh and therm reductions from baseline
- **Unit Price**: Pre-agreed cost per unit of saved energy
- **Persistence Factor**: Multiplier based on sustained performance
- **Payment Schedule**: Monthly, quarterly, or annual disbursements

## Security Considerations

- All contract functions include authorization checks
- Data validation ensures quality inputs
- Payment calculations use fixed-point arithmetic to avoid rounding errors
- Multi-signature requirements for administrative functions

## Contributing

Contributions are welcome! Please follow these steps:

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests to ensure everything works
5. Submit a pull request

## License

MIT License

## Contact

- GitHub: [@whitesuccess566-max](https://github.com/whitesuccess566-max)
- Project Link: [Building-Envelope-Performance-Note](https://github.com/whitesuccess566-max/Building-Envelope-Performance-Note)

## Acknowledgments

- International Performance Measurement and Verification Protocol (IPMVP)
- Stacks Foundation
- Clarity Language Documentation
- Building energy efficiency community

---

**Note**: This is a demonstration project. For production deployment, ensure proper auditing, testing, and compliance with local energy efficiency program requirements.
