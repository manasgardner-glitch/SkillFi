;; SkillFi Token Rewards Contract
;; Manages the SKILL token distribution, rewards, staking, and incentive mechanisms
;; Handles milestone completion rewards, mentor compensation, and bonus distributions

;; Define SkillFi Token (SKILL)
(define-fungible-token skill-token)

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-INSUFFICIENT-BALANCE (err u402))
(define-constant ERR-INVALID-AMOUNT (err u400))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-ALREADY-CLAIMED (err u409))
(define-constant ERR-TRANSFER-FAILED (err u500))
(define-constant ERR-INSUFFICIENT-STAKE (err u403))

;; Reward amounts and multipliers
(define-constant BASE-MILESTONE-REWARD u50)
(define-constant VERIFICATION-REWARD u25)
(define-constant MENTOR-SESSION-REWARD u75)
(define-constant SKILL-COMPLETION-BONUS u200)
(define-constant INITIAL-BALANCE u1000)

;; Difficulty multipliers
(define-constant BEGINNER-MULTIPLIER u100) ;; 1.0x
(define-constant INTERMEDIATE-MULTIPLIER u150) ;; 1.5x  
(define-constant ADVANCED-MULTIPLIER u200) ;; 2.0x
(define-constant EXPERT-MULTIPLIER u250) ;; 2.5x

;; Staking parameters
(define-constant MIN-STAKE-AMOUNT u100)
(define-constant STAKE-BONUS-MULTIPLIER u200) ;; 2.0x max bonus
(define-constant STAKE-DURATION-BLOCKS u1440) ;; ~10 days

;; Data Variables
(define-data-var total-supply uint u0)
(define-data-var total-rewards-distributed uint u0)
(define-data-var total-users uint u0)
(define-data-var reward-pool-balance uint u0)

;; Data Maps
;; User token balances and activity
(define-map user-balances
  principal
  {
    balance: uint,
    total-earned: uint,
    total-spent: uint,
    milestone-rewards: uint,
    mentor-rewards: uint,
    verification-rewards: uint,
    last-activity: uint
  }
)

;; Milestone reward claims tracking
(define-map milestone-rewards
  { user: principal, milestone-id: uint }
  {
    reward-amount: uint,
    difficulty-multiplier: uint,
    claimed-at: uint,
    skill-id: uint
  }
)

;; User staking information
(define-map user-stakes
  principal
  {
    staked-amount: uint,
    stake-start-block: uint,
    stake-end-block: uint,
    rewards-earned: uint,
    active: bool
  }
)

;; Mentor session records
(define-map mentor-sessions
  { mentor: principal, mentee: principal, session-id: uint }
  {
    skill-id: uint,
    session-date: uint,
    duration-blocks: uint,
    reward-amount: uint,
    rating: uint,
    completed: bool
  }
)

;; Skill completion bonuses
(define-map skill-completions
  { user: principal, skill-id: uint }
  {
    completed-at: uint,
    bonus-amount: uint,
    difficulty-level: uint,
    total-milestones: uint
  }
)

;; Token transfer history
(define-map transfer-history
  uint ;; transfer-id
  {
    from: principal,
    to: principal,
    amount: uint,
    transfer-type: (string-ascii 20),
    timestamp: uint
  }
)

;; Transfer counter
(define-data-var next-transfer-id uint u1)
(define-data-var next-session-id uint u1)

;; Private Functions

;; Validate amount is positive and non-zero
(define-private (is-valid-amount (amount uint))
  (> amount u0)
)

;; Initialize user account if first interaction
(define-private (initialize-user-account (user principal))
  (if (is-none (map-get? user-balances user))
    (begin
      (map-set user-balances user {
        balance: INITIAL-BALANCE,
        total-earned: INITIAL-BALANCE,
        total-spent: u0,
        milestone-rewards: u0,
        mentor-rewards: u0,
        verification-rewards: u0,
        last-activity: burn-block-height
      })
      (unwrap-panic (ft-mint? skill-token INITIAL-BALANCE user))
      (var-set total-supply (+ (var-get total-supply) INITIAL-BALANCE))
      (var-set total-users (+ (var-get total-users) u1))
      true
    )
    false
  )
)

;; Calculate reward with difficulty multiplier
(define-private (apply-difficulty-multiplier (base-reward uint) (difficulty uint))
  (let ((multiplier (if (is-eq difficulty u1)
                      BEGINNER-MULTIPLIER
                      (if (is-eq difficulty u2)
                        INTERMEDIATE-MULTIPLIER
                        (if (is-eq difficulty u3)
                          ADVANCED-MULTIPLIER
                          EXPERT-MULTIPLIER)))))
    (/ (* base-reward multiplier) u100)
  )
)

;; Calculate staking bonus multiplier
(define-private (get-staking-bonus (user principal))
  (if (is-some (map-get? user-stakes user))
    (let ((stake-info (unwrap-panic (map-get? user-stakes user))))
      (if (and (get active stake-info) (<= burn-block-height (get stake-end-block stake-info)))
        (let ((stake-ratio (/ (get staked-amount stake-info) MIN-STAKE-AMOUNT))
              (calculated-bonus (+ u100 (* stake-ratio u10))))
          (if (< calculated-bonus STAKE-BONUS-MULTIPLIER)
            calculated-bonus
            STAKE-BONUS-MULTIPLIER
          )
        )
        u100
      )
    )
    u100
  )
)

;; Record transfer transaction
(define-private (record-transfer (from principal) (to principal) (amount uint) (transfer-type (string-ascii 20)))
  (let ((transfer-id (var-get next-transfer-id)))
    (map-set transfer-history transfer-id {
      from: from,
      to: to,
      amount: amount,
      transfer-type: transfer-type,
      timestamp: burn-block-height
    })
    (var-set next-transfer-id (+ transfer-id u1))
    transfer-id
  )
)

;; Update user balance after transaction
(define-private (update-user-balance (user principal) (amount-change int) (earned uint) (spent uint) (reward-type (string-ascii 20)))
  (let ((user-data (default-to {
    balance: u0, total-earned: u0, total-spent: u0,
    milestone-rewards: u0, mentor-rewards: u0, verification-rewards: u0,
    last-activity: u0
  } (map-get? user-balances user))))
    (map-set user-balances user {
      balance: (if (< amount-change 0)
                 (- (get balance user-data) (to-uint (- 0 amount-change)))
                 (+ (get balance user-data) (to-uint amount-change))),
      total-earned: (+ (get total-earned user-data) earned),
      total-spent: (+ (get total-spent user-data) spent),
      milestone-rewards: (if (is-eq reward-type "milestone")
                          (+ (get milestone-rewards user-data) earned)
                          (get milestone-rewards user-data)),
      mentor-rewards: (if (is-eq reward-type "mentor")
                       (+ (get mentor-rewards user-data) earned)
                       (get mentor-rewards user-data)),
      verification-rewards: (if (is-eq reward-type "verification")
                             (+ (get verification-rewards user-data) earned)
                             (get verification-rewards user-data)),
      last-activity: burn-block-height
    })
  )
)

;; Public Functions

;; Initialize user account
(define-public (initialize-account)
  (ok (initialize-user-account tx-sender))
)

;; Claim milestone completion reward
(define-public (claim-milestone-reward (milestone-id uint) (skill-id uint) (difficulty uint))
  (let ((user tx-sender)
        (reward-key { user: user, milestone-id: milestone-id }))
    
    ;; Initialize user if needed
    (initialize-user-account user)
    
    ;; Validation
    (asserts! (and (>= difficulty u1) (<= difficulty u4)) ERR-INVALID-AMOUNT)
    (asserts! (is-none (map-get? milestone-rewards reward-key)) ERR-ALREADY-CLAIMED)
    
    ;; Calculate reward with difficulty multiplier and staking bonus
    (let ((base-reward BASE-MILESTONE-REWARD)
          (difficulty-adjusted (apply-difficulty-multiplier base-reward difficulty))
          (staking-bonus (get-staking-bonus user))
          (final-reward (/ (* difficulty-adjusted staking-bonus) u100)))
      
      ;; Mint reward tokens
      (try! (ft-mint? skill-token final-reward user))
      
      ;; Record reward claim
      (map-set milestone-rewards reward-key {
        reward-amount: final-reward,
        difficulty-multiplier: difficulty,
        claimed-at: burn-block-height,
        skill-id: skill-id
      })
      
      ;; Update user balance
      (update-user-balance user (to-int final-reward) final-reward u0 "milestone")
      
      ;; Update global counters
      (var-set total-supply (+ (var-get total-supply) final-reward))
      (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) final-reward))
      
      ;; Record transaction
      (record-transfer CONTRACT-OWNER user final-reward "milestone")
      
      (ok final-reward)
    )
  )
)

;; Claim verification reward for validating others' work
(define-public (claim-verification-reward (milestone-id uint))
  (let ((user tx-sender)
        (reward-amount VERIFICATION-REWARD)
        (staking-bonus (get-staking-bonus user))
        (final-reward (/ (* reward-amount staking-bonus) u100)))
    
    ;; Initialize user if needed
    (initialize-user-account user)
    
    ;; Mint reward tokens
    (try! (ft-mint? skill-token final-reward user))
    
    ;; Update user balance
    (update-user-balance user (to-int final-reward) final-reward u0 "verification")
    
    ;; Update global counters
    (var-set total-supply (+ (var-get total-supply) final-reward))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) final-reward))
    
    ;; Record transaction
    (record-transfer CONTRACT-OWNER user final-reward "verification")
    
    (ok final-reward)
  )
)

;; Record and reward mentor session
(define-public (complete-mentor-session (mentee principal) (skill-id uint) (duration-blocks uint) (rating uint))
  (let ((mentor tx-sender)
        (session-id (var-get next-session-id))
        (session-key { mentor: mentor, mentee: mentee, session-id: session-id })
        (base-reward MENTOR-SESSION-REWARD)
        (rating-bonus (* rating u10))
        (total-reward (+ base-reward rating-bonus))
        (staking-bonus (get-staking-bonus mentor))
        (final-reward (/ (* total-reward staking-bonus) u100)))
    
    ;; Initialize accounts
    (initialize-user-account mentor)
    (initialize-user-account mentee)
    
    ;; Validation
    (asserts! (> duration-blocks u0) ERR-INVALID-AMOUNT)
    (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-AMOUNT)
    (asserts! (not (is-eq mentor mentee)) ERR-UNAUTHORIZED)
    
    ;; Record session
    (map-set mentor-sessions session-key {
      skill-id: skill-id,
      session-date: burn-block-height,
      duration-blocks: duration-blocks,
      reward-amount: final-reward,
      rating: rating,
      completed: true
    })
    
    ;; Mint reward tokens
    (try! (ft-mint? skill-token final-reward mentor))
    
    ;; Update mentor balance
    (update-user-balance mentor (to-int final-reward) final-reward u0 "mentor")
    
    ;; Update counters
    (var-set next-session-id (+ session-id u1))
    (var-set total-supply (+ (var-get total-supply) final-reward))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) final-reward))
    
    ;; Record transaction
    (record-transfer CONTRACT-OWNER mentor final-reward "mentor")
    
    (ok final-reward)
  )
)

;; Claim skill completion bonus
(define-public (claim-skill-completion-bonus (skill-id uint) (difficulty uint) (total-milestones uint))
  (let ((user tx-sender)
        (completion-key { user: user, skill-id: skill-id })
        (base-bonus SKILL-COMPLETION-BONUS)
        (difficulty-adjusted (apply-difficulty-multiplier base-bonus difficulty))
        (milestone-bonus (* total-milestones u20))
        (total-bonus (+ difficulty-adjusted milestone-bonus))
        (staking-bonus (get-staking-bonus user))
        (final-bonus (/ (* total-bonus staking-bonus) u100)))
    
    ;; Validation
    (asserts! (is-none (map-get? skill-completions completion-key)) ERR-ALREADY-CLAIMED)
    (asserts! (and (>= difficulty u1) (<= difficulty u4)) ERR-INVALID-AMOUNT)
    (asserts! (> total-milestones u0) ERR-INVALID-AMOUNT)
    
    ;; Record completion
    (map-set skill-completions completion-key {
      completed-at: burn-block-height,
      bonus-amount: final-bonus,
      difficulty-level: difficulty,
      total-milestones: total-milestones
    })
    
    ;; Mint bonus tokens
    (try! (ft-mint? skill-token final-bonus user))
    
    ;; Update user balance
    (update-user-balance user (to-int final-bonus) final-bonus u0 "completion")
    
    ;; Update global counters
    (var-set total-supply (+ (var-get total-supply) final-bonus))
    (var-set total-rewards-distributed (+ (var-get total-rewards-distributed) final-bonus))
    
    ;; Record transaction
    (record-transfer CONTRACT-OWNER user final-bonus "completion")
    
    (ok final-bonus)
  )
)

;; Stake tokens for enhanced rewards
(define-public (stake-tokens (amount uint))
  (let ((user tx-sender)
        (current-balance (get-user-balance user)))
    
    ;; Initialize user if needed
    (initialize-user-account user)
    
    ;; Validation
    (asserts! (>= amount MIN-STAKE-AMOUNT) ERR-INVALID-AMOUNT)
    (asserts! (>= current-balance amount) ERR-INSUFFICIENT-BALANCE)
    (asserts! (is-none (map-get? user-stakes user)) ERR-ALREADY-CLAIMED)
    
    ;; Create stake record
    (map-set user-stakes user {
      staked-amount: amount,
      stake-start-block: burn-block-height,
      stake-end-block: (+ burn-block-height STAKE-DURATION-BLOCKS),
      rewards-earned: u0,
      active: true
    })
    
    ;; Burn staked tokens
    (try! (ft-burn? skill-token amount user))
    
    ;; Update user balance
    (update-user-balance user (- 0 (to-int amount)) u0 amount "stake")
    
    ;; Record transaction
    (record-transfer user CONTRACT-OWNER amount "stake")
    
    (ok true)
  )
)

;; Unstake tokens after lock period
(define-public (unstake-tokens)
  (let ((user tx-sender)
        (stake-info (unwrap! (map-get? user-stakes user) ERR-NOT-FOUND)))
    
    ;; Validation
    (asserts! (get active stake-info) ERR-INSUFFICIENT-STAKE)
    (asserts! (>= burn-block-height (get stake-end-block stake-info)) ERR-UNAUTHORIZED)
    
    ;; Calculate rewards based on stake duration
    (let ((stake-duration (- burn-block-height (get stake-start-block stake-info)))
          (reward-amount (/ (* (get staked-amount stake-info) stake-duration) u10000))
          (total-return (+ (get staked-amount stake-info) reward-amount)))
      
      ;; Update stake record to inactive
      (map-set user-stakes user
        (merge stake-info {
          rewards-earned: reward-amount,
          active: false
        })
      )
      
      ;; Mint back tokens plus rewards
      (try! (ft-mint? skill-token total-return user))
      
      ;; Update user balance
      (update-user-balance user (to-int total-return) reward-amount u0 "unstake")
      
      ;; Record transaction
      (record-transfer CONTRACT-OWNER user total-return "unstake")
      
      (ok total-return)
    )
  )
)

;; Transfer tokens between users
(define-public (transfer-tokens (recipient principal) (amount uint) (memo (optional (buff 34))))
  (let ((sender tx-sender))
    ;; Initialize accounts
    (initialize-user-account sender)
    (initialize-user-account recipient)
    
    ;; Validation
    (asserts! (is-valid-amount amount) ERR-INVALID-AMOUNT)
    (asserts! (>= (get-user-balance sender) amount) ERR-INSUFFICIENT-BALANCE)
    
    ;; Transfer tokens
    (try! (ft-transfer? skill-token amount sender recipient))
    
    ;; Update balances
    (update-user-balance sender (- 0 (to-int amount)) u0 amount "transfer")
    (update-user-balance recipient (to-int amount) amount u0 "transfer")
    
    ;; Record transaction
    (record-transfer sender recipient amount "transfer")
    
    (ok true)
  )
)

;; Read-only functions

;; Get user's token balance
(define-read-only (get-user-balance (user principal))
  (default-to u0 (get balance (map-get? user-balances user)))
)

;; Get user's complete balance information
(define-read-only (get-user-info (user principal))
  (default-to {
    balance: u0, total-earned: u0, total-spent: u0,
    milestone-rewards: u0, mentor-rewards: u0, verification-rewards: u0,
    last-activity: u0
  } (map-get? user-balances user))
)

;; Get user's staking information
(define-read-only (get-user-stake (user principal))
  (map-get? user-stakes user)
)

;; Get milestone reward information
(define-read-only (get-milestone-reward (user principal) (milestone-id uint))
  (map-get? milestone-rewards { user: user, milestone-id: milestone-id })
)

;; Get mentor session information
(define-read-only (get-mentor-session (mentor principal) (mentee principal) (session-id uint))
  (map-get? mentor-sessions { mentor: mentor, mentee: mentee, session-id: session-id })
)

;; Get skill completion information
(define-read-only (get-skill-completion (user principal) (skill-id uint))
  (map-get? skill-completions { user: user, skill-id: skill-id })
)

;; Get transfer history
(define-read-only (get-transfer (transfer-id uint))
  (map-get? transfer-history transfer-id)
)

;; Get platform token statistics
(define-read-only (get-token-stats)
  {
    total-supply: (var-get total-supply),
    total-rewards-distributed: (var-get total-rewards-distributed),
    total-users: (var-get total-users),
    reward-pool-balance: (var-get reward-pool-balance),
    next-transfer-id: (var-get next-transfer-id),
    next-session-id: (var-get next-session-id)
  }
)

;; Get token name (SIP-010 standard)
(define-read-only (get-name)
  (ok "SkillFi Token")
)

;; Get token symbol (SIP-010 standard)
(define-read-only (get-symbol)
  (ok "SKILL")
)

;; Get token decimals (SIP-010 standard)
(define-read-only (get-decimals)
  (ok u0)
)

;; Get total supply (SIP-010 standard)
(define-read-only (get-total-supply)
  (ok (ft-get-supply skill-token))
)

;; Get token balance (SIP-010 standard)
(define-read-only (get-balance (user principal))
  (ok (ft-get-balance skill-token user))
)

