;; mission-fund
;; Smart contract for managing crowdfunding campaigns for space missions

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_INVALID_MISSION (err u400))
(define-constant ERR_MISSION_ENDED (err u409))
(define-constant ERR_MISSION_ACTIVE (err u410))
(define-constant ERR_GOAL_NOT_REACHED (err u411))
(define-constant ERR_INSUFFICIENT_FUNDS (err u412))
(define-constant ERR_ALREADY_REFUNDED (err u413))
(define-constant ERR_NO_CONTRIBUTION (err u414))

;; Mission status constants
(define-constant MISSION_ACTIVE u0)
(define-constant MISSION_SUCCESSFUL u1)
(define-constant MISSION_FAILED u2)
(define-constant MISSION_CANCELLED u3)

;; data vars
(define-data-var mission-counter uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% platform fee

;; Mission data structure
(define-map missions
  uint
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    funding-goal: uint,
    current-funding: uint,
    deadline: uint,
    status: uint,
    created-at: uint,
    milestone-releases: uint,
    total-milestone-releases: uint
  }
)

;; Track individual contributions
(define-map contributions
  { mission-id: uint, contributor: principal }
  {
    amount: uint,
    contributed-at: uint,
    refunded: bool
  }
)

;; Track total contributions per mission
(define-map mission-contributors
  uint
  (list 500 principal)
)

;; Track fund releases for milestones
(define-map milestone-fund-releases
  { mission-id: uint, milestone-id: uint }
  {
    amount: uint,
    released: bool,
    released-at: (optional uint)
  }
)

;; Platform earnings
(define-data-var platform-earnings uint u0)

;; private functions
(define-private (is-mission-creator (mission-id uint) (sender principal))
  (match (map-get? missions mission-id)
    mission (is-eq (get creator mission) sender)
    false
  )
)

(define-private (mission-exists (mission-id uint))
  (is-some (map-get? missions mission-id))
)

(define-private (increment-mission-counter)
  (let ((current-count (var-get mission-counter)))
    (var-set mission-counter (+ current-count u1))
    (+ current-count u1)
  )
)

(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percentage)) u10000)
)

(define-private (add-contributor-to-list (mission-id uint) (contributor principal))
  (let ((current-list (default-to (list) (map-get? mission-contributors mission-id))))
    (if (is-none (index-of current-list contributor))
      (map-set mission-contributors mission-id (unwrap! (as-max-len? (append current-list contributor) u500) (ok false)))
      true
    )
    (ok true)
  )
)

;; public functions

;; Create a new mission campaign
(define-public (create-mission (title (string-ascii 100)) (description (string-ascii 500)) (funding-goal uint) (deadline uint))
  (let ((mission-id (increment-mission-counter)))
    (asserts! (> funding-goal u0) ERR_INVALID_MISSION)
    (asserts! (> deadline block-height) ERR_INVALID_MISSION)
    
    (map-set missions mission-id {
      creator: tx-sender,
      title: title,
      description: description,
      funding-goal: funding-goal,
      current-funding: u0,
      deadline: deadline,
      status: MISSION_ACTIVE,
      created-at: block-height,
      milestone-releases: u0,
      total-milestone-releases: u0
    })
    
    (map-set mission-contributors mission-id (list))
    
    (ok mission-id)
  )
)

;; Contribute STX to a mission
(define-public (contribute (mission-id uint) (amount uint))
  (let (
    (mission (unwrap! (map-get? missions mission-id) ERR_NOT_FOUND))
    (contribution-key { mission-id: mission-id, contributor: tx-sender })
    (existing-contribution (map-get? contributions contribution-key))
  )
    (asserts! (is-eq (get status mission) MISSION_ACTIVE) ERR_MISSION_ENDED)
    (asserts! (<= block-height (get deadline mission)) ERR_MISSION_ENDED)
    (asserts! (> amount u0) ERR_INVALID_MISSION)
    
    ;; Transfer STX to contract
    (unwrap! (stx-transfer? amount tx-sender (as-contract tx-sender)) ERR_INSUFFICIENT_FUNDS)
    
    ;; Update or create contribution record
    (let ((new-amount (match existing-contribution
        contrib (+ (get amount contrib) amount)
        amount
    )))
      (map-set contributions contribution-key {
        amount: new-amount,
        contributed-at: block-height,
        refunded: false
      })
    )
    
    ;; Add contributor to mission list
    (unwrap! (add-contributor-to-list mission-id tx-sender) ERR_INVALID_MISSION)
    
    ;; Update mission funding
    (let ((new-funding (+ (get current-funding mission) amount)))
      (map-set missions mission-id (merge mission { current-funding: new-funding }))
      
      ;; Check if goal is reached
      (if (>= new-funding (get funding-goal mission))
        (map-set missions mission-id (merge mission { 
          current-funding: new-funding, 
          status: MISSION_SUCCESSFUL 
        }))
        true
      )
    )
    
    (ok true)
  )
)

;; Set up milestone fund release (only mission creator)
(define-public (setup-milestone-release (mission-id uint) (milestone-id uint) (release-amount uint))
  (let (
    (mission (unwrap! (map-get? missions mission-id) ERR_NOT_FOUND))
    (release-key { mission-id: mission-id, milestone-id: milestone-id })
  )
    (asserts! (is-mission-creator mission-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status mission) MISSION_SUCCESSFUL) ERR_GOAL_NOT_REACHED)
    (asserts! (> release-amount u0) ERR_INVALID_MISSION)
    
    ;; Create milestone release record
    (map-set milestone-fund-releases release-key {
      amount: release-amount,
      released: false,
      released-at: none
    })
    
    ;; Update total milestone releases planned
    (map-set missions mission-id 
      (merge mission { total-milestone-releases: (+ (get total-milestone-releases mission) u1) })
    )
    
    (ok true)
  )
)

;; Release funds for completed milestone (only mission creator)
(define-public (release-milestone-funds (mission-id uint) (milestone-id uint))
  (let (
    (mission (unwrap! (map-get? missions mission-id) ERR_NOT_FOUND))
    (release-key { mission-id: mission-id, milestone-id: milestone-id })
    (release-info (unwrap! (map-get? milestone-fund-releases release-key) ERR_NOT_FOUND))
  )
    (asserts! (is-mission-creator mission-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status mission) MISSION_SUCCESSFUL) ERR_GOAL_NOT_REACHED)
    (asserts! (not (get released release-info)) ERR_ALREADY_REFUNDED)
    
    (let (
      (release-amount (get amount release-info))
      (platform-fee (calculate-platform-fee release-amount))
      (creator-amount (- release-amount platform-fee))
    )
      ;; Transfer funds to creator
      (unwrap! (as-contract (stx-transfer? creator-amount tx-sender (get creator mission))) ERR_INSUFFICIENT_FUNDS)
      
      ;; Update platform earnings
      (var-set platform-earnings (+ (var-get platform-earnings) platform-fee))
      
      ;; Mark release as completed
      (map-set milestone-fund-releases release-key 
        (merge release-info { released: true, released-at: (some block-height) })
      )
      
      ;; Update mission milestone releases count
      (map-set missions mission-id 
        (merge mission { milestone-releases: (+ (get milestone-releases mission) u1) })
      )
      
      (ok { released: creator-amount, fee: platform-fee })
    )
  )
)

;; Request refund if mission failed or cancelled
(define-public (request-refund (mission-id uint))
  (let (
    (mission (unwrap! (map-get? missions mission-id) ERR_NOT_FOUND))
    (contribution-key { mission-id: mission-id, contributor: tx-sender })
    (contribution (unwrap! (map-get? contributions contribution-key) ERR_NO_CONTRIBUTION))
  )
    (asserts! (or 
      (is-eq (get status mission) MISSION_FAILED)
      (is-eq (get status mission) MISSION_CANCELLED)
      (and 
        (is-eq (get status mission) MISSION_ACTIVE)
        (> block-height (get deadline mission))
        (< (get current-funding mission) (get funding-goal mission))
      )
    ) ERR_MISSION_ACTIVE)
    (asserts! (not (get refunded contribution)) ERR_ALREADY_REFUNDED)
    
    (let ((refund-amount (get amount contribution)))
      ;; Transfer refund to contributor
      (unwrap! (as-contract (stx-transfer? refund-amount tx-sender tx-sender)) ERR_INSUFFICIENT_FUNDS)
      
      ;; Mark contribution as refunded
      (map-set contributions contribution-key 
        (merge contribution { refunded: true })
      )
      
      (ok refund-amount)
    )
  )
)

;; Cancel mission (only creator, before funding goal reached)
(define-public (cancel-mission (mission-id uint))
  (let ((mission (unwrap! (map-get? missions mission-id) ERR_NOT_FOUND)))
    (asserts! (is-mission-creator mission-id tx-sender) ERR_UNAUTHORIZED)
    (asserts! (is-eq (get status mission) MISSION_ACTIVE) ERR_MISSION_ENDED)
    
    (map-set missions mission-id (merge mission { status: MISSION_CANCELLED }))
    
    (ok true)
  )
)

;; Withdraw platform earnings (only contract owner)
(define-public (withdraw-platform-earnings)
  (let ((earnings (var-get platform-earnings)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> earnings u0) ERR_INSUFFICIENT_FUNDS)
    
    (unwrap! (as-contract (stx-transfer? earnings tx-sender CONTRACT_OWNER)) ERR_INSUFFICIENT_FUNDS)
    (var-set platform-earnings u0)
    
    (ok earnings)
  )
)

;; read-only functions

;; Get mission details
(define-read-only (get-mission (mission-id uint))
  (map-get? missions mission-id)
)

;; Get contribution details
(define-read-only (get-contribution (mission-id uint) (contributor principal))
  (map-get? contributions { mission-id: mission-id, contributor: contributor })
)

;; Get mission contributors list
(define-read-only (get-mission-contributors (mission-id uint))
  (map-get? mission-contributors mission-id)
)

;; Get milestone release info
(define-read-only (get-milestone-release (mission-id uint) (milestone-id uint))
  (map-get? milestone-fund-releases { mission-id: mission-id, milestone-id: milestone-id })
)

;; Get mission funding progress percentage
(define-read-only (get-funding-progress (mission-id uint))
  (match (map-get? missions mission-id)
    mission 
      (if (is-eq (get funding-goal mission) u0)
        (ok u0)
        (ok (/ (* (get current-funding mission) u100) (get funding-goal mission)))
      )
    ERR_NOT_FOUND
  )
)

;; Get platform earnings
(define-read-only (get-platform-earnings)
  (var-get platform-earnings)
)

;; Get platform fee percentage
(define-read-only (get-platform-fee-percentage)
  (var-get platform-fee-percentage)
)

;; Check if mission deadline has passed
(define-read-only (is-mission-expired (mission-id uint))
  (match (map-get? missions mission-id)
    mission (ok (> block-height (get deadline mission)))
    ERR_NOT_FOUND
  )
)

;; Get total mission count
(define-read-only (get-total-missions)
  (var-get mission-counter)
)
