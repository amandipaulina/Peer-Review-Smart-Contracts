(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_PAPER_NOT_FOUND (err u101))
(define-constant ERR_REVIEW_NOT_FOUND (err u102))
(define-constant ERR_ALREADY_REVIEWED (err u103))
(define-constant ERR_INSUFFICIENT_BALANCE (err u104))
(define-constant ERR_INVALID_RATING (err u105))
(define-constant ERR_PAPER_NOT_ACTIVE (err u106))
(define-constant ERR_SELF_REVIEW (err u107))
(define-constant ERR_INVALID_QUALITY_VOTE (err u108))
(define-constant ERR_CANNOT_VOTE_OWN_REVIEW (err u109))
(define-constant ERR_ALREADY_VOTED_ON_REVIEW (err u110))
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

(define-map review-quality-votes
  { review-id: uint, voter: principal }
  { vote: uint, timestamp: uint }
)

(define-map review-quality-scores
  { review-id: uint }
  { 
    total-votes: uint,
    total-score: uint,
    average-quality: uint,
    helpful-votes: uint
  }
)

(define-public (vote-review-quality (review-id uint) (quality-vote uint))
  (let
    (
      (voter tx-sender)
      (review (unwrap! (map-get? reviews { review-id: review-id }) ERR_REVIEW_NOT_FOUND))
      (current-quality (default-to 
        { total-votes: u0, total-score: u0, average-quality: u0, helpful-votes: u0 }
        (map-get? review-quality-scores { review-id: review-id })))
    )
    (asserts! (and (>= quality-vote u1) (<= quality-vote u5)) ERR_INVALID_QUALITY_VOTE)
    (asserts! (not (is-eq voter (get reviewer review))) ERR_CANNOT_VOTE_OWN_REVIEW)
    (asserts! (is-none (map-get? review-quality-votes { review-id: review-id, voter: voter })) ERR_ALREADY_VOTED_ON_REVIEW)
    
    (map-set review-quality-votes
      { review-id: review-id, voter: voter }
      { vote: quality-vote, timestamp: stacks-block-height }
    )
    
    (let
      (
        (new-total-votes (+ (get total-votes current-quality) u1))
        (new-total-score (+ (get total-score current-quality) quality-vote))
        (new-average (/ new-total-score new-total-votes))
        (new-helpful-votes (if (>= quality-vote u4) 
          (+ (get helpful-votes current-quality) u1) 
          (get helpful-votes current-quality)))
      )
      (map-set review-quality-scores
        { review-id: review-id }
        {
          total-votes: new-total-votes,
          total-score: new-total-score,
          average-quality: new-average,
          helpful-votes: new-helpful-votes
        }
      )
      
      (let
        (
          (reviewer (get reviewer review))
          (current-stats (default-to 
            { total-reviews: u0, total-earned: u0, reputation-score: u0 }
            (map-get? reviewer-stats { reviewer: reviewer })))
          (quality-bonus (if (>= quality-vote u4) u5 u0))
        )
        (map-set reviewer-stats
          { reviewer: reviewer }
          (merge current-stats
            { reputation-score: (+ (get reputation-score current-stats) quality-bonus) }
          )
        )
      )
    )
    
    (ok true)
  )
)

(define-read-only (get-review-quality (review-id uint))
  (map-get? review-quality-scores { review-id: review-id })
)

(define-read-only (get-quality-vote (review-id uint) (voter principal))
  (map-get? review-quality-votes { review-id: review-id, voter: voter })
)

(define-read-only (has-voted-on-review (review-id uint) (voter principal))
  (is-some (map-get? review-quality-votes { review-id: review-id, voter: voter }))
)

(define-map paper-milestones
  { paper-id: uint }
  { 
    required-reviews: uint,
    milestone-reward: uint,
    completed: bool,
    completion-timestamp: uint
  }
)

(define-map milestone-achievements
  { paper-id: uint }
  { 
    achieved: bool,
    achievement-block: uint,
    bonus-distributed: bool
  }
)

(define-public (set-paper-milestone (paper-id uint) (required-reviews uint) (milestone-reward uint))
  (let
    (
      (paper (unwrap! (map-get? papers { paper-id: paper-id }) ERR_PAPER_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get author paper)) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get status paper) "active") ERR_PAPER_NOT_ACTIVE)
    (asserts! (>= (get reward-pool paper) milestone-reward) ERR_INSUFFICIENT_BALANCE)
    (asserts! (>= required-reviews u1) ERR_INVALID_RATING)
    
    (map-set paper-milestones
      { paper-id: paper-id }
      {
        required-reviews: required-reviews,
        milestone-reward: milestone-reward,
        completed: false,
        completion-timestamp: u0
      }
    )
    
    (map-set papers
      { paper-id: paper-id }
      (merge paper { reward-pool: (- (get reward-pool paper) milestone-reward) })
    )
    
    (ok true)
  )
)

(define-private (check-milestone-completion (paper-id uint))
  (let
    (
      (paper (map-get? papers { paper-id: paper-id }))
      (milestone (map-get? paper-milestones { paper-id: paper-id }))
    )
    (match paper
      paper-data
      (match milestone
        milestone-data
        (if (and 
              (>= (get review-count paper-data) (get required-reviews milestone-data))
              (not (get completed milestone-data)))
          (begin
            (map-set paper-milestones
              { paper-id: paper-id }
              (merge milestone-data { 
                completed: true, 
                completion-timestamp: stacks-block-height 
              })
            )
            (map-set milestone-achievements
              { paper-id: paper-id }
              { 
                achieved: true, 
                achievement-block: stacks-block-height,
                bonus-distributed: false
              }
            )
            true
          )
          true
        )
        true
      )
      true
    )
  )
)

(define-public (claim-milestone-bonus (paper-id uint))
  (let
    (
      (paper (unwrap! (map-get? papers { paper-id: paper-id }) ERR_PAPER_NOT_FOUND))
      (milestone (unwrap! (map-get? paper-milestones { paper-id: paper-id }) ERR_PAPER_NOT_FOUND))
      (achievement (unwrap! (map-get? milestone-achievements { paper-id: paper-id }) ERR_PAPER_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get author paper)) ERR_NOT_AUTHORIZED)
    (asserts! (get completed milestone) ERR_PAPER_NOT_ACTIVE)
    (asserts! (not (get bonus-distributed achievement)) ERR_ALREADY_REVIEWED)
  
    (try! (ft-mint? review-token (get milestone-reward milestone) (get author paper)))
    
    (map-set milestone-achievements
      { paper-id: paper-id }
      (merge achievement { bonus-distributed: true })
    )
    
    (ok true)
  )
)

(define-read-only (get-paper-milestone (paper-id uint))
  (map-get? paper-milestones { paper-id: paper-id })
)

(define-read-only (get-milestone-progress (paper-id uint))
  (let
    (
      (paper (map-get? papers { paper-id: paper-id }))
      (milestone (map-get? paper-milestones { paper-id: paper-id }))
    )
    (match paper
      paper-data
      (match milestone
        milestone-data
        (some {
          current-reviews: (get review-count paper-data),
          required-reviews: (get required-reviews milestone-data),
          progress-percentage: (/ (* (get review-count paper-data) u100) (get required-reviews milestone-data)),
          completed: (get completed milestone-data)
        })
        none
      )
      none
    )
  )
)