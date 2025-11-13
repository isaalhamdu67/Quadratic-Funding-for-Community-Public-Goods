(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_PROJECT_NOT_FOUND (err u101))
(define-constant ERR_ROUND_NOT_ACTIVE (err u102))
(define-constant ERR_INSUFFICIENT_FUNDS (err u103))
(define-constant ERR_ALREADY_EXISTS (err u104))
(define-constant ERR_ROUND_ENDED (err u105))
(define-constant ERR_INVALID_AMOUNT (err u106))

(define-constant ERR_MILESTONE_NOT_FOUND (err u202))
(define-constant ERR_ALREADY_COMPLETED (err u203))
(define-constant ERR_INVALID_PERCENTAGE (err u204))
(define-constant ERR_NO_FUNDS (err u205))

(define-constant REPUTATION_DECAY_RATE u5)
(define-constant REPUTATION_MILESTONE_BONUS u100)
(define-constant ERR_REPUTATION_NOT_FOUND (err u206))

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


(define-map project-milestones
  { project-id: uint }
  {
    total-milestones: uint,
    completed-milestones: uint,
    total-locked: uint,
    total-released: uint,
    creator: principal
  }
)

(define-map milestones
  { project-id: uint, milestone-id: uint }
  {
    description: (string-ascii 100),
    unlock-percentage: uint,
    completed: bool,
    completion-height: uint
  }
)

(define-public (setup-milestones (project-id uint) (milestone-data (list 5 { desc: (string-ascii 100), pct: uint })))
  (let (
    (total-pct (fold + (map get-pct milestone-data) u0))
  )
    (asserts! (is-eq total-pct u100) ERR_INVALID_PERCENTAGE)
    (map-set project-milestones
      { project-id: project-id }
      {
        total-milestones: (len milestone-data),
        completed-milestones: u0,
        total-locked: u0,
        total-released: u0,
        creator: tx-sender
      }
    )
    (ok (fold setup-milestone milestone-data { pid: project-id, mid: u0 }))
  )
)

(define-private (get-pct (m { desc: (string-ascii 100), pct: uint }))
  (get pct m)
)

(define-private (setup-milestone (m { desc: (string-ascii 100), pct: uint }) (state { pid: uint, mid: uint }))
  (let ((new-mid (+ (get mid state) u1)))
    (map-set milestones
      { project-id: (get pid state), milestone-id: new-mid }
      {
        description: (get desc m),
        unlock-percentage: (get pct m),
        completed: false,
        completion-height: u0
      }
    )
    { pid: (get pid state), mid: new-mid }
  )
)

(define-public (complete-milestone (project-id uint) (milestone-id uint))
  (let (
    (pm (unwrap! (map-get? project-milestones { project-id: project-id }) ERR_PROJECT_NOT_FOUND))
    (m (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) ERR_MILESTONE_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender (get creator pm)) ERR_UNAUTHORIZED)
    (asserts! (not (get completed m)) ERR_ALREADY_COMPLETED)
    (map-set milestones
      { project-id: project-id, milestone-id: milestone-id }
      (merge m { completed: true, completion-height: stacks-block-height })
    )
    (map-set project-milestones
      { project-id: project-id }
      (merge pm { completed-milestones: (+ (get completed-milestones pm) u1) })
    )
    (ok true)
  )
)

(define-read-only (get-milestone-status (project-id uint) (milestone-id uint))
  (map-get? milestones { project-id: project-id, milestone-id: milestone-id })
)

(define-read-only (get-project-milestone-info (project-id uint))
  (map-get? project-milestones { project-id: project-id })
)

(define-map project-reputation
  { project-id: uint }
  {
    score: uint,
    last-update-height: uint,
    total-milestones-completed: uint,
    on-time-completions: uint,
    late-completions: uint
  }
)

(define-private (calculate-decay (current-score uint) (blocks-elapsed uint))
  (let ((decay-amount (/ (* blocks-elapsed REPUTATION_DECAY_RATE) u1000)))
    (if (> decay-amount current-score)
      u0
      (- current-score decay-amount)
    )
  )
)

(define-public (update-reputation (project-id uint) (on-time bool))
  (let (
    (existing-rep (map-get? project-reputation { project-id: project-id }))
    (base-rep (if (is-some existing-rep)
                (unwrap-panic existing-rep)
                { score: u0, last-update-height: stacks-block-height, total-milestones-completed: u0, on-time-completions: u0, late-completions: u0 }))
    (blocks-elapsed (- stacks-block-height (get last-update-height base-rep)))
    (decayed-score (calculate-decay (get score base-rep) blocks-elapsed))
    (new-score (+ decayed-score REPUTATION_MILESTONE_BONUS))
  )
    (map-set project-reputation
      { project-id: project-id }
      {
        score: new-score,
        last-update-height: stacks-block-height,
        total-milestones-completed: (+ (get total-milestones-completed base-rep) u1),
        on-time-completions: (if on-time (+ (get on-time-completions base-rep) u1) (get on-time-completions base-rep)),
        late-completions: (if on-time (get late-completions base-rep) (+ (get late-completions base-rep) u1))
      }
    )
    (ok new-score)
  )
)

(define-public (trigger-reputation-decay (project-id uint))
  (let (
    (rep (unwrap! (map-get? project-reputation { project-id: project-id }) ERR_REPUTATION_NOT_FOUND))
    (blocks-elapsed (- stacks-block-height (get last-update-height rep)))
    (decayed-score (calculate-decay (get score rep) blocks-elapsed))
  )
    (map-set project-reputation
      { project-id: project-id }
      (merge rep { score: decayed-score, last-update-height: stacks-block-height })
    )
    (ok decayed-score)
  )
)

(define-read-only (get-reputation (project-id uint))
  (let (
    (rep (unwrap! (map-get? project-reputation { project-id: project-id }) ERR_REPUTATION_NOT_FOUND))
    (blocks-elapsed (- stacks-block-height (get last-update-height rep)))
    (current-score (calculate-decay (get score rep) blocks-elapsed))
  )
    (ok {
      current-score: current-score,
      total-completed: (get total-milestones-completed rep),
      on-time-rate: (if (> (get total-milestones-completed rep) u0)
                      (/ (* (get on-time-completions rep) u100) (get total-milestones-completed rep))
                      u0)
    })
  )
)