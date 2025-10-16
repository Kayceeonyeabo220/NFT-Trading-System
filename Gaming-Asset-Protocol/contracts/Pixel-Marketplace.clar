;; GameFi NFT Marketplace Smart Contract
;; A decentralized marketplace for trading gaming NFTs with player progression tracking
;; Enables creation, trading, and management of blockchain gaming assets with batch operations support

;; Error codes for access control and validation failures
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-FORBIDDEN (err u102))
(define-constant ERR-INVALID-INPUT (err u103))
(define-constant ERR-INVALID-PRICE (err u104))
(define-constant ERR-NO-LISTING (err u105))

;; Contract configuration and operational limits
(define-constant contract-owner tx-sender)
(define-constant max-player-level u100)
(define-constant max-experience u10000)
(define-constant max-uri-length u256)
(define-constant max-batch-size u10)

;; Core data storage for NFT ownership with metadata and transfer controls
(define-map nft-registry 
    { asset-id: uint }
    { 
        owner: principal, 
        metadata-uri: (string-utf8 256), 
        transferable: bool 
    })

;; Player experience and leveling system for gaming progression
(define-map player-stats
    { player: principal }
    { 
        experience: uint, 
        level: uint 
    })

;; Active marketplace listings for NFT trading
(define-map listings
    { asset-id: uint }
    { 
        seller: principal, 
        price: uint, 
        block-height: uint 
    })

;; Global counter tracking total minted assets
(define-data-var asset-counter uint u0)

;; Validates asset exists and returns its data or throws error
(define-private (get-asset-or-fail (asset-id uint))
    (let ((asset-data (map-get? nft-registry { asset-id: asset-id })))
        (asserts! (and 
                (is-some asset-data)
                (<= asset-id (var-get asset-counter)))
            ERR-NOT-FOUND)
        (ok (unwrap-panic asset-data))))

;; Checks if metadata URI meets length and content requirements
(define-private (valid-uri? (uri (string-utf8 256)))
    (let ((uri-length (len uri)))
        (and 
            (> uri-length u0)
            (<= uri-length max-uri-length))))

;; Ensures batch operation lists have matching lengths and valid size
(define-private (valid-batch-params? (list-a-length uint) (list-b-length uint))
    (and 
        (> list-a-length u0)
        (<= list-a-length max-batch-size)
        (is-eq list-a-length list-b-length)))

;; Mints multiple NFTs in a single transaction for gas efficiency
(define-public (batch-mint 
    (uri-list (list 10 (string-utf8 256))) 
    (transferable-list (list 10 bool)))
    (begin
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED)
        (asserts! (valid-batch-params? 
            (len uri-list) 
            (len transferable-list)) 
            ERR-INVALID-INPUT)
        (ok (map mint-single uri-list transferable-list))))

;; Helper function to mint individual asset during batch operation
(define-private (mint-single 
    (uri (string-utf8 256))
    (transferable bool))
    (let ((new-id (+ (var-get asset-counter) u1)))
        (asserts! (valid-uri? uri) ERR-INVALID-INPUT)
        (map-set nft-registry
            { asset-id: new-id }
            { 
                owner: contract-owner,
                metadata-uri: uri,
                transferable: transferable 
            })
        (var-set asset-counter new-id)
        (ok new-id)))

;; Creates a new NFT with specified metadata and transfer permissions
(define-public (mint-nft (uri (string-utf8 256)) (transferable bool))
    (let ((new-id (+ (var-get asset-counter) u1)))
        (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED)
        (asserts! (valid-uri? uri) ERR-INVALID-INPUT)
        (map-set nft-registry
            { asset-id: new-id }
            { 
                owner: tx-sender,
                metadata-uri: uri,
                transferable: transferable 
            })
        (var-set asset-counter new-id)
        (ok new-id)))

;; Transfers multiple NFTs to different recipients in one transaction
(define-public (batch-transfer 
    (asset-ids (list 10 uint)) 
    (recipients (list 10 principal)))
    (begin
        (asserts! (valid-batch-params? 
            (len asset-ids) 
            (len recipients)) 
            ERR-INVALID-INPUT)
        (ok (map transfer-single asset-ids recipients))))

;; Helper function to transfer individual asset during batch operation
(define-private (transfer-single 
    (asset-id uint)
    (recipient principal))
    (let ((asset (unwrap-panic (get-asset-or-fail asset-id))))
        (asserts! (and
                (is-eq (get owner asset) tx-sender)
                (get transferable asset)
                (not (is-eq recipient tx-sender)))
            ERR-FORBIDDEN)
        (map-set nft-registry
            { asset-id: asset-id }
            { 
                owner: recipient,
                metadata-uri: (get metadata-uri asset),
                transferable: (get transferable asset) 
            })
        (ok true)))

;; Transfers NFT ownership to specified recipient with validation
(define-public (transfer-nft (asset-id uint) (recipient principal))
    (begin
        (asserts! (<= asset-id (var-get asset-counter)) ERR-INVALID-INPUT)
        (let ((asset (try! (get-asset-or-fail asset-id))))
            (asserts! (and
                    (is-eq (get owner asset) tx-sender)
                    (get transferable asset)
                    (not (is-eq recipient tx-sender)))
                ERR-FORBIDDEN)
            (map-set nft-registry
                { asset-id: asset-id }
                { 
                    owner: recipient,
                    metadata-uri: (get metadata-uri asset),
                    transferable: (get transferable asset) 
                })
            (ok true))))

;; Lists NFT for sale at specified price in STX
(define-public (list-for-sale (asset-id uint) (price uint))
    (begin
        (asserts! (<= asset-id (var-get asset-counter)) ERR-INVALID-INPUT)
        (let ((asset (try! (get-asset-or-fail asset-id))))
            (asserts! (and 
                    (is-eq (get owner asset) tx-sender)
                    (> price u0)
                    (get transferable asset))
                ERR-INVALID-PRICE)
            (map-set listings
                { asset-id: asset-id }
                { 
                    seller: tx-sender, 
                    price: price, 
                    block-height: block-height 
                })
            (ok true))))

;; Purchases listed NFT with automatic payment and ownership transfer
(define-public (buy-nft (asset-id uint))
    (begin
        (asserts! (<= asset-id (var-get asset-counter)) ERR-INVALID-INPUT)
        (let
            ((asset (try! (get-asset-or-fail asset-id)))
             (listing (unwrap! (map-get? listings { asset-id: asset-id }) ERR-NO-LISTING)))
            (asserts! (and
                    (not (is-eq (get seller listing) tx-sender))
                    (get transferable asset))
                ERR-FORBIDDEN)
            (try! (stx-transfer? (get price listing) tx-sender (get seller listing)))
            (map-set nft-registry
                { asset-id: asset-id }
                { 
                    owner: tx-sender,
                    metadata-uri: (get metadata-uri asset),
                    transferable: (get transferable asset) 
                })
            (map-delete listings { asset-id: asset-id })
            (ok true))))

;; Removes NFT listing from marketplace without sale
(define-public (cancel-listing (asset-id uint))
    (begin
        (asserts! (<= asset-id (var-get asset-counter)) ERR-INVALID-INPUT)
        (let ((listing (unwrap! (map-get? listings { asset-id: asset-id }) ERR-NO-LISTING)))
            (asserts! (is-eq tx-sender (get seller listing)) ERR-FORBIDDEN)
            (map-delete listings { asset-id: asset-id })
            (ok true))))

;; Records player experience and level progression in gaming system
(define-public (update-player-stats (experience uint) (level uint))
    (begin
        (asserts! (<= experience max-experience) ERR-INVALID-INPUT)
        (asserts! (<= level max-player-level) ERR-INVALID-INPUT)
        (map-set player-stats
            { player: tx-sender }
            { 
                experience: experience, 
                level: level 
            })
        (ok true)))

;; Returns NFT data including owner, metadata URI, and transfer status
(define-read-only (get-nft (asset-id uint))
    (if (<= asset-id (var-get asset-counter))
        (map-get? nft-registry { asset-id: asset-id })
        none))

;; Returns marketplace listing details including seller, price, and block height
(define-read-only (get-listing (asset-id uint))
    (map-get? listings { asset-id: asset-id }))

;; Returns player progression data including experience and current level
(define-read-only (get-player-stats (player principal))
    (map-get? player-stats { player: player }))

;; Returns total number of NFTs minted in the contract
(define-read-only (get-total-supply)
    (var-get asset-counter))