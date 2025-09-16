(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_PROJECT_NOT_FOUND (err u101))
(define-constant ERR_ROUND_NOT_ACTIVE (err u102))
(define-constant ERR_INSUFFICIENT_FUNDS (err u103))
(define-constant ERR_ALREADY_EXISTS (err u104))
(define-constant ERR_ROUND_ENDED (err u105))
(define-constant ERR_INVALID_AMOUNT (err u106))

(define-data-var total-matching-pool uint u0)
(define-data-var current-round-id uint u0)
(define-data-var round-end-height uint u0)
(define-data-var round-active bool false)

(define-map projects
  { project-id: uint }
  {
    creator: principal,
    title: (string-ascii 50),
    description: (string-ascii 200),
    total-raised: uint,
    contributor-count: uint,
    matching-received: uint,
    created-at: uint
  }
)

(define-map contributions
  { project-id: uint, contributor: principal }
  { amount: uint }
)

(define-map project-contributors
  { project-id: uint }
  { contributors: (list 100 principal) }
)

(define-map round-stats
  { round-id: uint }
  {
    total-projects: uint,
    total-contributions: uint,
    matching-pool: uint,
    start-height: uint,
    end-height: uint
  }
)

(define-private (calculate-matching (contributors-count uint) (total-raised uint))
  (let ((scaled-contributors (* contributors-count u1000)))
    (/ (* scaled-contributors total-raised) u1000)
  )
)

(define-public (start-round (duration uint) (matching-pool uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (not (var-get round-active)) (err u107))
    (try! (stx-transfer? matching-pool tx-sender (as-contract tx-sender)))
    (var-set total-matching-pool matching-pool)
    (var-set current-round-id (+ (var-get current-round-id) u1))
    (var-set round-end-height (+ stacks-block-height duration))
    (var-set round-active true)
    (map-set round-stats 
      { round-id: (var-get current-round-id) }
      {
        total-projects: u0,
        total-contributions: u0,
        matching-pool: matching-pool,
        start-height: stacks-block-height,
        end-height: (+ stacks-block-height duration)
      }
    )
    (ok (var-get current-round-id))
  )
)

(define-public (create-project (title (string-ascii 50)) (description (string-ascii 200)))
  (let ((project-id (+ (var-get current-round-id) u1)))
    (asserts! (var-get round-active) ERR_ROUND_NOT_ACTIVE)
    (asserts! (< stacks-block-height (var-get round-end-height)) ERR_ROUND_ENDED)
    (asserts! (is-none (map-get? projects { project-id: project-id })) ERR_ALREADY_EXISTS)
    (map-set projects 
      { project-id: project-id }
      {
        creator: tx-sender,
        title: title,
        description: description,
        total-raised: u0,
        contributor-count: u0,
        matching-received: u0,
        created-at: stacks-block-height
      }
    )
    (map-set project-contributors { project-id: project-id } { contributors: (list) })
    (ok project-id)
  )
)

(define-public (contribute (project-id uint) (amount uint))
  (let (
    (project (unwrap! (map-get? projects { project-id: project-id }) ERR_PROJECT_NOT_FOUND))
    (existing-contribution (default-to u0 (get amount (map-get? contributions { project-id: project-id, contributor: tx-sender }))))
    (contributors (default-to (list) (get contributors (map-get? project-contributors { project-id: project-id }))))
  )
    (asserts! (var-get round-active) ERR_ROUND_NOT_ACTIVE)
    (asserts! (< stacks-block-height (var-get round-end-height)) ERR_ROUND_ENDED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set contributions 
      { project-id: project-id, contributor: tx-sender }
      { amount: (+ existing-contribution amount) }
    )
    (map-set projects 
      { project-id: project-id }
      (merge project {
        total-raised: (+ (get total-raised project) amount),
        contributor-count: (if (is-eq existing-contribution u0)
                            (+ (get contributor-count project) u1)
                            (get contributor-count project))
      })
    )
    (if (is-eq existing-contribution u0)
      (map-set project-contributors 
        { project-id: project-id }
        { contributors: (unwrap! (as-max-len? (append contributors tx-sender) u100) (err u108)) }
      )
      true
    )
    (ok amount)
  )
)

(define-public (finalize-round)
  (let ((round-id (var-get current-round-id)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (var-get round-active) ERR_ROUND_NOT_ACTIVE)
    (asserts! (>= stacks-block-height (var-get round-end-height)) (err u109))
    (var-set round-active false)
    (distribute-matching-funds round-id)
  )
)

(define-private (distribute-matching-funds (round-id uint))
  (let ((matching-pool (var-get total-matching-pool)))
    (var-set total-matching-pool u0)
    (ok true)
  )
)

(define-public (withdraw-funds (project-id uint))
  (let ((project (unwrap! (map-get? projects { project-id: project-id }) ERR_PROJECT_NOT_FOUND)))
    (asserts! (is-eq tx-sender (get creator project)) ERR_UNAUTHORIZED)
    (asserts! (not (var-get round-active)) (err u110))
    (let ((total-amount (+ (get total-raised project) (get matching-received project))))
      (asserts! (> total-amount u0) ERR_INSUFFICIENT_FUNDS)
      (try! (as-contract (stx-transfer? total-amount tx-sender (get creator project))))
      (map-set projects 
        { project-id: project-id }
        (merge project { total-raised: u0, matching-received: u0 })
      )
      (ok total-amount)
    )
  )
)

(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

(define-read-only (get-contribution (project-id uint) (contributor principal))
  (map-get? contributions { project-id: project-id, contributor: contributor })
)

(define-read-only (get-round-info)
  {
    current-round: (var-get current-round-id),
    active: (var-get round-active),
    end-height: (var-get round-end-height),
    matching-pool: (var-get total-matching-pool),
    current-height: stacks-block-height
  }
)

(define-read-only (get-project-contributors (project-id uint))
  (map-get? project-contributors { project-id: project-id })
)

(define-read-only (calculate-project-matching (project-id uint))
  (let ((project (unwrap! (map-get? projects { project-id: project-id }) (err u404))))
    (ok (calculate-matching (get contributor-count project) (get total-raised project)))
  )
)
