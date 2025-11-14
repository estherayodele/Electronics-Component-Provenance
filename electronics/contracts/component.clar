;; Electronics Component Provenance Smart Contract
;; Tracks the complete lifecycle of electronic components for authenticity verification

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-not-manufacturer (err u105))
(define-constant err-invalid-transfer (err u106))
(define-constant err-history-failed (err u107))
(define-constant err-invalid-input (err u108))

;; Data Variables
(define-data-var component-id-nonce uint u0)

;; Component Status Types
(define-constant status-manufactured u1)
(define-constant status-quality-checked u2)
(define-constant status-in-transit u3)
(define-constant status-delivered u4)
(define-constant status-installed u5)
(define-constant status-recalled u6)

;; Data Maps
(define-map manufacturers principal bool)
(define-map distributors principal bool)
(define-map installers principal bool)

(define-map components
  uint
  {
    component-type: (string-ascii 50),
    serial-number: (string-ascii 100),
    manufacturer: principal,
    manufacture-date: uint,
    batch-number: (string-ascii 50),
    specifications: (string-ascii 200),
    current-owner: principal,
    status: uint,
    quality-certified: bool,
    recall-flag: bool
  }
)

(define-map component-history
  { component-id: uint, event-id: uint }
  {
    timestamp: uint,
    actor: principal,
    action: (string-ascii 50),
    location: (string-ascii 100),
    notes: (string-ascii 200)
  }
)

(define-map component-event-count uint uint)

(define-map ownership-records
  { owner: principal, component-id: uint }
  bool
)

(define-map batch-components
  (string-ascii 50)
  (list 100 uint)
)

;; Input Validation Functions
(define-read-only (is-valid-string (input (string-ascii 200)))
  (> (len input) u0)
)

(define-read-only (is-valid-principal (address principal))
  (not (is-eq address contract-owner))
)

;; Authorization Functions
(define-read-only (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-read-only (is-manufacturer (address principal))
  (default-to false (map-get? manufacturers address))
)

(define-read-only (is-distributor (address principal))
  (default-to false (map-get? distributors address))
)

(define-read-only (is-installer (address principal))
  (default-to false (map-get? installers address))
)

;; Administrative Functions
(define-public (add-manufacturer (manufacturer principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (is-valid-principal manufacturer) err-invalid-input)
    (ok (map-set manufacturers manufacturer true))
  )
)

(define-public (add-distributor (distributor principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (is-valid-principal distributor) err-invalid-input)
    (ok (map-set distributors distributor true))
  )
)

(define-public (add-installer (installer principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (is-valid-principal installer) err-invalid-input)
    (ok (map-set installers installer true))
  )
)

(define-public (remove-manufacturer (manufacturer principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (is-valid-principal manufacturer) err-invalid-input)
    (ok (map-delete manufacturers manufacturer))
  )
)

;; History Management
(define-private (add-history-event 
    (component-id uint) 
    (action (string-ascii 50)) 
    (location (string-ascii 100))
    (notes (string-ascii 200)))
  (let
    (
      (event-count (default-to u0 (map-get? component-event-count component-id)))
      (new-event-id (+ event-count u1))
    )
    (asserts! (> (len action) u0) err-invalid-input)
    (asserts! (> (len location) u0) err-invalid-input)
    (map-set component-history
      { component-id: component-id, event-id: new-event-id }
      {
        timestamp: block-height,
        actor: tx-sender,
        action: action,
        location: location,
        notes: notes
      }
    )
    (map-set component-event-count component-id new-event-id)
    (ok true)
  )
)

(define-private (add-to-batch (batch-number (string-ascii 50)) (component-id uint))
  (let
    (
      (current-list (default-to (list) (map-get? batch-components batch-number)))
    )
    (asserts! (> (len batch-number) u0) err-invalid-input)
    (ok (map-set batch-components batch-number (unwrap-panic (as-max-len? (append current-list component-id) u100))))
  )
)

;; Component Registration
(define-public (register-component
    (component-type (string-ascii 50))
    (serial-number (string-ascii 100))
    (batch-number (string-ascii 50))
    (specifications (string-ascii 200)))
  (let
    (
      (new-id (+ (var-get component-id-nonce) u1))
    )
    (asserts! (is-manufacturer tx-sender) err-not-manufacturer)
    (asserts! (> (len component-type) u0) err-invalid-input)
    (asserts! (> (len serial-number) u0) err-invalid-input)
    (asserts! (> (len batch-number) u0) err-invalid-input)
    (asserts! (> (len specifications) u0) err-invalid-input)
    (map-set components new-id
      {
        component-type: component-type,
        serial-number: serial-number,
        manufacturer: tx-sender,
        manufacture-date: block-height,
        batch-number: batch-number,
        specifications: specifications,
        current-owner: tx-sender,
        status: status-manufactured,
        quality-certified: false,
        recall-flag: false
      }
    )
    (map-set ownership-records { owner: tx-sender, component-id: new-id } true)
    (map-set component-event-count new-id u0)
    (unwrap! (add-history-event new-id "Manufactured" "Factory" "Component created") err-history-failed)
    (unwrap! (add-to-batch batch-number new-id) err-history-failed)
    (var-set component-id-nonce new-id)
    (ok new-id)
  )
)

;; Quality Certification
(define-public (certify-quality (component-id uint) (notes (string-ascii 200)))
  (let
    (
      (component (unwrap! (map-get? components component-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get manufacturer component)) err-unauthorized)
    (asserts! (is-eq (get status component) status-manufactured) err-invalid-status)
    (asserts! (> (len notes) u0) err-invalid-input)
    (map-set components component-id
      (merge component { quality-certified: true, status: status-quality-checked })
    )
    (unwrap! (add-history-event component-id "Quality Certified" "QA Department" notes) err-history-failed)
    (ok true)
  )
)

;; Transfer Ownership
(define-public (transfer-component (component-id uint) (new-owner principal) (location (string-ascii 100)))
  (let
    (
      (component (unwrap! (map-get? components component-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get current-owner component)) err-unauthorized)
    (asserts! (not (get recall-flag component)) err-invalid-transfer)
    (asserts! (get quality-certified component) err-invalid-status)
    (asserts! (is-valid-principal new-owner) err-invalid-input)
    (asserts! (> (len location) u0) err-invalid-input)
    (map-delete ownership-records { owner: tx-sender, component-id: component-id })
    (map-set ownership-records { owner: new-owner, component-id: component-id } true)
    (map-set components component-id
      (merge component { current-owner: new-owner, status: status-in-transit })
    )
    (unwrap! (add-history-event component-id "Transferred" location "Ownership transferred") err-history-failed)
    (ok true)
  )
)

;; Confirm Delivery
(define-public (confirm-delivery (component-id uint) (location (string-ascii 100)))
  (let
    (
      (component (unwrap! (map-get? components component-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get current-owner component)) err-unauthorized)
    (asserts! (> (len location) u0) err-invalid-input)
    (map-set components component-id
      (merge component { status: status-delivered })
    )
    (unwrap! (add-history-event component-id "Delivered" location "Delivery confirmed") err-history-failed)
    (ok true)
  )
)

;; Install Component
(define-public (install-component (component-id uint) (location (string-ascii 100)) (notes (string-ascii 200)))
  (let
    (
      (component (unwrap! (map-get? components component-id) err-not-found))
    )
    (asserts! (or (is-installer tx-sender) (is-eq tx-sender (get current-owner component))) err-unauthorized)
    (asserts! (> (len location) u0) err-invalid-input)
    (asserts! (> (len notes) u0) err-invalid-input)
    (map-set components component-id
      (merge component { status: status-installed })
    )
    (unwrap! (add-history-event component-id "Installed" location notes) err-history-failed)
    (ok true)
  )
)

;; Recall Component
(define-public (recall-component (component-id uint) (reason (string-ascii 200)))
  (let
    (
      (component (unwrap! (map-get? components component-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get manufacturer component)) err-unauthorized)
    (asserts! (> (len reason) u0) err-invalid-input)
    (map-set components component-id
      (merge component { recall-flag: true, status: status-recalled })
    )
    (unwrap! (add-history-event component-id "Recalled" "N/A" reason) err-history-failed)
    (ok true)
  )
)

;; Batch Recall
(define-public (recall-batch (batch-number (string-ascii 50)) (reason (string-ascii 200)))
  (let
    (
      (component-list (default-to (list) (map-get? batch-components batch-number)))
    )
    (asserts! (is-manufacturer tx-sender) err-not-manufacturer)
    (asserts! (> (len batch-number) u0) err-invalid-input)
    (asserts! (> (len reason) u0) err-invalid-input)
    (ok (map recall-single-component component-list))
  )
)

(define-private (recall-single-component (component-id uint))
  (match (map-get? components component-id)
    component
      (if (is-eq tx-sender (get manufacturer component))
        (begin
          (map-set components component-id
            (merge component { recall-flag: true, status: status-recalled })
          )
          true
        )
        false
      )
    false
  )
)

;; Read-Only Functions
(define-read-only (get-component (component-id uint))
  (ok (map-get? components component-id))
)

(define-read-only (get-component-history (component-id uint) (event-id uint))
  (ok (map-get? component-history { component-id: component-id, event-id: event-id }))
)

(define-read-only (get-event-count (component-id uint))
  (ok (default-to u0 (map-get? component-event-count component-id)))
)

(define-read-only (verify-authenticity (component-id uint))
  (match (map-get? components component-id)
    component
      (ok {
        is-authentic: true,
        manufacturer: (get manufacturer component),
        quality-certified: (get quality-certified component),
        recall-status: (get recall-flag component),
        current-status: (get status component)
      })
    (ok { is-authentic: false, manufacturer: contract-owner, quality-certified: false, recall-status: false, current-status: u0 })
  )
)

(define-read-only (get-batch-components (batch-number (string-ascii 50)))
  (ok (map-get? batch-components batch-number))
)

(define-read-only (owns-component (owner principal) (component-id uint))
  (ok (default-to false (map-get? ownership-records { owner: owner, component-id: component-id })))
)