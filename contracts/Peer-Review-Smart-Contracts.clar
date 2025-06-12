(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_PAPER_NOT_FOUND (err u101))
(define-constant ERR_REVIEW_NOT_FOUND (err u102))
(define-constant ERR_ALREADY_REVIEWED (err u103))
(define-constant ERR_INSUFFICIENT_BALANCE (err u104))
(define-constant ERR_INVALID_RATING (err u105))
(define-constant ERR_PAPER_NOT_ACTIVE (err u106))
(define-constant ERR_SELF_REVIEW (err u107))

(define-fungible-token review-token)

(define-data-var next-paper-id uint u1)
(define-data-var next-review-id uint u1)
(define-data-var review-reward uint u100)

(define-map papers
  { paper-id: uint }
  {
    author: principal,
    title: (string-ascii 100),
    abstract: (string-ascii 500),
    status: (string-ascii 20),
    reward-pool: uint,
    review-count: uint,
    average-rating: uint
  }
)

(define-map reviews
  { review-id: uint }
  {
    paper-id: uint,
    reviewer: principal,
    rating: uint,
    feedback: (string-ascii 1000),
    timestamp: uint,
    reward-earned: uint
  }
)

(define-map paper-reviewers
  { paper-id: uint, reviewer: principal }
  { reviewed: bool }
)

(define-map reviewer-stats
  { reviewer: principal }
  {
    total-reviews: uint,
    total-earned: uint,
    reputation-score: uint
  }
)

(define-map author-stats
  { author: principal }
  {
    papers-submitted: uint,
    total-spent: uint,
    average-paper-rating: uint
  }
)

(define-public (submit-paper (title (string-ascii 100)) (abstract (string-ascii 500)) (reward-pool uint))
  (let
    (
      (paper-id (var-get next-paper-id))
      (author tx-sender)
    )
    (try! (ft-mint? review-token reward-pool author))
    (map-set papers
      { paper-id: paper-id }
      {
        author: author,
        title: title,
        abstract: abstract,
        status: "active",
        reward-pool: reward-pool,
        review-count: u0,
        average-rating: u0
      }
    )
    (map-set author-stats
      { author: author }
      (merge
        (default-to
          { papers-submitted: u0, total-spent: u0, average-paper-rating: u0 }
          (map-get? author-stats { author: author })
        )
        {
          papers-submitted: (+ (get papers-submitted (default-to { papers-submitted: u0, total-spent: u0, average-paper-rating: u0 } (map-get? author-stats { author: author }))) u1),
          total-spent: (+ (get total-spent (default-to { papers-submitted: u0, total-spent: u0, average-paper-rating: u0 } (map-get? author-stats { author: author }))) reward-pool)
        }
      )
    )
    (var-set next-paper-id (+ paper-id u1))
    (ok paper-id)
  )
)

(define-public (submit-review (paper-id uint) (rating uint) (feedback (string-ascii 1000)))
  (let
    (
      (review-id (var-get next-review-id))
      (reviewer tx-sender)
      (paper (unwrap! (map-get? papers { paper-id: paper-id }) ERR_PAPER_NOT_FOUND))
      (current-reward (var-get review-reward))
    )
    (asserts! (and (>= rating u1) (<= rating u5)) ERR_INVALID_RATING)
    (asserts! (is-eq (get status paper) "active") ERR_PAPER_NOT_ACTIVE)
    (asserts! (not (is-eq reviewer (get author paper))) ERR_SELF_REVIEW)
    (asserts! (is-none (map-get? paper-reviewers { paper-id: paper-id, reviewer: reviewer })) ERR_ALREADY_REVIEWED)
    (asserts! (>= (get reward-pool paper) current-reward) ERR_INSUFFICIENT_BALANCE)
    
    (map-set reviews
      { review-id: review-id }
      {
        paper-id: paper-id,
        reviewer: reviewer,
        rating: rating,
        feedback: feedback,
        timestamp: stacks-block-height,
        reward-earned: current-reward
      }
    )
    
    (map-set paper-reviewers
      { paper-id: paper-id, reviewer: reviewer }
      { reviewed: true }
    )
    
    (let
      (
        (new-review-count (+ (get review-count paper) u1))
        (current-total-rating (* (get average-rating paper) (get review-count paper)))
        (new-average-rating (/ (+ current-total-rating rating) new-review-count))
      )
      (map-set papers
        { paper-id: paper-id }
        (merge paper
          {
            review-count: new-review-count,
            average-rating: new-average-rating,
            reward-pool: (- (get reward-pool paper) current-reward)
          }
        )
      )
    )
    
    (try! (ft-mint? review-token current-reward reviewer))
    
    (map-set reviewer-stats
      { reviewer: reviewer }
      (merge
        (default-to
          { total-reviews: u0, total-earned: u0, reputation-score: u0 }
          (map-get? reviewer-stats { reviewer: reviewer })
        )
        {
          total-reviews: (+ (get total-reviews (default-to { total-reviews: u0, total-earned: u0, reputation-score: u0 } (map-get? reviewer-stats { reviewer: reviewer }))) u1),
          total-earned: (+ (get total-earned (default-to { total-reviews: u0, total-earned: u0, reputation-score: u0 } (map-get? reviewer-stats { reviewer: reviewer }))) current-reward),
          reputation-score: (+ (get reputation-score (default-to { total-reviews: u0, total-earned: u0, reputation-score: u0 } (map-get? reviewer-stats { reviewer: reviewer }))) u10)
        }
      )
    )
    
    (var-set next-review-id (+ review-id u1))
    (ok review-id)
  )
)

(define-public (close-paper (paper-id uint))
  (let
    (
      (paper (unwrap! (map-get? papers { paper-id: paper-id }) ERR_PAPER_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get author paper)) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get status paper) "active") ERR_PAPER_NOT_ACTIVE)
    
    (map-set papers
      { paper-id: paper-id }
      (merge paper { status: "closed" })
    )
    
    (if (> (get reward-pool paper) u0)
      (try! (ft-mint? review-token (get reward-pool paper) (get author paper)))
      true
    )
    
    (ok true)
  )
)

(define-public (set-review-reward (new-reward uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (var-set review-reward new-reward)
    (ok true)
  )
)

(define-public (transfer-tokens (amount uint) (recipient principal))
  (ft-transfer? review-token amount tx-sender recipient)
)

(define-read-only (get-paper (paper-id uint))
  (map-get? papers { paper-id: paper-id })
)

(define-read-only (get-review (review-id uint))
  (map-get? reviews { review-id: review-id })
)

(define-read-only (get-reviewer-stats (reviewer principal))
  (map-get? reviewer-stats { reviewer: reviewer })
)

(define-read-only (get-author-stats (author principal))
  (map-get? author-stats { author: author })
)

(define-read-only (has-reviewed (paper-id uint) (reviewer principal))
  (is-some (map-get? paper-reviewers { paper-id: paper-id, reviewer: reviewer }))
)

(define-read-only (get-token-balance (account principal))
  (ft-get-balance review-token account)
)

(define-read-only (get-total-supply)
  (ft-get-supply review-token)
)

(define-read-only (get-current-reward)
  (var-get review-reward)
)

(define-read-only (get-next-paper-id)
  (var-get next-paper-id)
)

(define-read-only (get-next-review-id)
  (var-get next-review-id)
)
