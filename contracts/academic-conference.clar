(define-constant ERR_NOT_AUTHORIZED (err u200))
(define-constant ERR_CONFERENCE_NOT_FOUND (err u201))
(define-constant ERR_SUBMISSION_DEADLINE_PASSED (err u202))
(define-constant ERR_ALREADY_SUBMITTED (err u203))
(define-constant ERR_PAPER_NOT_FOUND (err u204))
(define-constant ERR_CERTIFICATE_ALREADY_CLAIMED (err u205))

(define-non-fungible-token conference-certificate uint)

(define-data-var next-conference-id uint u1)
(define-data-var next-certificate-id uint u1)

(define-map conferences
  { conference-id: uint }
  {
    organizer: principal,
    title: (string-ascii 100),
    submission-deadline: uint,
    acceptance-rate: uint,
    total-submissions: uint,
    accepted-papers: uint,
    status: (string-ascii 20)
  }
)

(define-map conference-submissions
  { conference-id: uint, paper-id: uint }
  {
    author: principal,
    submission-timestamp: uint,
    accepted: bool,
    certificate-claimed: bool
  }
)

(define-map certificates
  { certificate-id: uint }
  {
    conference-id: uint,
    recipient: principal,
    achievement-type: (string-ascii 50),
    issued-at: uint
  }
)

(define-public (create-conference (title (string-ascii 100)) (submission-deadline uint) (acceptance-rate uint))
  (let
    ((conference-id (var-get next-conference-id)))
    (asserts! (> submission-deadline stacks-block-height) ERR_SUBMISSION_DEADLINE_PASSED)
    (asserts! (and (>= acceptance-rate u1) (<= acceptance-rate u100)) ERR_NOT_AUTHORIZED)
    
    (map-set conferences
      { conference-id: conference-id }
      {
        organizer: tx-sender,
        title: title,
        submission-deadline: submission-deadline,
        acceptance-rate: acceptance-rate,
        total-submissions: u0,
        accepted-papers: u0,
        status: "open"
      }
    )
    (var-set next-conference-id (+ conference-id u1))
    (ok conference-id)
  )
)

(define-public (submit-to-conference (conference-id uint) (paper-id uint))
  (let
    (
      (conference (unwrap! (map-get? conferences { conference-id: conference-id }) ERR_CONFERENCE_NOT_FOUND))
      (submitter tx-sender)
    )
    (asserts! (<= stacks-block-height (get submission-deadline conference)) ERR_SUBMISSION_DEADLINE_PASSED)
    (asserts! (is-eq (get status conference) "open") ERR_NOT_AUTHORIZED)
    (asserts! (is-none (map-get? conference-submissions { conference-id: conference-id, paper-id: paper-id })) ERR_ALREADY_SUBMITTED)
    
    (map-set conference-submissions
      { conference-id: conference-id, paper-id: paper-id }
      {
        author: submitter,
        submission-timestamp: stacks-block-height,
        accepted: false,
        certificate-claimed: false
      }
    )
    
    (map-set conferences
      { conference-id: conference-id }
      (merge conference { total-submissions: (+ (get total-submissions conference) u1) })
    )
    (ok true)
  )
)

(define-public (accept-paper (conference-id uint) (paper-id uint))
  (let
    (
      (conference (unwrap! (map-get? conferences { conference-id: conference-id }) ERR_CONFERENCE_NOT_FOUND))
      (submission (unwrap! (map-get? conference-submissions { conference-id: conference-id, paper-id: paper-id }) ERR_PAPER_NOT_FOUND))
    )
    (asserts! (is-eq tx-sender (get organizer conference)) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get status conference) "open") ERR_NOT_AUTHORIZED)
    
    (map-set conference-submissions
      { conference-id: conference-id, paper-id: paper-id }
      (merge submission { accepted: true })
    )
    
    (map-set conferences
      { conference-id: conference-id }
      (merge conference { accepted-papers: (+ (get accepted-papers conference) u1) })
    )
    (ok true)
  )
)

(define-public (claim-certificate (conference-id uint) (paper-id uint))
  (let
    (
      (certificate-id (var-get next-certificate-id))
      (submission (unwrap! (map-get? conference-submissions { conference-id: conference-id, paper-id: paper-id }) ERR_PAPER_NOT_FOUND))
      (claimant tx-sender)
    )
    (asserts! (is-eq claimant (get author submission)) ERR_NOT_AUTHORIZED)
    (asserts! (get accepted submission) ERR_NOT_AUTHORIZED)
    (asserts! (not (get certificate-claimed submission)) ERR_CERTIFICATE_ALREADY_CLAIMED)
    
    (try! (nft-mint? conference-certificate certificate-id claimant))
    
    (map-set certificates
      { certificate-id: certificate-id }
      {
        conference-id: conference-id,
        recipient: claimant,
        achievement-type: "paper-acceptance",
        issued-at: stacks-block-height
      }
    )
    
    (map-set conference-submissions
      { conference-id: conference-id, paper-id: paper-id }
      (merge submission { certificate-claimed: true })
    )
    
    (var-set next-certificate-id (+ certificate-id u1))
    (ok certificate-id)
  )
)

(define-read-only (get-conference (conference-id uint))
  (map-get? conferences { conference-id: conference-id })
)

(define-read-only (get-submission-status (conference-id uint) (paper-id uint))
  (map-get? conference-submissions { conference-id: conference-id, paper-id: paper-id })
)

(define-read-only (get-certificate (certificate-id uint))
  (map-get? certificates { certificate-id: certificate-id })
)

(define-read-only (get-certificate-owner (certificate-id uint))
  (nft-get-owner? conference-certificate certificate-id)
)
