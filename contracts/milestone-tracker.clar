;; milestone-tracker
;; Smart contract for tracking mission milestones and progress verification

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_INVALID_MILESTONE (err u400))
(define-constant ERR_ALREADY_COMPLETED (err u409))
(define-constant ERR_DEADLINE_PASSED (err u410))
(define-constant ERR_INSUFFICIENT_VERIFICATIONS (err u411))

;; Milestone status constants
(define-constant MILESTONE_PENDING u0)
(define-constant MILESTONE_COMPLETED u1)
(define-constant MILESTONE_VERIFIED u2)
(define-constant MILESTONE_FAILED u3)

;; data maps and vars
(define-data-var milestone-counter uint u0)

;; Mission data structure
(define-map missions 
  uint 
  {
    creator: principal,
    title: (string-ascii 100),
    total-milestones: uint,
    completed-milestones: uint,
    created-at: uint
  }
)

;; Milestone data structure
(define-map milestones 
  { mission-id: uint, milestone-id: uint }
  {
    description: (string-ascii 200),
    target-date: uint,
    status: uint,
    completed-at: (optional uint),
    verifications: uint,
    required-verifications: uint
  }
)

;; Track milestone verifications
(define-map milestone-verifications
  { mission-id: uint, milestone-id: uint, verifier: principal }
  bool
)

;; Mission milestone count
(define-map mission-milestone-count
  uint
  uint
)

;; private functions
(define-private (is-mission-creator (mission-id uint) (sender principal))
  (match (map-get? missions mission-id)
    mission (is-eq (get creator mission) sender)
    false
  )
)

(define-private (milestone-exists (mission-id uint) (milestone-id uint))
  (is-some (map-get? milestones { mission-id: mission-id, milestone-id: milestone-id }))
)

(define-private (increment-milestone-counter)
  (let ((current-count (var-get milestone-counter)))
    (var-set milestone-counter (+ current-count u1))
    (+ current-count u1)
  )
)

;; public functions

;; Create a new mission
(define-public (create-mission (title (string-ascii 100)))
  (let ((mission-id (increment-milestone-counter)))
    (map-set missions mission-id {
      creator: tx-sender,
      title: title,
      total-milestones: u0,
      completed-milestones: u0,
      created-at: block-height
    })
    (map-set mission-milestone-count mission-id u0)
    (ok mission-id)
  )
)

;; Add a milestone to a mission
(define-public (add-milestone (mission-id uint) (description (string-ascii 200)) (target-date uint))
  (let (
    (mission (unwrap! (map-get? missions mission-id) ERR_NOT_FOUND))
    (current-milestone-count (default-to u0 (map-get? mission-milestone-count mission-id)))
    (new-milestone-id (+ current-milestone-count u1))
  )
    (asserts! (is-mission-creator mission-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (> target-date block-height) ERR_INVALID_MILESTONE)
    
    ;; Create the milestone
    (map-set milestones 
      { mission-id: mission-id, milestone-id: new-milestone-id }
      {
        description: description,
        target-date: target-date,
        status: MILESTONE_PENDING,
        completed-at: none,
        verifications: u0,
        required-verifications: u3
      }
    )
    
    ;; Update milestone count for mission
    (map-set mission-milestone-count mission-id new-milestone-id)
    
    ;; Update total milestones in mission
    (map-set missions mission-id 
      (merge mission { total-milestones: (+ (get total-milestones mission) u1) })
    )
    
    (ok new-milestone-id)
  )
)

;; Mark milestone as completed
(define-public (complete-milestone (mission-id uint) (milestone-id uint))
  (let (
    (milestone-key { mission-id: mission-id, milestone-id: milestone-id })
    (milestone (unwrap! (map-get? milestones milestone-key) ERR_NOT_FOUND))
  )
    (asserts! (is-mission-creator mission-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status milestone) MILESTONE_PENDING) ERR_ALREADY_COMPLETED)
    (asserts! (<= block-height (get target-date milestone)) ERR_DEADLINE_PASSED)
    
    ;; Update milestone status
    (map-set milestones milestone-key 
      (merge milestone {
        status: MILESTONE_COMPLETED,
        completed-at: (some block-height)
      })
    )
    
    (ok true)
  )
)

;; Verify a completed milestone
(define-public (verify-milestone (mission-id uint) (milestone-id uint))
  (let (
    (milestone-key { mission-id: mission-id, milestone-id: milestone-id })
    (verification-key { mission-id: mission-id, milestone-id: milestone-id, verifier: tx-sender })
    (milestone (unwrap! (map-get? milestones milestone-key) ERR_NOT_FOUND))
    (already-verified (default-to false (map-get? milestone-verifications verification-key)))
  )
    (asserts! (is-eq (get status milestone) MILESTONE_COMPLETED) ERR_INVALID_MILESTONE)
    (asserts! (not already-verified) ERR_ALREADY_COMPLETED)
    
    ;; Record verification
    (map-set milestone-verifications verification-key true)
    
    ;; Update verification count
    (let ((new-verifications (+ (get verifications milestone) u1)))
      (map-set milestones milestone-key 
        (merge milestone { verifications: new-verifications })
      )
      
      ;; Check if milestone is fully verified
      (if (>= new-verifications (get required-verifications milestone))
        (begin
          (map-set milestones milestone-key 
            (merge milestone { status: MILESTONE_VERIFIED, verifications: new-verifications })
          )
          ;; Update mission completed milestones count
          (let ((mission (unwrap! (map-get? missions mission-id) ERR_NOT_FOUND)))
            (map-set missions mission-id 
              (merge mission { completed-milestones: (+ (get completed-milestones mission) u1) })
            )
          )
          (ok { verified: true, milestone-verified: true })
        )
        (ok { verified: true, milestone-verified: false })
      )
    )
  )
)

;; Get mission details
(define-read-only (get-mission (mission-id uint))
  (map-get? missions mission-id)
)

;; Get milestone details
(define-read-only (get-milestone (mission-id uint) (milestone-id uint))
  (map-get? milestones { mission-id: mission-id, milestone-id: milestone-id })
)

;; Get mission progress percentage
(define-read-only (get-mission-progress (mission-id uint))
  (match (map-get? missions mission-id)
    mission 
      (if (is-eq (get total-milestones mission) u0)
        (ok u0)
        (ok (/ (* (get completed-milestones mission) u100) (get total-milestones mission)))
      )
    ERR_NOT_FOUND
  )
)

;; Check if user has verified a milestone
(define-read-only (has-verified-milestone (mission-id uint) (milestone-id uint) (verifier principal))
  (default-to false (map-get? milestone-verifications 
    { mission-id: mission-id, milestone-id: milestone-id, verifier: verifier }
  ))
)

;; Get milestone count for a mission
(define-read-only (get-mission-milestone-count (mission-id uint))
  (default-to u0 (map-get? mission-milestone-count mission-id))
)

;; Emergency function to mark milestone as failed (only contract owner)
(define-public (mark-milestone-failed (mission-id uint) (milestone-id uint))
  (let (
    (milestone-key { mission-id: mission-id, milestone-id: milestone-id })
    (milestone (unwrap! (map-get? milestones milestone-key) ERR_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (or 
      (is-eq (get status milestone) MILESTONE_PENDING)
      (is-eq (get status milestone) MILESTONE_COMPLETED)
    ) ERR_ALREADY_COMPLETED)
    
    (map-set milestones milestone-key 
      (merge milestone { status: MILESTONE_FAILED })
    )
    
    (ok true)
  )
)
