# Food-Recall-Refunds

A blockchain-based system enabling automated consumer refunds during food recalls through traceable batch management. This solution provides transparency and efficiency in handling food safety incidents while protecting consumer rights.

## Overview

The Food-Recall-Refunds system addresses critical challenges in food safety management by creating an immutable record of product batches and automating the refund process when recalls occur. By anchoring batch metadata and retail distribution on-chain, the system enables rapid identification of affected products and streamlined compensation for consumers.

## System Architecture

### batch-registry Contract

The batch-registry contract serves as the foundation for product traceability:

- **Batch Registration**: Manufacturers register production batches with unique identifiers
- **Metadata Anchoring**: Store critical batch information (production date, facility, ingredients)
- **Distribution Tracking**: Record retail distribution roots for supply chain visibility
- **Batch Verification**: Enable verification of product authenticity and provenance
- **Expiration Management**: Track batch expiration dates and validity

### recall-enforcer Contract

The recall-enforcer contract manages the recall process and refund distribution:

- **Recall Flagging**: Authorities or manufacturers flag affected batches
- **Consumer Claims**: Process refund claims from affected consumers
- **Proof Verification**: Validate purchase proofs and batch associations
- **Refund Processing**: Automate refund calculations and distributions
- **Claim History**: Maintain complete audit trail of all refund claims

## Key Features

### Batch Traceability

- **Unique Batch IDs**: Cryptographically secure batch identifiers
- **Complete Metadata**: Production details, ingredients, facility information
- **Distribution Records**: Track product movement from manufacturer to retailer
- **Merkle Root Anchoring**: Efficient verification of distribution data
- **Immutable History**: Permanent record of all batch activities

### Automated Refunds

- **Instant Flagging**: Immediate notification when batches are recalled
- **Self-Service Claims**: Consumers submit refund claims directly
- **Proof Validation**: Automated verification of purchase documentation
- **Fair Compensation**: Refund amounts based on purchase price
- **Duplicate Prevention**: Protect against fraudulent multiple claims

### Transparency & Trust

- **Public Verification**: Anyone can verify batch status and recall information
- **Audit Trail**: Complete history of recalls and refunds
- **Authority Controls**: Only authorized entities can flag recalls
- **Consumer Protection**: Guaranteed refunds for affected purchases
- **Supply Chain Visibility**: Clear view of product distribution

## How It Works

### 1. Batch Registration

Manufacturers register each production batch:
1. Generate unique batch identifier
2. Record production metadata (date, facility, ingredients)
3. Create distribution merkle root
4. Anchor batch information on-chain
5. Batch becomes verifiable by all parties

### 2. Product Distribution

As products move through the supply chain:
1. Retailers record receipt of batches
2. Distribution data updates merkle root
3. Consumer purchases linked to batch IDs
4. Complete traceability maintained

### 3. Recall Initiation

When safety issues are discovered:
1. Authority or manufacturer flags affected batches
2. Recall details recorded on-chain
3. Affected products immediately identified
4. Consumers notified through batch lookup

### 4. Refund Claims

Consumers affected by recalls:
1. Submit claim with batch ID and proof of purchase
2. System verifies batch is flagged for recall
3. Validates purchase proof authenticity
4. Checks for duplicate claims
5. Processes refund automatically
6. Records claim in permanent history

## Contract Functions

### batch-registry

**Public Functions:**
- `register-batch` - Register new production batch with metadata
- `update-distribution` - Update distribution merkle root
- `set-batch-expiration` - Set or update batch expiration date
- `add-retailer` - Authorize retailer for a batch

**Read-Only Functions:**
- `get-batch` - Retrieve complete batch information
- `get-batch-metadata` - Query batch production details
- `is-batch-valid` - Check if batch is not expired or recalled
- `get-distribution-root` - Get current distribution merkle root
- `is-batch-registered` - Verify batch exists in registry

### recall-enforcer

**Public Functions:**
- `flag-recall` - Mark batch as recalled (authorized entities only)
- `submit-claim` - Consumer submits refund claim
- `process-claim` - Validate and process refund claim
- `update-claim-status` - Update claim processing status

**Read-Only Functions:**
- `is-batch-recalled` - Check if batch is flagged for recall
- `get-recall-info` - Retrieve recall details and reason
- `get-claim` - Query claim information by ID
- `get-consumer-claims` - List all claims by consumer
- `has-claimed` - Check if consumer already claimed for batch
- `get-total-refunded` - Get total refunds paid for a recall

## Use Cases

### Food Safety Management

- **Contamination Incidents**: Rapid identification and refund for contaminated products
- **Allergen Mislabeling**: Quick compensation for incorrect allergen information
- **Quality Issues**: Handle refunds for products not meeting quality standards
- **Expired Products**: Manage refunds for expired inventory sold incorrectly

### Supply Chain Applications

- **Product Authentication**: Verify genuine products through batch registry
- **Distribution Tracking**: Monitor product movement through supply chain
- **Inventory Management**: Track batch locations and quantities
- **Compliance Verification**: Demonstrate regulatory compliance with records

### Consumer Protection

- **Easy Refund Process**: Simple self-service claim submission
- **Fair Compensation**: Guaranteed refunds for affected purchases
- **Purchase Verification**: Validate purchase authenticity
- **Fraud Prevention**: Protection against duplicate claims

## Benefits

**For Consumers:**
- Quick and easy refund process
- Transparent recall information
- Guaranteed compensation for affected purchases
- No complex paperwork or delays
- Complete purchase verification

**For Manufacturers:**
- Automated refund distribution
- Reduced administrative overhead
- Enhanced brand trust through transparency
- Improved recall management efficiency
- Clear audit trail for regulators

**For Retailers:**
- Streamlined recall handling
- Reduced customer service burden
- Batch verification capabilities
- Supply chain visibility
- Automated inventory tracking

**For Regulators:**
- Complete traceability of food products
- Transparent recall compliance
- Real-time monitoring capabilities
- Immutable audit records
- Enhanced food safety oversight

## Security Features

- **Authorization Controls**: Only registered authorities can flag recalls
- **Duplicate Prevention**: One claim per consumer per batch
- **Proof Verification**: Validates purchase documentation
- **Immutable Records**: Permanent history prevents tampering
- **Batch Validation**: Ensures claims match actual recalled products
- **Expiration Checks**: Prevents claims on expired batches

## Technical Specifications

- **Blockchain**: Stacks (Bitcoin-anchored)
- **Language**: Clarity smart contracts
- **Storage**: On-chain batch metadata and recall records
- **Distribution**: Merkle root anchoring for efficient verification
- **Claims**: STX-based refund distribution

## Getting Started

### Prerequisites

- Clarinet CLI installed
- Stacks wallet for testing
- Basic understanding of Clarity smart contracts

### Development

```bash
# Check contract syntax
clarinet check

# Run tests
clarinet test

# Deploy to testnet
clarinet deploy --testnet
```

## Testing

The project includes comprehensive test suites covering:
- Batch registration and verification
- Recall flagging and validation
- Claim submission and processing
- Fraud prevention mechanisms
- Edge cases and error handling

## Future Enhancements

- Integration with IoT sensors for automated quality monitoring
- Mobile app for consumer claims and batch verification
- API for retailer point-of-sale integration
- Advanced analytics for recall pattern detection
- Multi-token support for different refund methods
- International regulatory compliance features
- Real-time notification system for affected consumers
- Supply chain partner collaboration tools

## Compliance

This system is designed to assist with compliance for:
- Food Safety Modernization Act (FSMA)
- FDA recall regulations
- Consumer protection laws
- Supply chain transparency requirements

## Contributing

Contributions are welcome! Please ensure all tests pass and follow Clarity best practices.

## License

MIT License - See LICENSE file for details

## Support

For questions or issues, please open a GitHub issue or contact the development team.

## Disclaimer

This system facilitates refund processing but does not replace legal obligations for food safety compliance. Manufacturers and retailers remain responsible for proper recall procedures and regulatory compliance.
