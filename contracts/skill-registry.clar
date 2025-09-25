;; SkillFi Skill Registry Contract
;; Manages skill registration, learning paths, milestones, and achievement verification
;; Provides core functionality for tracking skill development and community validation

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-INVALID-INPUT (err u400))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INSUFFICIENT-REPUTATION (err u403))
(define-constant ERR-MILESTONE-INCOMPLETE (err u402))

;; Skill difficulty levels
(define-constant DIFFICULTY-BEGINNER u1)
(define-constant DIFFICULTY-INTERMEDIATE u2)
(define-constant DIFFICULTY-ADVANCED u3)
(define-constant DIFFICULTY-EXPERT u4)

;; Verification statuses
(define-constant STATUS-PENDING u0)
(define-constant STATUS-VERIFIED u1)
(define-constant STATUS-REJECTED u2)

;; Data Variables
(define-data-var next-skill-id uint u1)
(define-data-var next-milestone-id uint u1)
(define-data-var total-skills uint u0)
(define-data-var total-milestones uint u0)
(define-data-var min-verification-reputation uint u100)

;; Data Maps
;; Skill definitions and metadata
(define-map skills
  uint ;; skill-id
  {
    name: (string-ascii 50),
    category: (string-ascii 30),
    description: (string-ascii 200),
    difficulty: uint,
    creator: principal,
    total-learners: uint,
    verification-required: bool,
    base-reward: uint,
    created-at: uint
  }
)

;; Learning milestones for skills
(define-map milestones
  uint ;; milestone-id
  {
    skill-id: uint,
    title: (string-ascii 100),
    description: (string-ascii 200),
    order: uint,
    reward-points: uint,
    verification-required: bool,
    creator: principal,
    created-at: uint
  }
)

;; User skill enrollment and progress
(define-map user-skills
  { user: principal, skill-id: uint }
  {
    enrolled-at: uint,
    current-milestone: uint,
    milestones-completed: uint,
    total-milestones: uint,
    completed-at: (optional uint),
    final-score: uint
  }
)

;; Milestone completion submissions
(define-map milestone-submissions
  { user: principal, milestone-id: uint }
  {
    submitted-at: uint,
    proof-link: (string-ascii 200),
    status: uint,
    verified-by: (optional principal),
    verified-at: (optional uint),
    feedback: (optional (string-ascii 300))
  }
)

;; User reputation scores
(define-map user-reputation
  principal
  {
    total-skills-completed: uint,
    total-milestones-completed: uint,
    verifications-performed: uint,
    reputation-score: uint,
    mentor-rating: uint,
    join-date: uint
  }
)

;; Skill categories for organization
(define-map skill-categories
  (string-ascii 30)
  {
    description: (string-ascii 100),
    skill-count: uint,
    created-by: principal
  }
)

;; Private Functions

;; Validate string inputs are not empty
(define-private (is-valid-string (str (string-ascii 200)))
  (> (len str) u0)
)

;; Check if user has sufficient reputation for verification
(define-private (can-verify (user principal))
  (let ((user-rep (default-to { total-skills-completed: u0, total-milestones-completed: u0, verifications-performed: u0, reputation-score: u0, mentor-rating: u0, join-date: u0 }
                               (map-get? user-reputation user))))
    (>= (get reputation-score user-rep) (var-get min-verification-reputation))
  )
)

;; Calculate user reputation score based on activities
(define-private (calculate-reputation (completed-skills uint) (completed-milestones uint) (verifications uint) (mentor-rating uint))
  (+ (* completed-skills u50) (* completed-milestones u10) (* verifications u25) (* mentor-rating u5))
)

;; Update user reputation after activity
(define-private (update-user-reputation (user principal) (skills-delta uint) (milestones-delta uint) (verifications-delta uint))
  (let ((current-rep (default-to { total-skills-completed: u0, total-milestones-completed: u0, verifications-performed: u0, reputation-score: u0, mentor-rating: u0, join-date: burn-block-height }
                                 (map-get? user-reputation user))))
    (let ((new-skills (+ (get total-skills-completed current-rep) skills-delta))
          (new-milestones (+ (get total-milestones-completed current-rep) milestones-delta))
          (new-verifications (+ (get verifications-performed current-rep) verifications-delta))
          (mentor-rating (get mentor-rating current-rep)))
      (map-set user-reputation user {
        total-skills-completed: new-skills,
        total-milestones-completed: new-milestones,
        verifications-performed: new-verifications,
        reputation-score: (calculate-reputation new-skills new-milestones new-verifications mentor-rating),
        mentor-rating: mentor-rating,
        join-date: (get join-date current-rep)
      })
    )
  )
)

;; Public Functions

;; Register a new skill category
(define-public (register-skill-category (category (string-ascii 30)) (description (string-ascii 100)))
  (begin
    ;; Input validation
    (asserts! (is-valid-string category) ERR-INVALID-INPUT)
    (asserts! (is-valid-string description) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? skill-categories category)) ERR-ALREADY-EXISTS)
    
    ;; Create category
    (map-set skill-categories category {
      description: description,
      skill-count: u0,
      created-by: tx-sender
    })
    
    (ok true)
  )
)

;; Register a new skill
(define-public (register-skill 
  (name (string-ascii 50))
  (category (string-ascii 30))
  (description (string-ascii 200))
  (difficulty uint)
  (verification-required bool)
  (base-reward uint)
)
  (let ((skill-id (var-get next-skill-id)))
    ;; Input validation
    (asserts! (is-valid-string name) ERR-INVALID-INPUT)
    (asserts! (is-valid-string category) ERR-INVALID-INPUT)
    (asserts! (is-valid-string description) ERR-INVALID-INPUT)
    (asserts! (and (>= difficulty u1) (<= difficulty u4)) ERR-INVALID-INPUT)
    (asserts! (> base-reward u0) ERR-INVALID-INPUT)
    (asserts! (is-some (map-get? skill-categories category)) ERR-NOT-FOUND)
    
    ;; Create skill
    (map-set skills skill-id {
      name: name,
      category: category,
      description: description,
      difficulty: difficulty,
      creator: tx-sender,
      total-learners: u0,
      verification-required: verification-required,
      base-reward: base-reward,
      created-at: burn-block-height
    })
    
    ;; Update counters
    (var-set next-skill-id (+ skill-id u1))
    (var-set total-skills (+ (var-get total-skills) u1))
    
    ;; Update category skill count
    (let ((cat-info (unwrap-panic (map-get? skill-categories category))))
      (map-set skill-categories category
        (merge cat-info { skill-count: (+ (get skill-count cat-info) u1) })
      )
    )
    
    (ok skill-id)
  )
)

;; Create a learning milestone for a skill
(define-public (create-milestone
  (skill-id uint)
  (title (string-ascii 100))
  (description (string-ascii 200))
  (order uint)
  (reward-points uint)
  (verification-required bool)
)
  (let ((milestone-id (var-get next-milestone-id))
        (skill-info (unwrap! (map-get? skills skill-id) ERR-NOT-FOUND)))
    
    ;; Input validation
    (asserts! (is-valid-string title) ERR-INVALID-INPUT)
    (asserts! (is-valid-string description) ERR-INVALID-INPUT)
    (asserts! (> order u0) ERR-INVALID-INPUT)
    (asserts! (> reward-points u0) ERR-INVALID-INPUT)
    
    ;; Only skill creator can add milestones
    (asserts! (is-eq (get creator skill-info) tx-sender) ERR-UNAUTHORIZED)
    
    ;; Create milestone
    (map-set milestones milestone-id {
      skill-id: skill-id,
      title: title,
      description: description,
      order: order,
      reward-points: reward-points,
      verification-required: verification-required,
      creator: tx-sender,
      created-at: burn-block-height
    })
    
    ;; Update counter
    (var-set next-milestone-id (+ milestone-id u1))
    (var-set total-milestones (+ (var-get total-milestones) u1))
    
    (ok milestone-id)
  )
)

;; Enroll in a skill learning path
(define-public (enroll-in-skill (skill-id uint))
  (let ((skill-info (unwrap! (map-get? skills skill-id) ERR-NOT-FOUND))
        (enrollment-key { user: tx-sender, skill-id: skill-id }))
    
    ;; Check if already enrolled
    (asserts! (is-none (map-get? user-skills enrollment-key)) ERR-ALREADY-EXISTS)
    
    ;; Create enrollment
    (map-set user-skills enrollment-key {
      enrolled-at: burn-block-height,
      current-milestone: u1,
      milestones-completed: u0,
      total-milestones: u0, ;; Will be updated as milestones are added
      completed-at: none,
      final-score: u0
    })
    
    ;; Update skill learner count
    (map-set skills skill-id
      (merge skill-info { total-learners: (+ (get total-learners skill-info) u1) })
    )
    
    ;; Initialize user reputation if first time
    (if (is-none (map-get? user-reputation tx-sender))
      (map-set user-reputation tx-sender {
        total-skills-completed: u0,
        total-milestones-completed: u0,
        verifications-performed: u0,
        reputation-score: u0,
        mentor-rating: u0,
        join-date: burn-block-height
      })
      true
    )
    
    (ok true)
  )
)

;; Submit milestone completion with proof
(define-public (submit-milestone (milestone-id uint) (proof-link (string-ascii 200)))
  (let ((milestone-info (unwrap! (map-get? milestones milestone-id) ERR-NOT-FOUND))
        (submission-key { user: tx-sender, milestone-id: milestone-id })
        (skill-id (get skill-id milestone-info))
        (enrollment-key { user: tx-sender, skill-id: skill-id }))
    
    ;; Validation
    (asserts! (is-valid-string proof-link) ERR-INVALID-INPUT)
    (asserts! (is-some (map-get? user-skills enrollment-key)) ERR-NOT-FOUND)
    (asserts! (is-none (map-get? milestone-submissions submission-key)) ERR-ALREADY-EXISTS)
    
    ;; Create submission
    (map-set milestone-submissions submission-key {
      submitted-at: burn-block-height,
      proof-link: proof-link,
      status: STATUS-PENDING,
      verified-by: none,
      verified-at: none,
      feedback: none
    })
    
    (ok true)
  )
)

;; Verify a milestone submission
(define-public (verify-milestone (user principal) (milestone-id uint) (approved bool) (feedback (optional (string-ascii 300))))
  (let ((submission-key { user: user, milestone-id: milestone-id })
        (submission (unwrap! (map-get? milestone-submissions submission-key) ERR-NOT-FOUND))
        (milestone-info (unwrap! (map-get? milestones milestone-id) ERR-NOT-FOUND)))
    
    ;; Check verifier has sufficient reputation
    (asserts! (can-verify tx-sender) ERR-INSUFFICIENT-REPUTATION)
    ;; Check submission is pending
    (asserts! (is-eq (get status submission) STATUS-PENDING) ERR-INVALID-INPUT)
    ;; Verifier cannot verify their own submission
    (asserts! (not (is-eq user tx-sender)) ERR-UNAUTHORIZED)
    
    ;; Update submission status
    (map-set milestone-submissions submission-key
      (merge submission {
        status: (if approved STATUS-VERIFIED STATUS-REJECTED),
        verified-by: (some tx-sender),
        verified-at: (some burn-block-height),
        feedback: feedback
      })
    )
    
    ;; If approved, update user progress
    (if approved
      (let ((skill-id (get skill-id milestone-info))
            (enrollment-key { user: user, skill-id: skill-id })
            (user-progress (unwrap-panic (map-get? user-skills enrollment-key))))
        
        ;; Update user skill progress
        (map-set user-skills enrollment-key
          (merge user-progress {
            milestones-completed: (+ (get milestones-completed user-progress) u1),
            current-milestone: (+ (get current-milestone user-progress) u1)
          })
        )
        
        ;; Update user reputation
        (update-user-reputation user u0 u1 u0)
      )
      true
    )
    
    ;; Update verifier reputation
    (update-user-reputation tx-sender u0 u0 u1)
    
    (ok approved)
  )
)

;; Read-only functions

;; Get skill information
(define-read-only (get-skill (skill-id uint))
  (map-get? skills skill-id)
)

;; Get milestone information
(define-read-only (get-milestone (milestone-id uint))
  (map-get? milestones milestone-id)
)

;; Get user skill progress
(define-read-only (get-user-skill-progress (user principal) (skill-id uint))
  (map-get? user-skills { user: user, skill-id: skill-id })
)

;; Get user reputation
(define-read-only (get-user-reputation (user principal))
  (map-get? user-reputation user)
)

;; Get milestone submission
(define-read-only (get-milestone-submission (user principal) (milestone-id uint))
  (map-get? milestone-submissions { user: user, milestone-id: milestone-id })
)

;; Get skill category information
(define-read-only (get-skill-category (category (string-ascii 30)))
  (map-get? skill-categories category)
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-skills: (var-get total-skills),
    total-milestones: (var-get total-milestones),
    next-skill-id: (var-get next-skill-id),
    next-milestone-id: (var-get next-milestone-id),
    min-verification-reputation: (var-get min-verification-reputation)
  }
)

