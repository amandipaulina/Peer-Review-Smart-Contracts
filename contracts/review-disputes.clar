(define-constant ERR_NOT_AUTHORIZED (err u300))
(define-constant ERR_REVIEW_NOT_FOUND (err u301))
(define-constant ERR_DISPUTE_NOT_FOUND (err u302))
(define-constant ERR_ALREADY_DISPUTED (err u303))
(define-constant ERR_ALREADY_VOTED (err u304))
(define-constant ERR_INSUFFICIENT_STAKE (err u305))
(define-constant ERR_DISPUTE_CLOSED (err u306))
(define-constant ERR_DISPUTE_STILL_ACTIVE (err u307))
(define-constant ERR_CANNOT_VOTE_OWN_DISPUTE (err u308))

(define-data-var next-dispute-id uint u1)
(define-data-var dispute-stake-amount uint u50)
(define-data-var min-votes-required uint u3)

(define-map disputes
  { dispute-id: uint }
  {
    review-id: uint,
    paper-id: uint,
    initiator: principal,
    reason: (string-ascii 500),
    stake: uint,
    status: (string-ascii 20),
    votes-for: uint,
    votes-against: uint,
    created-at: uint,
    resolved-at: uint
  }
)

(define-map review-disputes
  { review-id: uint }
  { disputed: bool, dispute-id: uint }
)

(define-map dispute-votes
  { dispute-id: uint, voter: principal }
  { vote: bool, timestamp: uint }
)

(define-map dispute-resolutions
  { dispute-id: uint }
  {
    upheld: bool,
    stake-returned: bool,
    penalty-applied: bool
  }
)

(define-public (initiate-dispute (review-id uint) (paper-id uint) (reason (string-ascii 500)))
  (let
    (
      (dispute-id (var-get next-dispute-id))
      (initiator tx-sender)
      (stake (var-get dispute-stake-amount))
    )
    (asserts! (is-none (map-get? review-disputes { review-id: review-id })) ERR_ALREADY_DISPUTED)
    
    (map-set disputes
      { dispute-id: dispute-id }
      {
        review-id: review-id,
        paper-id: paper-id,
        initiator: initiator,
        reason: reason,
        stake: stake,
        status: "active",
        votes-for: u0,
        votes-against: u0,
        created-at: stacks-block-height,
        resolved-at: u0
      }
    )
    
    (map-set review-disputes
      { review-id: review-id }
      { disputed: true, dispute-id: dispute-id }
    )
    
    (var-set next-dispute-id (+ dispute-id u1))
    (ok dispute-id)
  )
)

(define-public (vote-on-dispute (dispute-id uint) (vote-for bool))
  (let
    (
      (voter tx-sender)
      (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR_DISPUTE_NOT_FOUND))
    )
    (asserts! (is-eq (get status dispute) "active") ERR_DISPUTE_CLOSED)
    (asserts! (not (is-eq voter (get initiator dispute))) ERR_CANNOT_VOTE_OWN_DISPUTE)
    (asserts! (is-none (map-get? dispute-votes { dispute-id: dispute-id, voter: voter })) ERR_ALREADY_VOTED)
    
    (map-set dispute-votes
      { dispute-id: dispute-id, voter: voter }
      { vote: vote-for, timestamp: stacks-block-height }
    )
    
    (map-set disputes
      { dispute-id: dispute-id }
      (merge dispute
        {
          votes-for: (if vote-for (+ (get votes-for dispute) u1) (get votes-for dispute)),
          votes-against: (if vote-for (get votes-against dispute) (+ (get votes-against dispute) u1))
        }
      )
    )
    
    (ok true)
  )
)

(define-public (resolve-dispute (dispute-id uint))
  (let
    (
      (dispute (unwrap! (map-get? disputes { dispute-id: dispute-id }) ERR_DISPUTE_NOT_FOUND))
      (total-votes (+ (get votes-for dispute) (get votes-against dispute)))
      (min-votes (var-get min-votes-required))
    )
    (asserts! (is-eq (get status dispute) "active") ERR_DISPUTE_CLOSED)
    (asserts! (>= total-votes min-votes) ERR_DISPUTE_STILL_ACTIVE)
    
    (let
      (
        (upheld (> (get votes-for dispute) (get votes-against dispute)))
      )
      (map-set disputes
        { dispute-id: dispute-id }
        (merge dispute
          {
            status: "resolved",
            resolved-at: stacks-block-height
          }
        )
      )
      
      (map-set dispute-resolutions
        { dispute-id: dispute-id }
        {
          upheld: upheld,
          stake-returned: false,
          penalty-applied: false
        }
      )
      
      (ok upheld)
    )
  )
)

(define-read-only (get-dispute (dispute-id uint))
  (map-get? disputes { dispute-id: dispute-id })
)

(define-read-only (get-review-dispute-status (review-id uint))
  (map-get? review-disputes { review-id: review-id })
)

(define-read-only (get-dispute-vote (dispute-id uint) (voter principal))
  (map-get? dispute-votes { dispute-id: dispute-id, voter: voter })
)

(define-read-only (has-voted-on-dispute (dispute-id uint) (voter principal))
  (is-some (map-get? dispute-votes { dispute-id: dispute-id, voter: voter }))
)

(define-read-only (get-dispute-resolution (dispute-id uint))
  (map-get? dispute-resolutions { dispute-id: dispute-id })
)

(define-read-only (get-dispute-stats (dispute-id uint))
  (match (map-get? disputes { dispute-id: dispute-id })
    dispute
    (some {
      total-votes: (+ (get votes-for dispute) (get votes-against dispute)),
      approval-rate: (if (> (+ (get votes-for dispute) (get votes-against dispute)) u0)
        (/ (* (get votes-for dispute) u100) (+ (get votes-for dispute) (get votes-against dispute)))
        u0),
      status: (get status dispute)
    })
    none
  )
)
