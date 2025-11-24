;; --------------------------------------------------------------
;; RecycLedger.clar
;; RecycLedger DAO - Smart Waste Recycling & Project Funding DAO
;; Version: 1.1
;; Notes: Readable, commented, Clarinet-friendly
;; --------------------------------------------------------------

;; -----------------------
;; Error constants
;; -----------------------
(define-constant ERR-NOT-AUTHORIZED (err u403))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-BAD-REQUEST (err u400))
(define-constant ERR-ALREADY-VOTED (err u409))
(define-constant ERR-INSUFFICIENT_BALANCE (err u402))
(define-constant ERR-ALREADY_EXECUTED (err u410))
(define-constant ERR-QUORUM_NOT_MET (err u411))

;; -----------------------
;; Admin (initial deployer)
;; -----------------------
(define-data-var admin principal tx-sender)

;; -----------------------
;; Treasury (internal token-like ledger)
;; Using an internal ledger simplifies testing in Clarinet.
;; Each "RECYCLE" token is represented as a uint balance in `balances`.
;; -----------------------
(define-map balances
  { user: principal }
  { amount: uint }
)

;; -----------------------
;; Staking ledger (voting power)
;; Users stake internal tokens to gain voting power.
;; -----------------------
(define-map stakes
  { user: principal }
  { amount: uint }
)

;; -----------------------
;; Submissions
;; Submissions are reports of recycled material awaiting admin verification.
;; Fields:
;;  - user: who submitted
;;  - weight: weight/score of recycling (uint)
;;  - verified: bool
;; -----------------------
(define-map submissions
  { id: uint }
  { user: principal, weight: uint, verified: bool }
)

(define-data-var next-submission-id uint u1)

;; -----------------------
;; Proposals
;; Fields:
;;  - creator: who submitted proposal
;;  - title: short title
;;  - description-hash: optional IPFS/hash (string-ascii 80)
;;  - amount: requested tokens from DAO treasury
;;  - votes-for: cumulative voting power in favor
;;  - executed: whether funds were disbursed
;; -----------------------
(define-map proposals
  { id: uint }
  {
    creator: principal,
    title: (string-ascii 60),
    description-hash: (string-ascii 80),
    amount: uint,
    votes-for: uint,
    executed: bool
  }
)

(define-data-var next-proposal-id uint u1)

;; -----------------------
;; Votes ledger
;; Tracks whether a given voter has voted on a proposal.
;; Key: { proposal-id, voter }
;; Value: { voted: bool }
;; -----------------------
(define-map votes
  { proposal-id: uint, voter: principal }
  { voted: bool }
)

;; -----------------------
;; Events
;; -----------------------
;; Events are emitted via `print` with a tuple that includes an `event` field,
;; e.g. (print { event: "submission-submitted", id: id, user: tx-sender, weight: weight })
;; `define-event` is not a supported Clarity function, so explicit event declarations were removed.

;; -----------------------
;; Utility / Read-only getters
;; -----------------------

(define-read-only (get-balance (user principal))
  (default-to u0 (get amount (map-get? balances { user: user })))
)

(define-read-only (get-stake (user principal))
  (default-to u0 (get amount (map-get? stakes { user: user })))
)

(define-read-only (get-next-submission-id)
  (ok (var-get next-submission-id))
)

(define-read-only (get-next-proposal-id)
  (ok (var-get next-proposal-id))
)

(define-read-only (get-submission (id uint))
  (map-get? submissions { id: id })
)

(define-read-only (get-proposal (id uint))
  (map-get? proposals { id: id })
)

(define-read-only (get-admin)
  (ok (var-get admin))
)

;; -----------------------
;; Internal helpers
;; -----------------------
(define-private (add-balance (user principal) (amt uint))
  (let ((cur (get-balance user)))
    (map-set balances { user: user } { amount: (+ cur amt) })
  )
)

(define-private (sub-balance (user principal) (amt uint))
  (let ((cur (get-balance user)))
    (if (< cur amt)
        ERR-INSUFFICIENT_BALANCE
        (begin
          (map-set balances { user: user } { amount: (- cur amt) })
          (ok true)
        )
    )
  )
)

;; -----------------------
;; Public functions
;; -----------------------

;; Donate internal tokens to DAO treasury.
;; For simplicity in this contract, a "donation" is the donor increasing their own balance
;; and then calling `donate-to-treasury` below to move tokens to the DAO pool.
;; Alternatively, a real deployment might accept STX transfers to the contract.
(define-public (mint-tokens (amount uint))
  (begin
    (asserts! (> amount u0) (err u400))
    (add-balance tx-sender amount)
    (print { event: "donation", from: tx-sender, amount: amount })
    (ok amount)
  )
)

;; To keep things simple and Clarinet-friendly, we'll treat DAO funds as the sum of
;; balances assigned to a special internal key.
(define-constant DAO-PRINCIPAL (as-contract tx-sender)) ;; placeholder principal used as internal key

(define-public (donate-to-treasury (amount uint))
  (begin
    (asserts! (> amount u0) (err u400))
    (match (sub-balance tx-sender amount)
      ok (begin
           ;; credit DAO internal balance
           (add-balance DAO-PRINCIPAL amount)
           (ok amount)
         )
      err-val (err u402)
    )
  )
)

;; Submit a recycling report. `weight` is a unitless value indicating the size/impact.
(define-public (submit-recycling (weight uint))
  (let ((id (var-get next-submission-id)))
    (begin
      (asserts! (> weight u0) (err u400))
      (map-set submissions
        { id: id }
        { user: tx-sender, weight: weight, verified: false })
      (var-set next-submission-id (+ id u1))
      (print { event: "submission-submitted", id: id, user: tx-sender, weight: weight })
      (ok id)
    )
  )
)

;; Verify a submission and reward the user.
(define-constant REWARD-MULTIPLIER u10)

(define-public (verify-submission (id uint))
  (begin
    (asserts! (> id u0) (err u400))
    (if (not (is-eq tx-sender (var-get admin)))
        ERR-NOT-AUTHORIZED
        (let ((entry (map-get? submissions { id: id })))
          (asserts! (is-some entry) (err u404))
          (let ((s (unwrap-panic entry)))
            (if (get verified s)
                (err u412) ;; already verified
                (begin
                  (map-set submissions { id: id } { user: (get user s), weight: (get weight s), verified: true })
                  (let ((reward (* (get weight s) REWARD-MULTIPLIER)))
                    (add-balance (get user s) reward)
                    (print { event: "submission-verified", id: id, user: (get user s), weight: (get weight s), reward: reward })
                    (ok reward)
                  )
                )
            )
          )
        )
    )
  )
)

;; Stake tokens to gain voting power. Stakes are locked until `unstake-tokens` is called.
(define-public (stake-tokens (amount uint))
  (begin
    (asserts! (> amount u0) (err u400))
    (match (sub-balance tx-sender amount)
      ok-val (begin
           (let ((cur (default-to u0 (get amount (map-get? stakes { user: tx-sender })))))
             (map-set stakes { user: tx-sender } { amount: (+ cur amount) })
             (print { event: "stake", user: tx-sender, amount: amount })
             (ok true)
           )
         )
      err-val (err u402)
    )
  )
)

;; Unstake tokens (returns staked tokens back to user's balance).
(define-public (unstake-tokens (amount uint))
  (let ((entry (map-get? stakes { user: tx-sender })))
    (match entry
      stake-entry
      (let ((cur (get amount stake-entry)))
        (if (< cur amount)
            ERR-INSUFFICIENT_BALANCE
            (begin
              (map-set stakes { user: tx-sender } { amount: (- cur amount) })
              (add-balance tx-sender amount)
              (print { event: "unstake", user: tx-sender, amount: amount })
              (ok true)
            )
        )
      )
      (err u404)
    )
  )
)

;; Create a proposal requesting `amount` tokens from DAO internal pool.
(define-public (create-proposal (title (string-ascii 60)) (description-hash (string-ascii 80)) (amount uint))
  (let ((id (var-get next-proposal-id)))
    (begin
      (asserts! (> amount u0) (err u400))
      (asserts! (> (len title) u0) (err u400))
      (asserts! (> (len description-hash) u0) (err u400))
      (map-set proposals
        { id: id }
        {
          creator: tx-sender,
          title: title,
          description-hash: description-hash,
          amount: amount,
          votes-for: u0,
          executed: false
        })
      (var-set next-proposal-id (+ id u1))
      (print { event: "proposal-created", id: id, creator: tx-sender, title: title, amount: amount })
      (ok id)
    )
  )
)

;; Vote on a proposal with your staked tokens.
(define-public (vote-on-proposal (proposal-id uint))
  (let ((prop (map-get? proposals { id: proposal-id })))
    (if (is-none prop)
        (err u404)
        (let ((p (unwrap-panic prop))
              (voter-stake (default-to u0 (get amount (map-get? stakes { user: tx-sender })))))
          (if (<= voter-stake u0)
              (err u402) ;; no stake -> cannot vote
              (let ((already (map-get? votes { proposal-id: proposal-id, voter: tx-sender })))
                (if (is-some already)
                    ERR-ALREADY-VOTED
                    (begin
                      ;; record vote
                      (map-set votes { proposal-id: proposal-id, voter: tx-sender } { voted: true })
                      ;; increase votes-for by voter-stake
                      (map-set proposals { id: proposal-id }
                        {
                          creator: (get creator p),
                          title: (get title p),
                          description-hash: (get description-hash p),
                          amount: (get amount p),
                          votes-for: (+ (get votes-for p) voter-stake),
                          executed: (get executed p)
                        })
                      (print { event: "vote-cast", proposal-id: proposal-id, voter: tx-sender, voting-power: voter-stake })
                      (ok voter-stake)
                    )
                )
              )
          )
        )
    )
  )
)

;; Execute proposal: disburse funds from DAO pool to the creator when quorum is met.
;; Quorum is defined here as VOTES_REQUIRED constant.
(define-constant VOTES_REQUIRED u1000)

(define-public (execute-proposal (proposal-id uint))
  (let ((prop (map-get? proposals { id: proposal-id })))
    (if (is-none prop)
        (err u404)
        (execute-proposal-impl (unwrap-panic prop))
    )
  )
)

(define-private (execute-proposal-impl (p (tuple (creator principal) (title (string-ascii 60)) (description-hash (string-ascii 80)) (amount uint) (votes-for uint) (executed bool))))
  (if (get executed p)
      ERR-ALREADY_EXECUTED
      (if (< (get votes-for p) VOTES_REQUIRED)
          ERR-QUORUM_NOT_MET
          (let ((amount (get amount p))
                (recipient (get creator p))
                (dao-bal (get-balance DAO-PRINCIPAL)))
            (if (< dao-bal amount)
                (err u413)
                (let ((sub-result (sub-balance DAO-PRINCIPAL amount)))
                  (if (is-err sub-result)
                      sub-result
                      (begin
                        (add-balance recipient amount)
                        (map-set proposals { id: (var-get next-proposal-id) }
                          {
                            creator: (get creator p),
                            title: (get title p),
                            description-hash: (get description-hash p),
                            amount: amount,
                            votes-for: (get votes-for p),
                            executed: true
                          })
                        (print { event: "proposal-executed", proposal-id: (var-get next-proposal-id), recipient: recipient, amount: amount })
                        (ok true)
                      )
                  )
                )
            )
          )
      )
  )
)

;; Admin-only: change admin
(define-public (change-admin (new-admin principal))
  (begin
    (if (not (is-eq tx-sender (var-get admin)))
        ERR-NOT-AUTHORIZED
        (let ((old (var-get admin)))
          (var-set admin new-admin)
          (print { event: "admin-changed", old-admin: old, new-admin: new-admin })
          (ok new-admin)
        )
    )
  )
)

;; -----------------------
;; End of contract
;; -----------------------
