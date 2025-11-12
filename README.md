# Waste Diversion Impact Bond

A blockchain-based outcome bond system that incentivizes waste diversion from landfills through transparent, verifiable performance tracking and milestone-based fund releases.

## Overview

The Waste Diversion Impact Bond is a smart contract-based financial instrument designed to reward Material Recovery Facilities (MRFs) for achieving waste diversion targets. The system uses real-world data from weighbridge scales, adjusts for contamination rates, and releases bond tranches as diversion milestones are reached.

## System Architecture

This project consists of three interconnected smart contracts that work together to create a transparent and automated impact bond system:

### 1. Weighbridge Oracle
Captures and stores tonnage data by material stream from MRF weighbridge scales. This contract acts as the source of truth for waste volumes processed through the facility.

**Key Features:**
- Records tonnage by material type (plastics, paper, metal, glass, organic)
- Timestamped entries for audit trails
- Cumulative tracking of total waste processed
- Read-only public access to data

### 2. Contamination Adjuster
Applies penalties to diversion calculations when contamination rates exceed acceptable thresholds. This ensures quality standards are maintained alongside quantity targets.

**Key Features:**
- Tracks contamination rates for each material stream
- Configurable contamination thresholds
- Automatic penalty calculation
- Net diversion computation (gross tonnage minus contamination penalties)

### 3. Release Schedule
Manages the bond tranche releases based on achieving predefined net diversion milestones.

**Key Features:**
- Four milestone tiers: 10%, 20%, 35%, and 50% net diversion
- Automated tranche release upon milestone achievement
- Immutable release history
- Prevents double-claiming of milestones

## How It Works

1. **Data Collection**: Weighbridge scales at the MRF record incoming and sorted waste by material type
2. **Data Recording**: The weighbridge-oracle contract logs all tonnage data on-chain
3. **Quality Adjustment**: The contamination-adjuster analyzes contamination rates and calculates net diversion
4. **Milestone Tracking**: The release-schedule contract monitors net diversion percentages
5. **Fund Release**: When a milestone is reached, the corresponding bond tranche is automatically released to the facility

## Milestone Structure

| Milestone | Net Diversion Rate | Tranche Release |
|-----------|-------------------|-----------------|
| Tier 1    | 10%               | 25% of bond     |
| Tier 2    | 20%               | 25% of bond     |
| Tier 3    | 35%               | 25% of bond     |
| Tier 4    | 50%               | 25% of bond     |

## Use Cases

- **Waste Management Companies**: Access capital tied to verified environmental performance
- **Impact Investors**: Support measurable environmental outcomes with transparent returns
- **Municipalities**: Incentivize private sector waste diversion without upfront costs
- **Environmental Regulators**: Monitor and verify waste management performance in real-time

## Technical Stack

- **Blockchain**: Stacks blockchain
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Clarinet built-in testing tools

## Getting Started

### Prerequisites
- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Basic understanding of Clarity smart contracts

### Installation

```bash
git clone https://github.com/bilalali102015-cell/Waste-Diversion-Impact-Bond.git
cd Waste-Diversion-Impact-Bond
```

### Checking Contracts

```bash
clarinet check
```

### Running Tests

```bash
clarinet test
```

## Contract Interactions

### Recording Tonnage
```clarity
(contract-call? .weighbridge-oracle record-tonnage material-type amount)
```

### Setting Contamination Rate
```clarity
(contract-call? .contamination-adjuster set-contamination-rate material-type rate)
```

### Claiming Milestone
```clarity
(contract-call? .release-schedule claim-milestone milestone-tier net-diversion-amount)
```

## Security Considerations

- All contracts use principal-based access controls
- Data validation ensures integrity of recorded values
- Milestone claims are irreversible and logged permanently
- Contamination thresholds prevent gaming the system

## Future Enhancements

- Integration with IoT devices for automatic data recording
- Multi-facility support for regional impact bonds
- Advanced analytics and reporting dashboards
- Third-party verification oracles

## Contributing

Contributions are welcome! Please submit pull requests with clear descriptions of changes and test coverage.

## License

This project is open source and available under the MIT License.

## Contact

For questions or support, please open an issue on GitHub.

---

**Note**: This is a demonstration project showcasing blockchain-based environmental finance. Production deployment should include comprehensive security audits and regulatory compliance reviews.
