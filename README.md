# Electronics Component Provenance Smart Contract

A comprehensive Clarity smart contract for tracking the complete lifecycle of electronic components, ensuring authenticity, preventing counterfeits, and maintaining a transparent supply chain from manufacturing to installation.

## Overview

This smart contract provides an immutable, auditable record of electronic components throughout their journey, enabling manufacturers, distributors, installers, and end-users to verify component authenticity and track ownership history.

## Key Features

### 🔐 Role-Based Access Control
- **Contract Owner**: Manages authorized manufacturers, distributors, and installers
- **Manufacturers**: Register components, certify quality, and issue recalls
- **Distributors**: Facilitate component transfers
- **Installers**: Record component installations
- **End Users**: Verify component authenticity

### 📦 Component Management
- **Registration**: Manufacturers register components with unique IDs, serial numbers, batch numbers, and specifications
- **Quality Certification**: Mandatory quality checks before components can be transferred
- **Ownership Transfer**: Secure transfer mechanism with location tracking
- **Delivery Confirmation**: Recipients confirm delivery and update component status
- **Installation Tracking**: Record when and where components are installed

### 🚨 Safety Features
- **Recall System**: Individual component or batch-wide recalls
- **Transfer Restrictions**: Recalled or uncertified components cannot be transferred
- **Audit Trail**: Complete history of every action performed on a component

### 🔍 Verification & Transparency
- **Authenticity Verification**: Public function to verify component legitimacy
- **History Access**: Query complete lifecycle events with timestamps and actors
- **Batch Tracking**: Link components to production batches for quality control

## Component Lifecycle States

1. **Manufactured** (`status-manufactured`): Component created
2. **Quality Checked** (`status-quality-checked`): Passed quality certification
3. **In Transit** (`status-in-transit`): Being transferred to new owner
4. **Delivered** (`status-delivered`): Received by new owner
5. **Installed** (`status-installed`): Installed in final application
6. **Recalled** (`status-recalled`): Subject to manufacturer recall

## Core Functions

### Administrative Functions

#### `add-manufacturer`
```clarity
(add-manufacturer (manufacturer principal))
```
Authorize a principal as a manufacturer (contract owner only).

#### `add-distributor`
```clarity
(add-distributor (distributor principal))
```
Authorize a principal as a distributor (contract owner only).

#### `add-installer`
```clarity
(add-installer (installer principal))
```
Authorize a principal as an installer (contract owner only).

### Component Operations

#### `register-component`
```clarity
(register-component 
  (component-type (string-ascii 50))
  (serial-number (string-ascii 100))
  (batch-number (string-ascii 50))
  (specifications (string-ascii 200)))
```
Register a new electronic component (manufacturers only).
- **Returns**: Component ID (uint)
- **Validates**: All inputs must be non-empty strings
- **Events**: Creates "Manufactured" history entry

#### `certify-quality`
```clarity
(certify-quality (component-id uint) (notes (string-ascii 200)))
```
Certify that a component meets quality standards (manufacturer only).
- **Requirement**: Component must be in "manufactured" status
- **Effect**: Updates status to "quality-checked" and enables transfers

#### `transfer-component`
```clarity
(transfer-component 
  (component-id uint) 
  (new-owner principal) 
  (location (string-ascii 100)))
```
Transfer component ownership to another party.
- **Requirements**: 
  - Caller must be current owner
  - Component must be quality certified
  - Component must not be recalled
- **Effect**: Updates ownership and status to "in-transit"

#### `confirm-delivery`
```clarity
(confirm-delivery (component-id uint) (location (string-ascii 100)))
```
Confirm receipt of a component (new owner only).
- **Effect**: Updates status to "delivered"

#### `install-component`
```clarity
(install-component 
  (component-id uint) 
  (location (string-ascii 100)) 
  (notes (string-ascii 200)))
```
Record component installation (installer or owner only).
- **Effect**: Updates status to "installed"

#### `recall-component`
```clarity
(recall-component (component-id uint) (reason (string-ascii 200)))
```
Issue a recall for a specific component (manufacturer only).
- **Effect**: Sets recall flag and prevents further transfers

#### `recall-batch`
```clarity
(recall-batch (batch-number (string-ascii 50)) (reason (string-ascii 200)))
```
Recall all components in a production batch (manufacturer only).
- **Effect**: Recalls up to 100 components in the batch

### Query Functions

#### `get-component`
```clarity
(get-component (component-id uint))
```
Retrieve complete component information.

#### `verify-authenticity`
```clarity
(verify-authenticity (component-id uint))
```
Verify if a component is authentic and get its status.
- **Returns**: 
  - `is-authentic`: boolean
  - `manufacturer`: principal
  - `quality-certified`: boolean
  - `recall-status`: boolean
  - `current-status`: uint

#### `get-component-history`
```clarity
(get-component-history (component-id uint) (event-id uint))
```
Retrieve specific history event for a component.

#### `get-event-count`
```clarity
(get-event-count (component-id uint))
```
Get total number of history events for a component.

#### `get-batch-components`
```clarity
(get-batch-components (batch-number (string-ascii 50)))
```
List all component IDs in a production batch.

#### `owns-component`
```clarity
(owns-component (owner principal) (component-id uint))
```
Check if a principal owns a specific component.

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | `err-owner-only` | Operation requires contract owner |
| u101 | `err-not-found` | Component not found |
| u102 | `err-unauthorized` | Caller not authorized |
| u103 | `err-already-exists` | Component already registered |
| u104 | `err-invalid-status` | Invalid component status for operation |
| u105 | `err-not-manufacturer` | Caller is not a manufacturer |
| u106 | `err-invalid-transfer` | Transfer not allowed (recalled/uncertified) |
| u107 | `err-history-failed` | History event creation failed |
| u108 | `err-invalid-input` | Invalid input parameters |

## Usage Example

```clarity
;; 1. Contract owner authorizes a manufacturer
(contract-call? .provenance add-manufacturer 'SP123...ABC)

;; 2. Manufacturer registers a component
(contract-call? .provenance register-component 
  "Microcontroller" 
  "MC-2024-XYZ-001" 
  "BATCH-2024-11" 
  "ARM Cortex-M4, 32-bit, 180MHz")

;; 3. Manufacturer certifies quality
(contract-call? .provenance certify-quality u1 "Passed all tests")

;; 4. Transfer to distributor
(contract-call? .provenance transfer-component 
  u1 
  'SP456...DEF 
  "Warehouse A, Lagos")

;; 5. Distributor confirms delivery
(contract-call? .provenance confirm-delivery u1 "Warehouse A")

;; 6. End user verifies authenticity
(contract-call? .provenance verify-authenticity u1)
```

## Security Features

### Input Validation
- All string inputs validated for non-empty content
- Principal inputs validated to prevent self-reference
- Component IDs verified to exist before operations

### Access Control
- Role-based permissions enforced at function level
- Ownership verification for transfers
- Manufacturer-only operations protected

### Data Integrity
- Immutable history records
- Recall flags prevent counterfeit circulation
- Quality certification required for transfers

## Best Practices

1. **Register Components Immediately**: Register components as soon as they're manufactured
2. **Certify Before Transfer**: Always certify quality before transferring components
3. **Document Everything**: Use the notes fields to provide detailed information
4. **Monitor Recalls**: Check component status before accepting transfers
5. **Verify Authenticity**: Always verify components before installation

## Limitations

- Maximum 100 components per batch
- String length limits enforced (see function signatures)
- History events stored individually (query by event ID)
- No automated batch operations beyond recalls
