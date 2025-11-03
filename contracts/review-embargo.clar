(define-constant ERR_NOT_AUTHORIZED (err u400))
(define-constant ERR_EMBARGO_NOT_FOUND (err u401))
(define-constant ERR_ALREADY_COMMITTED (err u402))
(define-constant ERR_EMBARGO_ENDED (err u403))
(define-constant ERR_EMBARGO_ACTIVE (err u404))
(define-constant ERR_COMMITMENT_NOT_FOUND (err u405))
(define-constant ERR_ALREADY_REVEALED (err u406))
(define-constant ERR_INVALID_REVEAL (err u407))

(define-data-var next-embargo-id uint u1)

(define-map embargos
  { embargo-id: uint }
  {
    paper-id: uint,
    creator: principal,
    embargo-end-height: uint,
    total-commitments: uint,
    total-reveals: uint,
    status: (string-ascii 20)
  }
)

(define-map paper-embargos
  { paper-id: uint }
  { embargo-id: uint, active: bool }
)

(define-map review-commitments
  { embargo-id: uint, reviewer: principal }
  {
    commitment-hash: (buff 32),
    committed-at: uint,
    revealed: bool,
    reveal-hash: (buff 32)
  }
)

(define-public (create-embargo (paper-id uint) (embargo-duration uint))
  (let
    (
      (embargo-id (var-get next-embargo-id))
      (end-height (+ stacks-block-height embargo-duration))
    )
    (asserts! (is-none (map-get? paper-embargos { paper-id: paper-id })) ERR_ALREADY_COMMITTED)
    (asserts! (> embargo-duration u0) ERR_NOT_AUTHORIZED)
    
    (map-set embargos
      { embargo-id: embargo-id }
      {
        paper-id: paper-id,
        creator: tx-sender,
        embargo-end-height: end-height,
        total-commitments: u0,
        total-reveals: u0,
        status: "active"
      }
    )
    
    (map-set paper-embargos
      { paper-id: paper-id }
      { embargo-id: embargo-id, active: true }
    )
    
    (var-set next-embargo-id (+ embargo-id u1))
    (ok embargo-id)
  )
)

(define-public (commit-review (embargo-id uint) (commitment-hash (buff 32)))
  (let
    (
      (embargo (unwrap! (map-get? embargos { embargo-id: embargo-id }) ERR_EMBARGO_NOT_FOUND))
      (reviewer tx-sender)
    )
    (asserts! (is-eq (get status embargo) "active") ERR_EMBARGO_ENDED)
    (asserts! (<= stacks-block-height (get embargo-end-height embargo)) ERR_EMBARGO_ENDED)
    (asserts! (is-none (map-get? review-commitments { embargo-id: embargo-id, reviewer: reviewer })) ERR_ALREADY_COMMITTED)
    
    (map-set review-commitments
      { embargo-id: embargo-id, reviewer: reviewer }
      {
        commitment-hash: commitment-hash,
        committed-at: stacks-block-height,
        revealed: false,
        reveal-hash: 0x0000000000000000000000000000000000000000000000000000000000000000
      }
    )
    
    (map-set embargos
      { embargo-id: embargo-id }
      (merge embargo { total-commitments: (+ (get total-commitments embargo) u1) })
    )
    
    (ok true)
  )
)

(define-public (reveal-review (embargo-id uint) (review-content (buff 32)))
  (let
    (
      (embargo (unwrap! (map-get? embargos { embargo-id: embargo-id }) ERR_EMBARGO_NOT_FOUND))
      (reviewer tx-sender)
      (commitment (unwrap! (map-get? review-commitments { embargo-id: embargo-id, reviewer: reviewer }) ERR_COMMITMENT_NOT_FOUND))
    )
    (asserts! (> stacks-block-height (get embargo-end-height embargo)) ERR_EMBARGO_ACTIVE)
    (asserts! (not (get revealed commitment)) ERR_ALREADY_REVEALED)
    (asserts! (is-eq (get commitment-hash commitment) (sha256 review-content)) ERR_INVALID_REVEAL)
    
    (map-set review-commitments
      { embargo-id: embargo-id, reviewer: reviewer }
      (merge commitment { revealed: true, reveal-hash: review-content })
    )
    
    (map-set embargos
      { embargo-id: embargo-id }
      (merge embargo { total-reveals: (+ (get total-reveals embargo) u1) })
    )
    
    (ok true)
  )
)

(define-read-only (get-embargo (embargo-id uint))
  (map-get? embargos { embargo-id: embargo-id })
)

(define-read-only (get-paper-embargo (paper-id uint))
  (map-get? paper-embargos { paper-id: paper-id })
)

(define-read-only (get-commitment (embargo-id uint) (reviewer principal))
  (map-get? review-commitments { embargo-id: embargo-id, reviewer: reviewer })
)

(define-read-only (is-embargo-active (embargo-id uint))
  (match (map-get? embargos { embargo-id: embargo-id })
    embargo (<= stacks-block-height (get embargo-end-height embargo))
    false
  )
)

(define-read-only (get-embargo-stats (embargo-id uint))
  (match (map-get? embargos { embargo-id: embargo-id })
    embargo
    (some {
      total-commitments: (get total-commitments embargo),
      total-reveals: (get total-reveals embargo),
      reveal-rate: (if (> (get total-commitments embargo) u0)
        (/ (* (get total-reveals embargo) u100) (get total-commitments embargo))
        u0),
      blocks-remaining: (if (> (get embargo-end-height embargo) stacks-block-height)
        (- (get embargo-end-height embargo) stacks-block-height)
        u0)
    })
    none
  )
)
