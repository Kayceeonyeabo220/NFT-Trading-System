# GameFi NFT Marketplace Smart Contract

## Overview

A decentralized marketplace smart contract built on the Stacks blockchain for trading gaming NFTs with integrated player progression tracking. This contract enables the creation, trading, and management of blockchain gaming assets with support for batch operations to optimize gas efficiency.

## Features

- **NFT Minting**: Create gaming NFTs with customizable metadata and transfer permissions
- **Batch Operations**: Mint and transfer multiple NFTs in a single transaction
- **Marketplace Trading**: List, buy, and cancel NFT sales with automatic payment processing
- **Player Progression**: Track player experience points and levels on-chain
- **Access Control**: Owner-only minting with comprehensive validation checks
- **Transfer Controls**: Configurable transfer permissions per NFT

## Contract Constants

### Error Codes
- `ERR-UNAUTHORIZED (u100)`: Caller lacks required permissions
- `ERR-NOT-FOUND (u101)`: Asset does not exist
- `ERR-FORBIDDEN (u102)`: Action not allowed for this asset
- `ERR-INVALID-INPUT (u103)`: Invalid parameters provided
- `ERR-INVALID-PRICE (u104)`: Price validation failed
- `ERR-NO-LISTING (u105)`: No active listing found

### Operational Limits
- `max-player-level`: u100
- `max-experience`: u10000
- `max-uri-length`: u256 characters
- `max-batch-size`: u10 operations per transaction

## Data Structures

### NFT Registry
Stores core NFT data including:
- Owner principal
- Metadata URI (up to 256 characters)
- Transferable status (boolean)

### Player Stats
Tracks gaming progression:
- Experience points
- Current level

### Listings
Marketplace data for active sales:
- Seller principal
- Price in STX
- Block height when listed

## Public Functions

### Minting Functions

#### `mint-nft`
```clarity
(mint-nft (uri (string-utf8 256)) (transferable bool))
```
Creates a single NFT with specified metadata URI and transfer permissions. Only callable by contract owner.

**Parameters:**
- `uri`: Metadata URI (1-256 characters)
- `transferable`: Whether the NFT can be transferred

**Returns:** Asset ID of newly minted NFT

#### `batch-mint`
```clarity
(batch-mint (uri-list (list 10 (string-utf8 256))) (transferable-list (list 10 bool)))
```
Mints multiple NFTs in a single transaction for gas optimization. Only callable by contract owner.

**Parameters:**
- `uri-list`: List of metadata URIs (max 10)
- `transferable-list`: List of transfer permissions (must match uri-list length)

**Returns:** List of minted asset IDs

### Transfer Functions

#### `transfer-nft`
```clarity
(transfer-nft (asset-id uint) (recipient principal))
```
Transfers NFT ownership to a specified recipient.

**Requirements:**
- Caller must be current owner
- NFT must be marked as transferable
- Recipient cannot be the sender

**Parameters:**
- `asset-id`: ID of the NFT to transfer
- `recipient`: Principal to receive the NFT

#### `batch-transfer`
```clarity
(batch-transfer (asset-ids (list 10 uint)) (recipients (list 10 principal)))
```
Transfers multiple NFTs to different recipients in one transaction.

**Parameters:**
- `asset-ids`: List of NFT IDs (max 10)
- `recipients`: List of recipient principals (must match asset-ids length)

### Marketplace Functions

#### `list-for-sale`
```clarity
(list-for-sale (asset-id uint) (price uint))
```
Lists an NFT for sale on the marketplace.

**Requirements:**
- Caller must be NFT owner
- Price must be greater than 0
- NFT must be transferable

**Parameters:**
- `asset-id`: ID of the NFT to list
- `price`: Sale price in STX microunits

#### `buy-nft`
```clarity
(buy-nft (asset-id uint))
```
Purchases a listed NFT with automatic payment and ownership transfer.

**Process:**
1. Validates listing exists
2. Transfers STX from buyer to seller
3. Transfers NFT to buyer
4. Removes listing

**Parameters:**
- `asset-id`: ID of the NFT to purchase

#### `cancel-listing`
```clarity
(cancel-listing (asset-id uint))
```
Removes an NFT listing from the marketplace without completing a sale.

**Requirements:**
- Caller must be the listing seller

**Parameters:**
- `asset-id`: ID of the listing to cancel

### Player Progression

#### `update-player-stats`
```clarity
(update-player-stats (experience uint) (level uint))
```
Records player experience and level progression.

**Parameters:**
- `experience`: Experience points (max 10000)
- `level`: Player level (max 100)

## Read-Only Functions

### `get-nft`
```clarity
(get-nft (asset-id uint))
```
Returns NFT data including owner, metadata URI, and transfer status.

### `get-listing`
```clarity
(get-listing (asset-id uint))
```
Returns marketplace listing details if active.

### `get-player-stats`
```clarity
(get-player-stats (player principal))
```
Returns player progression data.

### `get-total-supply`
```clarity
(get-total-supply)
```
Returns the total number of NFTs minted.

## Usage Examples

### Minting an NFT
```clarity
(contract-call? .gamefi-marketplace mint-nft u"ipfs://QmHash123" true)
```

### Listing for Sale
```clarity
(contract-call? .gamefi-marketplace list-for-sale u1 u1000000)
```

### Purchasing an NFT
```clarity
(contract-call? .gamefi-marketplace buy-nft u1)
```

### Updating Player Stats
```clarity
(contract-call? .gamefi-marketplace update-player-stats u2500 u15)
```

## Security Considerations

1. **Access Control**: Only contract owner can mint new NFTs
2. **Transfer Validation**: Multiple checks prevent unauthorized transfers
3. **Self-Transfer Prevention**: Users cannot transfer NFTs to themselves
4. **Price Validation**: Ensures positive prices for marketplace listings
5. **Asset Existence**: All operations validate asset existence before proceeding