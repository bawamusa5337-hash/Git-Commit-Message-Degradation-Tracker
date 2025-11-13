;; title: wip-commit-permanence-analyzer
;; version: 1.0.0
;; summary: Measures how many 'WIP' commits make it to the main branch
;; description: Tracks WIP (Work In Progress) commits and analyzes their permanence rate
;;              by monitoring which ones survive to production branches.

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-repo (err u101))
(define-constant err-invalid-commit (err u102))
(define-constant err-commit-exists (err u103))
(define-constant err-commit-not-found (err u104))
(define-constant err-already-merged (err u105))
(define-constant err-invalid-developer (err u106))

;; data vars
(define-data-var total-wip-commits uint u0)
(define-data-var total-merged-commits uint u0)
(define-data-var contract-paused bool false)

;; data maps
;; Store individual WIP commit records
(define-map wip-commits
  { commit-hash: (string-ascii 40) }
  {
    repo-id: (string-ascii 256),
    developer: principal,
    timestamp: uint,
    merged-to-main: bool,
    merge-timestamp: (optional uint)
  }
)

;; Track repository statistics
(define-map repo-stats
  { repo-id: (string-ascii 256) }
  {
    total-wip: uint,
    merged-wip: uint,
    last-update: uint
  }
)

;; Track developer statistics
(define-map developer-stats
  { developer: principal }
  {
    total-wip: uint,
    merged-wip: uint,
    repos-contributed: (list 20 (string-ascii 256))
  }
)

;; Track commit history by repository
(define-map repo-commit-list
  { repo-id: (string-ascii 256), index: uint }
  { commit-hash: (string-ascii 40) }
)

(define-map repo-commit-count
  { repo-id: (string-ascii 256) }
  { count: uint }
)

;; public functions

;; Record a new WIP commit
(define-public (record-wip-commit (repo-id (string-ascii 256)) (commit-hash (string-ascii 40)))
  (let
    (
      (caller tx-sender)
      (current-block stacks-block-height)
    )
    ;; Validate inputs
    (asserts! (not (var-get contract-paused)) (err u107))
    (asserts! (> (len repo-id) u0) err-invalid-repo)
    (asserts! (is-eq (len commit-hash) u40) err-invalid-commit)
    (asserts! (is-none (map-get? wip-commits { commit-hash: commit-hash })) err-commit-exists)
    
    ;; Store commit record
    (map-set wip-commits
      { commit-hash: commit-hash }
      {
        repo-id: repo-id,
        developer: caller,
        timestamp: current-block,
        merged-to-main: false,
        merge-timestamp: none
      }
    )
    
    ;; Update repository stats
    (match (map-get? repo-stats { repo-id: repo-id })
      existing-stats
        (map-set repo-stats
          { repo-id: repo-id }
          {
            total-wip: (+ (get total-wip existing-stats) u1),
            merged-wip: (get merged-wip existing-stats),
            last-update: current-block
          }
        )
      ;; Initialize new repo stats
      (map-set repo-stats
        { repo-id: repo-id }
        { total-wip: u1, merged-wip: u0, last-update: current-block }
      )
    )
    
    ;; Update developer stats
    (match (map-get? developer-stats { developer: caller })
      existing-dev-stats
        (map-set developer-stats
          { developer: caller }
          {
            total-wip: (+ (get total-wip existing-dev-stats) u1),
            merged-wip: (get merged-wip existing-dev-stats),
            repos-contributed: (get repos-contributed existing-dev-stats)
          }
        )
      ;; Initialize new developer stats
      (map-set developer-stats
        { developer: caller }
        { total-wip: u1, merged-wip: u0, repos-contributed: (list repo-id) }
      )
    )
    
    ;; Add to repo commit list
    (let
      (
        (current-count (default-to u0 (get count (map-get? repo-commit-count { repo-id: repo-id }))))
      )
      (map-set repo-commit-list
        { repo-id: repo-id, index: current-count }
        { commit-hash: commit-hash }
      )
      (map-set repo-commit-count
        { repo-id: repo-id }
        { count: (+ current-count u1) }
      )
    )
    
    ;; Update global counter
    (var-set total-wip-commits (+ (var-get total-wip-commits) u1))
    
    (ok true)
  )
)

;; Mark a WIP commit as merged to main
(define-public (mark-merged-to-main (commit-hash (string-ascii 40)))
  (let
    (
      (commit-data (unwrap! (map-get? wip-commits { commit-hash: commit-hash }) err-commit-not-found))
      (current-block stacks-block-height)
    )
    ;; Validate
    (asserts! (not (var-get contract-paused)) (err u107))
    (asserts! (not (get merged-to-main commit-data)) err-already-merged)
    
    ;; Update commit record
    (map-set wip-commits
      { commit-hash: commit-hash }
      (merge commit-data { merged-to-main: true, merge-timestamp: (some current-block) })
    )
    
    ;; Update repository stats
    (unwrap! (match (map-get? repo-stats { repo-id: (get repo-id commit-data) })
      existing-stats
        (ok (map-set repo-stats
          { repo-id: (get repo-id commit-data) }
          (merge existing-stats {
            merged-wip: (+ (get merged-wip existing-stats) u1),
            last-update: current-block
          })
        ))
      err-invalid-repo
    ) err-invalid-repo)
    
    ;; Update developer stats
    (unwrap! (match (map-get? developer-stats { developer: (get developer commit-data) })
      existing-dev-stats
        (ok (map-set developer-stats
          { developer: (get developer commit-data) }
          (merge existing-dev-stats { merged-wip: (+ (get merged-wip existing-dev-stats) u1) })
        ))
      err-invalid-developer
    ) err-invalid-developer)
    
    ;; Update global counter
    (var-set total-merged-commits (+ (var-get total-merged-commits) u1))
    
    (ok true)
  )
)

;; Batch record multiple WIP commits
(define-public (batch-record-wip (repo-id (string-ascii 256)) (commit-hashes (list 10 (string-ascii 40))))
  (begin
    (asserts! (> (len commit-hashes) u0) err-invalid-commit)
    (ok (map record-wip-single (list { repo: repo-id, hash: (unwrap-panic (element-at commit-hashes u0)) })))
  )
)

;; Toggle contract pause state (owner only)
(define-public (toggle-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

;; read only functions

;; Get WIP commit details
(define-read-only (get-commit-details (commit-hash (string-ascii 40)))
  (map-get? wip-commits { commit-hash: commit-hash })
)

;; Get repository statistics
(define-read-only (get-repo-stats (repo-id (string-ascii 256)))
  (map-get? repo-stats { repo-id: repo-id })
)

;; Get developer statistics
(define-read-only (get-developer-stats (developer principal))
  (map-get? developer-stats { developer: developer })
)

;; Calculate permanence rate for a repository
(define-read-only (calculate-repo-permanence-rate (repo-id (string-ascii 256)))
  (match (map-get? repo-stats { repo-id: repo-id })
    stats
      (if (is-eq (get total-wip stats) u0)
        (ok u0)
        (ok (/ (* (get merged-wip stats) u100) (get total-wip stats)))
      )
    err-invalid-repo
  )
)

;; Calculate developer's WIP score
(define-read-only (get-developer-wip-score (developer principal))
  (match (map-get? developer-stats { developer: developer })
    stats
      (if (is-eq (get total-wip stats) u0)
        (ok u0)
        (ok (/ (* (get merged-wip stats) u100) (get total-wip stats)))
      )
    err-invalid-developer
  )
)

;; Get global statistics
(define-read-only (get-global-stats)
  (ok {
    total-wip: (var-get total-wip-commits),
    total-merged: (var-get total-merged-commits),
    global-rate: (if (is-eq (var-get total-wip-commits) u0)
      u0
      (/ (* (var-get total-merged-commits) u100) (var-get total-wip-commits))
    )
  })
)

;; Check if commit is merged
(define-read-only (is-commit-merged (commit-hash (string-ascii 40)))
  (match (map-get? wip-commits { commit-hash: commit-hash })
    commit-data (ok (get merged-to-main commit-data))
    err-commit-not-found
  )
)

;; Get contract status
(define-read-only (get-contract-status)
  (ok {
    paused: (var-get contract-paused),
    owner: contract-owner
  })
)

;; private functions

;; Helper for batch recording
(define-private (record-wip-single (data { repo: (string-ascii 256), hash: (string-ascii 40) }))
  (record-wip-commit (get repo data) (get hash data))
)

