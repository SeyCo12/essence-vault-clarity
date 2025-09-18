;; Essence Vault Framework

;; Core system administrator designation
(define-constant VAULT-OVERSEER tx-sender)

;; Operation result indicators
(define-constant ERR-NO-ESSENCE-FOUND (err u301))
(define-constant ERR-UNAUTHORIZED-ACCESS (err u305))
(define-constant ERR-ESSENCE-EXISTS (err u302))
(define-constant ERR-INVALID-IDENTIFIER (err u303))
(define-constant ERR-POWER-LEVEL-BREACH (err u304))
(define-constant ERR-FORBIDDEN-TARGET (err u306))
(define-constant ERR-ACCESS-DENIED (err u308))
(define-constant ERR-OPERATION-BLOCKED (err u307))

;; Central essence tracking mechanism
(define-data-var total-essence-count uint u0)

;; Access authorization mapping structure
(define-map viewer-permissions
  { essence-id: uint, watcher: principal }
  { access-enabled: bool }
)

;; Primary essence storage architecture
(define-map essence-vault
  { essence-id: uint }
  {
    essence-name: (string-ascii 64),
    guardian: principal,
    power-rating: uint,
    creation-height: uint,
    lore-text: (string-ascii 128),
    trait-tags: (list 10 (string-ascii 32))
  }
)

;; Internal validation for essence presence
(define-private (does-essence-exist (essence-id uint))
  (is-some (map-get? essence-vault { essence-id: essence-id }))
)

;; Guardian verification mechanism
(define-private (confirm-guardianship (essence-id uint) (guardian principal))
  (match (map-get? essence-vault { essence-id: essence-id })
    vault-entry (is-eq (get guardian vault-entry) guardian)
    false
  )
)

;; Tag structure validation protocol
(define-private (verify-tag-integrity (tag (string-ascii 32)))
  (and 
    (> (len tag) u0)
    (< (len tag) u33)
  )
)

;; Complete tag list validation
(define-private (validate-tag-collection (tags (list 10 (string-ascii 32))))
  (and
    (> (len tags) u0)
    (<= (len tags) u10)
    (is-eq (len (filter verify-tag-integrity tags)) (len tags))
  )
)

;; String boundary enforcement
(define-private (enforce-text-limits (text (string-ascii 64)) (min-size uint) (max-size uint))
  (and 
    (>= (len text) min-size)
    (<= (len text) max-size)
  )
)

;; Power level extraction utility
(define-private (get-essence-power (essence-id uint))
  (default-to u0 
    (get power-rating 
      (map-get? essence-vault { essence-id: essence-id })
    )
  )
)

;; Counter increment handler
(define-private (increment-essence-counter)
  (let ((current-count (var-get total-essence-count)))
    (var-set total-essence-count (+ current-count u1))
    (ok current-count)
  )
)

;; Essence registration endpoint
(define-public (forge-new-essence (essence-name (string-ascii 64)) (power-rating uint) (lore-text (string-ascii 128)) (trait-tags (list 10 (string-ascii 32))))
  (let
    (
      (next-id (+ (var-get total-essence-count) u1))
    )
    ;; Comprehensive input validation
    (asserts! (and (> (len essence-name) u0) (< (len essence-name) u65)) ERR-INVALID-IDENTIFIER)
    (asserts! (and (> power-rating u0) (< power-rating u1000000000)) ERR-POWER-LEVEL-BREACH)
    (asserts! (and (> (len lore-text) u0) (< (len lore-text) u129)) ERR-INVALID-IDENTIFIER)
    (asserts! (validate-tag-collection trait-tags) ERR-INVALID-IDENTIFIER)

    ;; Store essence data in vault
    (map-insert essence-vault
      { essence-id: next-id }
      {
        essence-name: essence-name,
        guardian: tx-sender,
        power-rating: power-rating,
        creation-height: block-height,
        lore-text: lore-text,
        trait-tags: trait-tags
      }
    )

    ;; Grant initial access permissions
    (map-insert viewer-permissions
      { essence-id: next-id, watcher: tx-sender }
      { access-enabled: true }
    )

    ;; Update global counter
    (var-set total-essence-count next-id)
    (ok next-id)
  )
)

;; Guardian ownership transfer
(define-public (transfer-essence-control (essence-id uint) (new-guardian principal))
  (let
    (
      (vault-data (unwrap! (map-get? essence-vault { essence-id: essence-id }) ERR-NO-ESSENCE-FOUND))
    )
    (asserts! (does-essence-exist essence-id) ERR-NO-ESSENCE-FOUND)
    (asserts! (is-eq (get guardian vault-data) tx-sender) ERR-UNAUTHORIZED-ACCESS)

    ;; Execute guardian transfer
    (map-set essence-vault
      { essence-id: essence-id }
      (merge vault-data { guardian: new-guardian })
    )
    (ok true)
  )
)

;; Essence data modification interface
(define-public (modify-essence-properties (essence-id uint) (new-name (string-ascii 64)) (new-power uint) (new-lore (string-ascii 128)) (new-tags (list 10 (string-ascii 32))))
  (let
    (
      (vault-data (unwrap! (map-get? essence-vault { essence-id: essence-id }) ERR-NO-ESSENCE-FOUND))
    )
    ;; Permission and data validation
    (asserts! (does-essence-exist essence-id) ERR-NO-ESSENCE-FOUND)
    (asserts! (is-eq (get guardian vault-data) tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (and (> (len new-name) u0) (< (len new-name) u65)) ERR-INVALID-IDENTIFIER)
    (asserts! (and (> new-power u0) (< new-power u1000000000)) ERR-POWER-LEVEL-BREACH)
    (asserts! (and (> (len new-lore) u0) (< (len new-lore) u129)) ERR-INVALID-IDENTIFIER)
    (asserts! (validate-tag-collection new-tags) ERR-INVALID-IDENTIFIER)

    ;; Apply modifications
    (map-set essence-vault
      { essence-id: essence-id }
      (merge vault-data { 
        essence-name: new-name, 
        power-rating: new-power, 
        lore-text: new-lore, 
        trait-tags: new-tags 
      })
    )
    (ok true)
  )
)

;; Essence removal functionality
(define-public (destroy-essence (essence-id uint))
  (let
    (
      (vault-data (unwrap! (map-get? essence-vault { essence-id: essence-id }) ERR-NO-ESSENCE-FOUND))
    )
    (asserts! (does-essence-exist essence-id) ERR-NO-ESSENCE-FOUND)
    (asserts! (is-eq (get guardian vault-data) tx-sender) ERR-UNAUTHORIZED-ACCESS)

    ;; Remove from vault
    (map-delete essence-vault { essence-id: essence-id })
    (ok true)
  )
)

;; Lore text retrieval service
(define-public (extract-essence-lore (essence-id uint))
  (let
    (
      (vault-data (unwrap! (map-get? essence-vault { essence-id: essence-id }) ERR-NO-ESSENCE-FOUND))
    )
    (ok (get lore-text vault-data))
  )
)

;; Access permission verification
(define-public (check-watcher-access (essence-id uint) (watcher principal))
  (let
    (
      (permission-data (map-get? viewer-permissions { essence-id: essence-id, watcher: watcher }))
    )
    (ok (is-some permission-data))
  )
)

;; Tag quantity calculator
(define-public (count-essence-tags (essence-id uint))
  (let
    (
      (vault-data (unwrap! (map-get? essence-vault { essence-id: essence-id }) ERR-NO-ESSENCE-FOUND))
    )
    (ok (len (get trait-tags vault-data)))
  )
)

;; Name format validation service
(define-public (verify-name-structure (name (string-ascii 64)))
  (ok (and (> (len name) u0) (<= (len name) u64)))
)

