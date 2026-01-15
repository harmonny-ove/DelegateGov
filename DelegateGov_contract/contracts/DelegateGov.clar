;; title: DelegateGov
;; version: 1.0.0
;; summary: Proxy voting solution for corporate governance
;; description: Enables remote shareholder participation through tokenized voting rights and delegated voting mechanisms

;; traits
;;

;; token definitions
;; Voting rights token - represents shareholder voting power
(define-fungible-token voting-rights)

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u101))
(define-constant ERR-PROPOSAL-NOT-ACTIVE (err u102))
(define-constant ERR-ALREADY-VOTED (err u103))
(define-constant ERR-NO-VOTING-POWER (err u104))
(define-constant ERR-INVALID-DELEGATE (err u105))
(define-constant ERR-SELF-DELEGATION (err u106))
(define-constant ERR-PROPOSAL-EXPIRED (err u107))
(define-constant ERR-INSUFFICIENT-BALANCE (err u108))
(define-constant ERR-INVALID-AMOUNT (err u109))
(define-constant ERR-DELEGATION-EXISTS (err u110))
(define-constant ERR-NO-DELEGATION (err u111))

;; Proposal status constants
(define-constant STATUS-PENDING u0)
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-PASSED u2)
(define-constant STATUS-REJECTED u3)
(define-constant STATUS-EXECUTED u4)

;; data vars
(define-data-var proposal-counter uint u0)
(define-data-var total-shareholders uint u0)
(define-data-var quorum-percentage uint u50) ;; 50% quorum required
(define-data-var voting-period uint u1440) ;; Default voting period in blocks (~10 days at ~10 min/block)

;; data maps

;; Proposal storage
(define-map proposals
    { proposal-id: uint }
    {
        title: (string-ascii 100),
        description: (string-ascii 500),
        proposer: principal,
        start-block: uint,
        end-block: uint,
        votes-for: uint,
        votes-against: uint,
        votes-abstain: uint,
        status: uint,
        executed: bool
    }
)

;; Track who has voted on which proposal
(define-map voter-records
    { proposal-id: uint, voter: principal }
    { voted: bool, vote-choice: uint, vote-weight: uint }
)

;; Delegation mapping - who delegated to whom
(define-map delegations
    { delegator: principal }
    { delegate: principal, amount: uint }
)

;; Track total delegated voting power received by each delegate
(define-map delegate-power
    { delegate: principal }
    { total-power: uint, delegator-count: uint }
)

;; Shareholder registry
(define-map shareholders
    { shareholder: principal }
    { registered: bool, registration-block: uint }
)

;; public functions

;; Register a new shareholder and mint initial voting rights
(define-public (register-shareholder (shareholder principal) (initial-shares uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (> initial-shares u0) ERR-INVALID-AMOUNT)
        (map-set shareholders
            { shareholder: shareholder }
            { registered: true, registration-block: stacks-block-height }
        )
        (var-set total-shareholders (+ (var-get total-shareholders) u1))
        (ft-mint? voting-rights initial-shares shareholder)
    )
)

;; Mint additional voting rights to existing shareholder
(define-public (mint-voting-rights (recipient principal) (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (is-shareholder recipient) ERR-NOT-AUTHORIZED)
        (ft-mint? voting-rights amount recipient)
    )
)

;; Transfer voting rights between shareholders
(define-public (transfer-voting-rights (amount uint) (recipient principal))
    (begin
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (is-shareholder recipient) ERR-NOT-AUTHORIZED)
        (asserts! (is-shareholder tx-sender) ERR-NOT-AUTHORIZED)
        (ft-transfer? voting-rights amount tx-sender recipient)
    )
)

;; Delegate voting power to another address
(define-public (delegate-votes (delegate principal) (amount uint))
    (let
        (
            (current-balance (ft-get-balance voting-rights tx-sender))
            (existing-delegation (map-get? delegations { delegator: tx-sender }))
        )
        (asserts! (not (is-eq tx-sender delegate)) ERR-SELF-DELEGATION)
        (asserts! (is-shareholder delegate) ERR-INVALID-DELEGATE)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (>= current-balance amount) ERR-INSUFFICIENT-BALANCE)
        (asserts! (is-none existing-delegation) ERR-DELEGATION-EXISTS)

        ;; Record delegation
        (map-set delegations
            { delegator: tx-sender }
            { delegate: delegate, amount: amount }
        )

        ;; Update delegate's total power
        (let
            (
                (current-power (default-to { total-power: u0, delegator-count: u0 }
                    (map-get? delegate-power { delegate: delegate })))
            )
            (map-set delegate-power
                { delegate: delegate }
                {
                    total-power: (+ (get total-power current-power) amount),
                    delegator-count: (+ (get delegator-count current-power) u1)
                }
            )
        )
        (ok true)
    )
)

;; Revoke delegation
(define-public (revoke-delegation)
    (let
        (
            (delegation (unwrap! (map-get? delegations { delegator: tx-sender }) ERR-NO-DELEGATION))
            (delegate (get delegate delegation))
            (amount (get amount delegation))
            (current-power (unwrap! (map-get? delegate-power { delegate: delegate }) ERR-NO-DELEGATION))
        )
        ;; Remove delegation record
        (map-delete delegations { delegator: tx-sender })

        ;; Update delegate's power
        (map-set delegate-power
            { delegate: delegate }
            {
                total-power: (- (get total-power current-power) amount),
                delegator-count: (- (get delegator-count current-power) u1)
            }
        )
        (ok true)
    )
)

;; Create a new proposal
(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)))
    (let
        (
            (proposal-id (+ (var-get proposal-counter) u1))
            (start-block stacks-block-height)
            (end-block (+ stacks-block-height (var-get voting-period)))
        )
        (asserts! (is-shareholder tx-sender) ERR-NOT-AUTHORIZED)
        (asserts! (> (get-voting-power tx-sender) u0) ERR-NO-VOTING-POWER)

        (map-set proposals
            { proposal-id: proposal-id }
            {
                title: title,
                description: description,
                proposer: tx-sender,
                start-block: start-block,
                end-block: end-block,
                votes-for: u0,
                votes-against: u0,
                votes-abstain: u0,
                status: STATUS-ACTIVE,
                executed: false
            }
        )
        (var-set proposal-counter proposal-id)
        (ok proposal-id)
    )
)

;; Cast a vote on a proposal
;; vote-choice: 1 = for, 2 = against, 3 = abstain
(define-public (cast-vote (proposal-id uint) (vote-choice uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
            (voter-power (get-voting-power tx-sender))
            (existing-vote (map-get? voter-records { proposal-id: proposal-id, voter: tx-sender }))
        )
        (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-PROPOSAL-NOT-ACTIVE)
        (asserts! (<= stacks-block-height (get end-block proposal)) ERR-PROPOSAL-EXPIRED)
        (asserts! (is-none existing-vote) ERR-ALREADY-VOTED)
        (asserts! (> voter-power u0) ERR-NO-VOTING-POWER)

        ;; Record the vote
        (map-set voter-records
            { proposal-id: proposal-id, voter: tx-sender }
            { voted: true, vote-choice: vote-choice, vote-weight: voter-power }
        )

        ;; Update proposal vote counts
        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal
                {
                    votes-for: (if (is-eq vote-choice u1)
                        (+ (get votes-for proposal) voter-power)
                        (get votes-for proposal)),
                    votes-against: (if (is-eq vote-choice u2)
                        (+ (get votes-against proposal) voter-power)
                        (get votes-against proposal)),
                    votes-abstain: (if (is-eq vote-choice u3)
                        (+ (get votes-abstain proposal) voter-power)
                        (get votes-abstain proposal))
                }
            )
        )
        (ok true)
    )
)

;; Finalize a proposal after voting period ends
(define-public (finalize-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-PROPOSAL-NOT-FOUND))
            (total-votes (+ (+ (get votes-for proposal) (get votes-against proposal)) (get votes-abstain proposal)))
            (total-supply (ft-get-supply voting-rights))
            (quorum-threshold (/ (* total-supply (var-get quorum-percentage)) u100))
            (new-status (if (and (>= total-votes quorum-threshold) (> (get votes-for proposal) (get votes-against proposal)))
                STATUS-PASSED
                STATUS-REJECTED
            ))
        )
        (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-PROPOSAL-NOT-ACTIVE)
        (asserts! (> stacks-block-height (get end-block proposal)) ERR-PROPOSAL-NOT-ACTIVE)

        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal { status: new-status })
        )
        (ok new-status)
    )
)

;; Admin function to update quorum percentage
(define-public (set-quorum-percentage (new-quorum uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (<= new-quorum u100) ERR-INVALID-AMOUNT)
        (var-set quorum-percentage new-quorum)
        (ok true)
    )
)

;; Admin function to update voting period
(define-public (set-voting-period (new-period uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (> new-period u0) ERR-INVALID-AMOUNT)
        (var-set voting-period new-period)
        (ok true)
    )
)

;; read only functions

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals { proposal-id: proposal-id })
)

;; Get voter record for a specific proposal
(define-read-only (get-voter-record (proposal-id uint) (voter principal))
    (map-get? voter-records { proposal-id: proposal-id, voter: voter })
)

;; Get delegation info for an address
(define-read-only (get-delegation (delegator principal))
    (map-get? delegations { delegator: delegator })
)

;; Get total delegated power for a delegate
(define-read-only (get-delegate-power (delegate principal))
    (default-to { total-power: u0, delegator-count: u0 }
        (map-get? delegate-power { delegate: delegate }))
)

;; Calculate total voting power for an address (own tokens + delegated power)
(define-read-only (get-voting-power (voter principal))
    (let
        (
            (own-balance (ft-get-balance voting-rights voter))
            (delegated-power (get total-power (get-delegate-power voter)))
            (delegation (map-get? delegations { delegator: voter }))
            (delegated-away (match delegation
                deleg (get amount deleg)
                u0
            ))
        )
        ;; Own balance minus what's delegated away, plus received delegations
        (+ (- own-balance delegated-away) delegated-power)
    )
)

;; Check if address is registered shareholder
(define-read-only (is-shareholder (address principal))
    (match (map-get? shareholders { shareholder: address })
        shareholder-data (get registered shareholder-data)
        false
    )
)

;; Get voting rights balance
(define-read-only (get-voting-rights-balance (owner principal))
    (ft-get-balance voting-rights owner)
)

;; Get total voting rights supply
(define-read-only (get-total-voting-rights)
    (ft-get-supply voting-rights)
)

;; Get current proposal count
(define-read-only (get-proposal-count)
    (var-get proposal-counter)
)

;; Get total shareholder count
(define-read-only (get-total-shareholders)
    (var-get total-shareholders)
)

;; Get current quorum percentage
(define-read-only (get-quorum-percentage)
    (var-get quorum-percentage)
)

;; Get current voting period
(define-read-only (get-voting-period)
    (var-get voting-period)
)

;; Check if proposal has reached quorum
(define-read-only (has-quorum (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal
        (let
            (
                (total-votes (+ (+ (get votes-for proposal) (get votes-against proposal)) (get votes-abstain proposal)))
                (total-supply (ft-get-supply voting-rights))
                (quorum-threshold (/ (* total-supply (var-get quorum-percentage)) u100))
            )
            (>= total-votes quorum-threshold)
        )
        false
    )
)

;; Get proposal status as string representation
(define-read-only (get-proposal-status (proposal-id uint))
    (match (map-get? proposals { proposal-id: proposal-id })
        proposal (get status proposal)
        u0
    )
)

;; private functions

