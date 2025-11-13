;; title: three-am-commit-coherence-scorer
;; version: 1.0.0
;; summary: Rates late-night commit message quality on a gibberish scale
;; description: Analyzes commit messages written during late-night hours (after midnight)
;;              and assigns coherence scores to track quality degradation patterns.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-commit (err u201))
(define-constant err-commit-exists (err u202))
(define-constant err-commit-not-found (err u203))
(define-constant err-invalid-hour (err u204))
(define-constant err-invalid-score (err u205))
(define-constant err-message-too-long (err u206))
(define-constant err-message-too-short (err u207))

;; Coherence thresholds
(define-constant gibberish-threshold u30)
(define-constant poor-threshold u50)
(define-constant acceptable-threshold u70)
(define-constant late-night-start u0)   ;; Midnight (00:00)
(define-constant late-night-end u6)      ;; 6 AM
(define-constant max-message-length u500)

;; data vars
(define-data-var total-commits-analyzed uint u0)
(define-data-var total-late-night-commits uint u0)
(define-data-var total-gibberish-commits uint u0)
(define-data-var contract-active bool true)

;; data maps
;; Store commit coherence records
(define-map commit-records
  { commit-hash: (string-ascii 40) }
  {
    developer: principal,
    timestamp: uint,
    hour: uint,
    coherence-score: uint,
    message-length: uint,
    is-late-night: bool,
    flagged-as-gibberish: bool
  }
)

;; Track developer coherence statistics
(define-map developer-coherence-stats
  { developer: principal }
  {
    total-commits: uint,
    late-night-commits: uint,
    average-coherence: uint,
    lowest-score: uint,
    highest-score: uint,
    gibberish-count: uint
  }
)

;; Track hourly statistics
(define-map hourly-stats
  { hour: uint }
  {
    commit-count: uint,
    average-coherence: uint,
    total-score: uint
  }
)

;; Track daily patterns
(define-map daily-patterns
  { day: uint }
  {
    total-commits: uint,
    late-night-count: uint,
    average-coherence: uint
  }
)

;; Flagged commits for review
(define-map flagged-commits
  { commit-hash: (string-ascii 40) }
  { reason: (string-ascii 100), flagged-at: uint }
)

;; public functions

;; Record a commit with coherence analysis
(define-public (record-commit 
  (commit-hash (string-ascii 40)) 
  (hour uint) 
  (message-length uint) 
  (coherence-score uint))
  (let
    (
      (caller tx-sender)
      (current-block stacks-block-height)
      (is-late (or (and (>= hour late-night-start) (<= hour late-night-end)) (is-eq hour u0)))
      (is-gibberish (<= coherence-score gibberish-threshold))
    )
    ;; Validate inputs
    (asserts! (var-get contract-active) (err u208))
    (asserts! (is-eq (len commit-hash) u40) err-invalid-commit)
    (asserts! (is-none (map-get? commit-records { commit-hash: commit-hash })) err-commit-exists)
    (asserts! (<= hour u23) err-invalid-hour)
    (asserts! (<= coherence-score u100) err-invalid-score)
    (asserts! (> message-length u0) err-message-too-short)
    (asserts! (<= message-length max-message-length) err-message-too-long)
    
    ;; Store commit record
    (map-set commit-records
      { commit-hash: commit-hash }
      {
        developer: caller,
        timestamp: current-block,
        hour: hour,
        coherence-score: coherence-score,
        message-length: message-length,
        is-late-night: is-late,
        flagged-as-gibberish: is-gibberish
      }
    )
    
    ;; Update developer stats
    (match (map-get? developer-coherence-stats { developer: caller })
      existing-stats
        (let
          (
            (new-total (+ (get total-commits existing-stats) u1))
            (new-late (if is-late (+ (get late-night-commits existing-stats) u1) (get late-night-commits existing-stats)))
            (new-gibberish (if is-gibberish (+ (get gibberish-count existing-stats) u1) (get gibberish-count existing-stats)))
            (new-lowest (if (< coherence-score (get lowest-score existing-stats)) coherence-score (get lowest-score existing-stats)))
            (new-highest (if (> coherence-score (get highest-score existing-stats)) coherence-score (get highest-score existing-stats)))
          )
          (map-set developer-coherence-stats
            { developer: caller }
            {
              total-commits: new-total,
              late-night-commits: new-late,
              average-coherence: (/ (+ (* (get average-coherence existing-stats) (get total-commits existing-stats)) coherence-score) new-total),
              lowest-score: new-lowest,
              highest-score: new-highest,
              gibberish-count: new-gibberish
            }
          )
        )
      ;; Initialize new developer stats
      (map-set developer-coherence-stats
        { developer: caller }
        {
          total-commits: u1,
          late-night-commits: (if is-late u1 u0),
          average-coherence: coherence-score,
          lowest-score: coherence-score,
          highest-score: coherence-score,
          gibberish-count: (if is-gibberish u1 u0)
        }
      )
    )
    
    ;; Update hourly stats
    (match (map-get? hourly-stats { hour: hour })
      existing-hourly
        (let
          (
            (new-count (+ (get commit-count existing-hourly) u1))
            (new-total-score (+ (get total-score existing-hourly) coherence-score))
          )
          (map-set hourly-stats
            { hour: hour }
            {
              commit-count: new-count,
              total-score: new-total-score,
              average-coherence: (/ new-total-score new-count)
            }
          )
        )
      ;; Initialize hourly stats
      (map-set hourly-stats
        { hour: hour }
        { commit-count: u1, total-score: coherence-score, average-coherence: coherence-score }
      )
    )
    
    ;; Update global counters
    (var-set total-commits-analyzed (+ (var-get total-commits-analyzed) u1))
    (if is-late
      (var-set total-late-night-commits (+ (var-get total-late-night-commits) u1))
      true
    )
    (if is-gibberish
      (var-set total-gibberish-commits (+ (var-get total-gibberish-commits) u1))
      true
    )
    
    ;; Auto-flag if gibberish
    (if is-gibberish
      (map-set flagged-commits
        { commit-hash: commit-hash }
        { reason: "Coherence score below threshold", flagged-at: current-block }
      )
      true
    )
    
    (ok true)
  )
)

;; Manually flag a commit for review
(define-public (flag-commit (commit-hash (string-ascii 40)) (reason (string-ascii 100)))
  (let
    (
      (commit-data (unwrap! (map-get? commit-records { commit-hash: commit-hash }) err-commit-not-found))
    )
    (map-set flagged-commits
      { commit-hash: commit-hash }
      { reason: reason, flagged-at: stacks-block-height }
    )
    (ok true)
  )
)

;; Update coherence score (for corrections)
(define-public (update-coherence-score (commit-hash (string-ascii 40)) (new-score uint))
  (let
    (
      (commit-data (unwrap! (map-get? commit-records { commit-hash: commit-hash }) err-commit-not-found))
    )
    (asserts! (is-eq tx-sender (get developer commit-data)) err-owner-only)
    (asserts! (<= new-score u100) err-invalid-score)
    
    (map-set commit-records
      { commit-hash: commit-hash }
      (merge commit-data { coherence-score: new-score })
    )
    (ok true)
  )
)

;; Toggle contract active state
(define-public (toggle-active)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-active (not (var-get contract-active)))
    (ok (var-get contract-active))
  )
)

;; read only functions

;; Get commit details
(define-read-only (get-commit-record (commit-hash (string-ascii 40)))
  (map-get? commit-records { commit-hash: commit-hash })
)

;; Get developer coherence stats
(define-read-only (get-developer-coherence-stats (developer principal))
  (map-get? developer-coherence-stats { developer: developer })
)

;; Get hourly statistics
(define-read-only (get-hourly-stats (hour uint))
  (begin
    (asserts! (<= hour u23) err-invalid-hour)
    (ok (map-get? hourly-stats { hour: hour }))
  )
)

;; Calculate developer's late-night percentage
(define-read-only (get-late-night-percentage (developer principal))
  (match (map-get? developer-coherence-stats { developer: developer })
    stats
      (if (is-eq (get total-commits stats) u0)
        (ok u0)
        (ok (/ (* (get late-night-commits stats) u100) (get total-commits stats)))
      )
    (ok u0)
  )
)

;; Get global statistics
(define-read-only (get-global-stats)
  (ok {
    total-analyzed: (var-get total-commits-analyzed),
    late-night-total: (var-get total-late-night-commits),
    gibberish-total: (var-get total-gibberish-commits),
    late-night-rate: (if (is-eq (var-get total-commits-analyzed) u0)
      u0
      (/ (* (var-get total-late-night-commits) u100) (var-get total-commits-analyzed))
    ),
    gibberish-rate: (if (is-eq (var-get total-commits-analyzed) u0)
      u0
      (/ (* (var-get total-gibberish-commits) u100) (var-get total-commits-analyzed))
    )
  })
)

;; Check if commit is flagged
(define-read-only (is-commit-flagged (commit-hash (string-ascii 40)))
  (ok (is-some (map-get? flagged-commits { commit-hash: commit-hash })))
)

;; Get flagged commit details
(define-read-only (get-flagged-details (commit-hash (string-ascii 40)))
  (map-get? flagged-commits { commit-hash: commit-hash })
)

;; Evaluate commit quality category
(define-read-only (get-quality-category (coherence-score uint))
  (ok
    (if (<= coherence-score gibberish-threshold)
      "gibberish"
      (if (<= coherence-score poor-threshold)
        "poor"
        (if (<= coherence-score acceptable-threshold)
          "acceptable"
          "good"
        )
      )
    )
  )
)

;; Get contract status
(define-read-only (get-contract-status)
  (ok {
    active: (var-get contract-active),
    owner: contract-owner,
    gibberish-threshold: gibberish-threshold
  })
)

;; Calculate fatigue correlation (higher score = more fatigue)
(define-read-only (calculate-fatigue-score (developer principal))
  (match (map-get? developer-coherence-stats { developer: developer })
    stats
      (let
        (
          (late-night-ratio (if (is-eq (get total-commits stats) u0)
            u0
            (/ (* (get late-night-commits stats) u100) (get total-commits stats))
          ))
          (coherence-deficit (if (>= (get average-coherence stats) u50)
            u0
            (- u50 (get average-coherence stats))
          ))
        )
        (ok (+ late-night-ratio coherence-deficit))
      )
    (ok u0)
  )
)

;; private functions

;; Helper to check if hour is in late-night range
(define-private (is-late-night-hour (hour uint))
  (or (and (>= hour late-night-start) (<= hour late-night-end)) (is-eq hour u0))
)

