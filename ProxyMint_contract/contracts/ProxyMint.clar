;; title: ProxyMint
;; version: 1.0.0
;; summary: Shareholder proposal submission and board-nominee endorsement system
;; description: ProxyMint is a blockchain-native system that allows shareholders to
;;   submit proposals, nominate board candidates, and endorse nominees through
;;   on-chain voting with stake-weighted governance.

;; =====================
;; Constants
;; =====================

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-REGISTERED (err u101))
(define-constant ERR-NOT-SHAREHOLDER (err u102))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u103))
(define-constant ERR-NOMINEE-NOT-FOUND (err u104))
(define-constant ERR-ALREADY-VOTED (err u105))
(define-constant ERR-PROPOSAL-CLOSED (err u106))
(define-constant ERR-INVALID-AMOUNT (err u107))
(define-constant ERR-NOMINEE-ALREADY-EXISTS (err u108))
(define-constant ERR-ALREADY-ENDORSED (err u109))
(define-constant ERR-PROPOSAL-ACTIVE (err u110))
(define-constant ERR-ZERO-SHARES (err u111))

;; Proposal status
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-CLOSED u2)
(define-constant STATUS-APPROVED u3)
(define-constant STATUS-REJECTED u4)

;; =====================
;; Data Variables
;; =====================

;; Auto-incrementing counters
(define-data-var proposal-counter uint u0)
(define-data-var nominee-counter uint u0)
(define-data-var total-shares uint u0)

;; Quorum threshold as a percentage (e.g. u50 = 50%)
(define-data-var quorum-threshold uint u50)

;; =====================
;; Data Maps
;; =====================

;; Shareholder registry: principal -> share count
(define-map shareholders principal uint)

;; Proposals
(define-map proposals uint {
    proposer: principal,
    title: (string-ascii 80),
    description: (string-ascii 256),
    status: uint,
    votes-for: uint,
    votes-against: uint,
    created-at: uint,
    closed-at: uint
})

;; Track which shareholders have voted on which proposals
(define-map proposal-votes { proposal-id: uint, voter: principal } bool)

;; Board nominees
(define-map nominees uint {
    nominator: principal,
    name: (string-ascii 80),
    address: principal,
    endorsements: uint,
    created-at: uint
})

;; Track which shareholders have endorsed which nominees
(define-map nominee-endorsements { nominee-id: uint, endorser: principal } bool)

;; =====================
;; Private Functions
;; =====================

;; Check if caller is the contract owner
(define-private (is-owner)
    (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if a principal is a registered shareholder
(define-private (is-shareholder (who principal))
    (is-some (map-get? shareholders who))
)

;; Get share count for a principal (defaults to 0)
(define-private (get-share-count (who principal))
    (default-to u0 (map-get? shareholders who))
)

;; =====================
;; Public Functions
;; =====================

;; --- Shareholder Management (owner-only) ---

;; Register a new shareholder with a given number of shares
(define-public (register-shareholder (who principal) (shares uint))
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (asserts! (> shares u0) ERR-ZERO-SHARES)
        (asserts! (is-none (map-get? shareholders who)) ERR-ALREADY-REGISTERED)
        (map-set shareholders who shares)
        (var-set total-shares (+ (var-get total-shares) shares))
        (ok true)
    )
)

;; Update the share count of an existing shareholder
(define-public (update-shares (who principal) (new-shares uint))
    (let (
        (current-shares (get-share-count who))
    )
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (asserts! (> new-shares u0) ERR-ZERO-SHARES)
        (asserts! (is-shareholder who) ERR-NOT-SHAREHOLDER)
        (map-set shareholders who new-shares)
        (var-set total-shares (+ (- (var-get total-shares) current-shares) new-shares))
        (ok true)
    )
)

;; Remove a shareholder
(define-public (remove-shareholder (who principal))
    (let (
        (current-shares (get-share-count who))
    )
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (asserts! (is-shareholder who) ERR-NOT-SHAREHOLDER)
        (map-delete shareholders who)
        (var-set total-shares (- (var-get total-shares) current-shares))
        (ok true)
    )
)

;; Update quorum threshold (owner-only)
(define-public (set-quorum-threshold (new-threshold uint))
    (begin
        (asserts! (is-owner) ERR-NOT-AUTHORIZED)
        (asserts! (and (> new-threshold u0) (<= new-threshold u100)) ERR-INVALID-AMOUNT)
        (var-set quorum-threshold new-threshold)
        (ok true)
    )
)

;; --- Proposal Management ---

;; Submit a new shareholder proposal
(define-public (submit-proposal (title (string-ascii 80)) (description (string-ascii 256)))
    (let (
        (proposal-id (+ (var-get proposal-counter) u1))
    )
        (asserts! (is-shareholder tx-sender) ERR-NOT-SHAREHOLDER)
        (map-set proposals proposal-id {
            proposer: tx-sender,
            title: title,
            description: description,
            status: STATUS-ACTIVE,
            votes-for: u0,
            votes-against: u0,
            created-at: stacks-block-height,
            closed-at: u0
        })
        (var-set proposal-counter proposal-id)
        (ok proposal-id)
    )
)

;; Vote on a proposal (true = for, false = against)
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (voter-shares (get-share-count tx-sender))
    )
        (asserts! (is-shareholder tx-sender) ERR-NOT-SHAREHOLDER)
        (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-PROPOSAL-CLOSED)
        (asserts! (is-none (map-get? proposal-votes { proposal-id: proposal-id, voter: tx-sender })) ERR-ALREADY-VOTED)
        (map-set proposal-votes { proposal-id: proposal-id, voter: tx-sender } true)
        (if vote-for
            (map-set proposals proposal-id (merge proposal { votes-for: (+ (get votes-for proposal) voter-shares) }))
            (map-set proposals proposal-id (merge proposal { votes-against: (+ (get votes-against proposal) voter-shares) }))
        )
        (ok true)
    )
)

;; Close a proposal and determine outcome (owner or proposer only)
(define-public (close-proposal (proposal-id uint))
    (let (
        (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (total (var-get total-shares))
        (total-votes (+ (get votes-for proposal) (get votes-against proposal)))
        (quorum (var-get quorum-threshold))
        ;; Check if quorum is met: total-votes * 100 >= total * quorum
        (quorum-met (>= (* total-votes u100) (* total quorum)))
        (majority-for (> (get votes-for proposal) (get votes-against proposal)))
        (new-status (if (and quorum-met majority-for) STATUS-APPROVED STATUS-REJECTED))
    )
        (asserts! (or (is-owner) (is-eq tx-sender (get proposer proposal))) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-PROPOSAL-CLOSED)
        (map-set proposals proposal-id (merge proposal {
            status: new-status,
            closed-at: stacks-block-height
        }))
        (ok new-status)
    )
)

;; --- Nominee Management ---

;; Nominate a board candidate
(define-public (nominate-candidate (name (string-ascii 80)) (candidate-address principal))
    (let (
        (nominee-id (+ (var-get nominee-counter) u1))
    )
        (asserts! (is-shareholder tx-sender) ERR-NOT-SHAREHOLDER)
        (map-set nominees nominee-id {
            nominator: tx-sender,
            name: name,
            address: candidate-address,
            endorsements: u0,
            created-at: stacks-block-height
        })
        (var-set nominee-counter nominee-id)
        (ok nominee-id)
    )
)

;; Endorse a board nominee (stake-weighted)
(define-public (endorse-nominee (nominee-id uint))
    (let (
        (nominee (unwrap! (map-get? nominees nominee-id) ERR-NOMINEE-NOT-FOUND))
        (endorser-shares (get-share-count tx-sender))
    )
        (asserts! (is-shareholder tx-sender) ERR-NOT-SHAREHOLDER)
        (asserts! (is-none (map-get? nominee-endorsements { nominee-id: nominee-id, endorser: tx-sender })) ERR-ALREADY-ENDORSED)
        (map-set nominee-endorsements { nominee-id: nominee-id, endorser: tx-sender } true)
        (map-set nominees nominee-id (merge nominee {
            endorsements: (+ (get endorsements nominee) endorser-shares)
        }))
        (ok true)
    )
)

;; =====================
;; Read-Only Functions
;; =====================

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Get nominee details
(define-read-only (get-nominee (nominee-id uint))
    (map-get? nominees nominee-id)
)

;; Get shareholder share count
(define-read-only (get-shares (who principal))
    (map-get? shareholders who)
)

;; Get total shares issued
(define-read-only (get-total-shares)
    (var-get total-shares)
)

;; Get current proposal count
(define-read-only (get-proposal-count)
    (var-get proposal-counter)
)

;; Get current nominee count
(define-read-only (get-nominee-count)
    (var-get nominee-counter)
)

;; Get current quorum threshold
(define-read-only (get-quorum-threshold)
    (var-get quorum-threshold)
)

;; Check if a shareholder has voted on a proposal
(define-read-only (has-voted (proposal-id uint) (voter principal))
    (default-to false (map-get? proposal-votes { proposal-id: proposal-id, voter: voter }))
)

;; Check if a shareholder has endorsed a nominee
(define-read-only (has-endorsed (nominee-id uint) (endorser principal))
    (default-to false (map-get? nominee-endorsements { nominee-id: nominee-id, endorser: endorser }))
)

;; Check if a proposal passed quorum and was approved
(define-read-only (is-proposal-approved (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal (is-eq (get status proposal) STATUS-APPROVED)
        false
    )
)
