# AquaGuard - Decentralized Water Quality Monitoring Oracle

## Overview

AquaGuard is a blockchain-based water quality monitoring system that enables decentralized tracking of water parameters across watersheds. The system allows independent water monitoring probes to submit quality measurements for various water bodies, creating a transparent and verifiable record of water quality data.

## Features

- **Decentralized Monitoring**: Multiple independent probes can submit water quality measurements
- **Watershed Tracking**: Monitor water quality across different watersheds and water bodies
- **Deposit-Based Security**: Probes must stake STX tokens to participate, ensuring data integrity
- **Data Validation**: Automatic validation prevents extreme fluctuations and invalid measurements
- **Consolidated Reports**: Aggregates data from multiple probes for reliable water quality metrics
- **Staleness Protection**: Ensures data is current and rejects outdated measurements

## Key Concepts

### Water Probes
Independent monitoring stations that submit water quality measurements. Each probe must:
- Deposit a minimum of 1 STX to participate
- Maintain active status to submit measurements
- Submit measurements within acceptable fluctuation ranges

### Watersheds
Geographic water body identifiers that can be monitored. Administrators can add/remove watersheds from the monitored list.

### Measurements
Water quality data points including:
- Measurement value (pH, turbidity, contamination levels, etc.)
- Decimal precision
- Timestamp and sample count
- Reliability ratings

## Contract Functions

### Public Functions

#### `register-probe()`
Register as a water monitoring probe by depositing the minimum required stake.

**Requirements:**
- Must have at least 1 STX in balance
- Cannot already be registered
- System must be active

#### `deactivate-probe()`
Deactivate your probe and retrieve your staked deposit.

**Requirements:**
- Must be a registered active probe
- System must be active

#### `submit-measurement(watershed, measurement, decimals)`
Submit a water quality measurement for a specific watershed.

**Parameters:**
- `watershed`: String identifier for the water body (max 32 characters)
- `measurement`: The quality measurement value
- `decimals`: Number of decimal places for precision

**Requirements:**
- Must be an active registered probe
- Watershed must be valid and monitored
- Measurement must be within acceptable range
- Cannot fluctuate more than 20% from previous measurement

### Read-Only Functions

#### `get-probe-info(probe)`
Retrieve information about a specific water probe.

#### `get-quality-measurement(watershed)`
Get the latest quality measurement for a watershed.

#### `get-consolidated-measurement(watershed)`
Get aggregated measurement data including median, average, min, and max values.

#### `get-latest-measurement(watershed)`
Get the most recent measurement with staleness check.

**Returns:**
- Measurement value and decimals
- Timestamp
- Reliability rating
- Or error if data is stale/unavailable

#### `is-system-active()`
Check if the monitoring system is currently operational.

#### `get-total-probes()`
Get the total number of registered probes.

#### `is-valid-probe(probe)`
Check if a probe is active and has sufficient deposit.

### Administrative Functions

#### `add-monitored-watershed(watershed)`
Add a new watershed to the monitoring list (Guardian only).

#### `remove-monitored-watershed(watershed)`
Remove a watershed from monitoring (Guardian only).

## Error Codes

- `ERR-UNAUTHORIZED (u300)`: Unauthorized access attempt
- `ERR-PROBE-REGISTERED (u301)`: Probe already registered
- `ERR-PROBE-DISABLED (u302)`: Probe is disabled or doesn't exist
- `ERR-MEASUREMENT-INVALID (u303)`: Invalid measurement value
- `ERR-STALE-SAMPLE (u304)`: Data is too old (>24 hours)
- `ERR-DEPOSIT-LOW (u305)`: Insufficient deposit amount
- `ERR-PROBE-DORMANT (u306)`: Probe is not active
- `ERR-FLUCTUATION-HIGH (u307)`: Measurement fluctuation exceeds 20%
- `ERR-WATERSHED-INVALID (u308)`: Invalid watershed identifier
- `ERR-DECIMAL-INVALID (u309)`: Invalid decimal precision

## Usage Examples

### Registering a Probe

```clarity
(contract-call? .aquaguard register-probe)
```

### Submitting a Measurement

```clarity
;; Submit pH measurement of 7.45 for Lake Ontario
(contract-call? .aquaguard submit-measurement "LAKE-ONT-01" u745 u2)
```

### Checking Water Quality

```clarity
;; Get latest measurement for a watershed
(contract-call? .aquaguard get-latest-measurement "LAKE-ONT-01")
```

## Security Features

1. **Stake-Based Participation**: Probes must deposit tokens to participate
2. **Fluctuation Detection**: Prevents extreme variance in measurements
3. **Staleness Checks**: Ensures data is current and reliable
4. **Whitelist Control**: Administrators control which watersheds are monitored
5. **Input Validation**: Comprehensive validation of all parameters

## Data Integrity

AquaGuard ensures data integrity through:
- Maximum measurement age of ~24 hours (144 blocks)
- 20% maximum fluctuation between consecutive measurements
- Accuracy ratings for each probe
- Consolidated measurements from multiple sources

## Future Enhancements

Potential improvements include:
- Reputation system for probe reliability
- Slashing mechanisms for bad data
- Multi-parameter water quality tracking
- Historical data analytics
- Integration with IoT water sensors
