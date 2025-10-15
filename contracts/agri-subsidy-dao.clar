;; title: agri-subsidy-dao
;; version: 1.0.0
;; summary: Tokenized Agricultural Subsidy DAO for transparent farmer payouts
;; description: A decentralized autonomous organization that manages agricultural subsidies through democratic voting and transparent fund distribution

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u1001))
(define-constant ERR_INVALID_PROPOSAL (err u1002))
(define-constant ERR_PROPOSAL_NOT_ACTIVE (err u1003))
(define-constant ERR_ALREADY_VOTED (err u1004))
(define-constant ERR_INSUFFICIENT_FUNDS (err u1005))
(define-constant ERR_PROPOSAL_EXPIRED (err u1006))
(define-constant ERR_NOT_MEMBER (err u1007))
(define-constant ERR_INVALID_AMOUNT (err u1008))
(define-constant ERR_MEMBER_EXISTS (err u1009))

(define-constant PROPOSAL_DURATION u144) ;; ~1 day in blocks
(define-constant MIN_QUORUM u50) ;; 50% quorum required
(define-constant VOTING_THRESHOLD u51) ;; 51% approval needed

;; data vars
(define-data-var dao-initialized bool false)
(define-data-var total-members uint u0)
(define-data-var total-proposals uint u0)
(define-data-var treasury-balance uint u0)
(define-data-var governance-token-supply uint u0)

;; data maps
(define-map members principal 
  {
    governance-tokens: uint,
    join-block: uint,
    is-active: bool
  }
)

(define-map proposals uint 
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    amount: uint,
    recipient: principal,
    start-block: uint,
    end-block: uint,
    votes-for: uint,
    votes-against: uint,
    total-votes: uint,
    executed: bool,
    proposal-type: (string-ascii 20) ;; "subsidy", "treasury", "governance"
  }
)

(define-map votes 
  { proposal-id: uint, voter: principal }
  {
    vote: bool, ;; true = for, false = against
    voting-power: uint,
    block-height: uint
  }
)

(define-map treasury-deposits principal uint)

;; public functions

;; Initialize the DAO with founding parameters
(define-public (initialize-dao (founding-members (list 10 principal)) (initial-tokens-per-member uint))
  (begin
    (asserts! (not (var-get dao-initialized)) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (asserts! (> initial-tokens-per-member u0) ERR_INVALID_AMOUNT)
    
    ;; Add founding members
    (map add-founding-member founding-members)
    
    ;; Set initial governance token supply
    (var-set governance-token-supply (* (len founding-members) initial-tokens-per-member))
    (var-set dao-initialized true)
    
    (ok true)
  )
)

;; Add a new member to the DAO
(define-public (add-member (new-member principal) (initial-tokens uint))
  (begin
    (asserts! (is-member tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (is-none (map-get? members new-member)) ERR_MEMBER_EXISTS)
    (asserts! (> initial-tokens u0) ERR_INVALID_AMOUNT)
    
    (map-set members new-member {
      governance-tokens: initial-tokens,
      join-block: stacks-block-height,
      is-active: true
    })
    
    (var-set total-members (+ (var-get total-members) u1))
    (var-set governance-token-supply (+ (var-get governance-token-supply) initial-tokens))
    
    (ok true)
  )
)

;; Create a new proposal for subsidy allocation
(define-public (create-proposal 
    (title (string-ascii 100))
    (description (string-ascii 500))
    (amount uint)
    (recipient principal)
    (proposal-type (string-ascii 20))
  )
  (let 
    (
      (proposal-id (+ (var-get total-proposals) u1))
      (end-block (+ stacks-block-height PROPOSAL_DURATION))
    )
    (asserts! (is-member tx-sender) ERR_NOT_MEMBER)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (<= amount (var-get treasury-balance)) ERR_INSUFFICIENT_FUNDS)
    
    (map-set proposals proposal-id {
      proposer: tx-sender,
      title: title,
      description: description,
      amount: amount,
      recipient: recipient,
      start-block: stacks-block-height,
      end-block: end-block,
      votes-for: u0,
      votes-against: u0,
      total-votes: u0,
      executed: false,
      proposal-type: proposal-type
    })
    
    (var-set total-proposals proposal-id)
    (ok proposal-id)
  )
)

;; Vote on a proposal
(define-public (vote-on-proposal (proposal-id uint) (vote bool))
  (let 
    (
      (proposal (unwrap! (map-get? proposals proposal-id) ERR_INVALID_PROPOSAL))
      (member-info (unwrap! (map-get? members tx-sender) ERR_NOT_MEMBER))
      (voting-power (get governance-tokens member-info))
    )
    (asserts! (< stacks-block-height (get end-block proposal)) ERR_PROPOSAL_EXPIRED)
    (asserts! (is-none (map-get? votes { proposal-id: proposal-id, voter: tx-sender })) ERR_ALREADY_VOTED)
    (asserts! (get is-active member-info) ERR_NOT_MEMBER)
    
    ;; Record the vote
    (map-set votes 
      { proposal-id: proposal-id, voter: tx-sender }
      {
        vote: vote,
        voting-power: voting-power,
        block-height: stacks-block-height
      }
    )
    
    ;; Update proposal vote counts
    (if vote
      (map-set proposals proposal-id 
        (merge proposal { 
          votes-for: (+ (get votes-for proposal) voting-power),
          total-votes: (+ (get total-votes proposal) voting-power)
        })
      )
      (map-set proposals proposal-id 
        (merge proposal { 
          votes-against: (+ (get votes-against proposal) voting-power),
          total-votes: (+ (get total-votes proposal) voting-power)
        })
      )
    )
    
    (ok true)
  )
)

;; Execute an approved proposal
(define-public (execute-proposal (proposal-id uint))
  (let 
    (
      (proposal (unwrap! (map-get? proposals proposal-id) ERR_INVALID_PROPOSAL))
      (total-supply (var-get governance-token-supply))
      (quorum-met (>= (* (get total-votes proposal) u100) (* total-supply MIN_QUORUM)))
      (approval-met (>= (* (get votes-for proposal) u100) (* (get total-votes proposal) VOTING_THRESHOLD)))
    )
    (asserts! (>= stacks-block-height (get end-block proposal)) ERR_PROPOSAL_NOT_ACTIVE)
    (asserts! (not (get executed proposal)) ERR_INVALID_PROPOSAL)
    (asserts! quorum-met ERR_INVALID_PROPOSAL)
    (asserts! approval-met ERR_INVALID_PROPOSAL)
    
    ;; Execute the proposal
    (if (is-eq (get proposal-type proposal) "subsidy")
      (try! (distribute-subsidy (get recipient proposal) (get amount proposal)))
      (try! (transfer-from-treasury (get recipient proposal) (get amount proposal)))
    )
    
    ;; Mark proposal as executed
    (map-set proposals proposal-id (merge proposal { executed: true }))
    
    (ok true)
  )
)

;; Deposit funds to the treasury
(define-public (deposit-funds (amount uint))
  (begin
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update treasury balance
    (var-set treasury-balance (+ (var-get treasury-balance) amount))
    
    ;; Track individual deposits
    (map-set treasury-deposits tx-sender 
      (+ (default-to u0 (map-get? treasury-deposits tx-sender)) amount)
    )
    
    (ok true)
  )
)

;; read only functions

;; Check if an address is a DAO member
(define-read-only (is-member (account principal))
  (match (map-get? members account)
    member-info (get is-active member-info)
    false
  )
)

;; Get member information
(define-read-only (get-member-info (account principal))
  (map-get? members account)
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

;; Get vote information
(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get treasury balance
(define-read-only (get-treasury-balance)
  (var-get treasury-balance)
)

;; Get total members
(define-read-only (get-total-members)
  (var-get total-members)
)

;; Get total proposals
(define-read-only (get-total-proposals)
  (var-get total-proposals)
)

;; Get governance token supply
(define-read-only (get-governance-token-supply)
  (var-get governance-token-supply)
)

;; Check if proposal can be executed
(define-read-only (can-execute-proposal (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal
    (let 
      (
        (total-supply (var-get governance-token-supply))
        (quorum-met (>= (* (get total-votes proposal) u100) (* total-supply MIN_QUORUM)))
        (approval-met (>= (* (get votes-for proposal) u100) (* (get total-votes proposal) VOTING_THRESHOLD)))
        (voting-ended (>= stacks-block-height (get end-block proposal)))
      )
      (and quorum-met approval-met voting-ended (not (get executed proposal)))
    )
    false
  )
)

;; private functions

;; Add founding member helper
(define-private (add-founding-member (member principal))
  (begin
    (map-set members member {
      governance-tokens: u100, ;; Each founding member gets 100 tokens
      join-block: stacks-block-height,
      is-active: true
    })
    (var-set total-members (+ (var-get total-members) u1))
    true
  )
)

;; Distribute subsidy to farmer
(define-private (distribute-subsidy (farmer principal) (amount uint))
  (begin
    (asserts! (<= amount (var-get treasury-balance)) ERR_INSUFFICIENT_FUNDS)
    
    ;; Transfer funds from contract to farmer
    (try! (as-contract (stx-transfer? amount tx-sender farmer)))
    
    ;; Update treasury balance
    (var-set treasury-balance (- (var-get treasury-balance) amount))
    
    (ok true)
  )
)

;; Transfer from treasury for non-subsidy purposes
(define-private (transfer-from-treasury (recipient principal) (amount uint))
  (begin
    (asserts! (<= amount (var-get treasury-balance)) ERR_INSUFFICIENT_FUNDS)
    
    ;; Transfer funds from contract to recipient
    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    
    ;; Update treasury balance
    (var-set treasury-balance (- (var-get treasury-balance) amount))
    
    (ok true)
  )
)
