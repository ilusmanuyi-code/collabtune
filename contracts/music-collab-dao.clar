;; CollabTune - Blockchain Music Collaboration DAO
;; A decentralized platform for collective song production and governance

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_PROJECT_NOT_FOUND (err u101))
(define-constant ERR_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_PARAMS (err u103))
(define-constant ERR_NOT_CONTRIBUTOR (err u104))
(define-constant ERR_PROJECT_COMPLETED (err u105))
(define-constant ERR_VOTING_CLOSED (err u106))
(define-constant ERR_ALREADY_VOTED (err u107))
(define-constant ERR_INSUFFICIENT_STAKE (err u108))
(define-constant ERR_MAX_CONTRIBUTORS (err u109))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u110))
(define-constant ERR_INVALID_STATUS (err u111))

;; Project status constants
(define-constant STATUS_PLANNING u1)
(define-constant STATUS_ACTIVE u2)
(define-constant STATUS_MIXING u3)
(define-constant STATUS_COMPLETED u4)
(define-constant STATUS_CANCELLED u5)

;; Contribution type constants
(define-constant CONTRIB_VOCALS u1)
(define-constant CONTRIB_PRODUCTION u2)
(define-constant CONTRIB_MIXING u3)
(define-constant CONTRIB_MASTERING u4)
(define-constant CONTRIB_LYRICS u5)
(define-constant CONTRIB_ARRANGEMENT u6)
(define-constant CONTRIB_INSTRUMENTS u7)

;; Proposal type constants
(define-constant PROPOSAL_RELEASE_DATE u1)
(define-constant PROPOSAL_ADD_CONTRIBUTOR u2)
(define-constant PROPOSAL_CHANGE_STATUS u3)
(define-constant PROPOSAL_SPLIT_ADJUSTMENT u4)
(define-constant PROPOSAL_REMOVE_CONTRIBUTOR u5)

;; Data Variables
(define-data-var project-counter uint u0)
(define-data-var contribution-counter uint u0)
(define-data-var proposal-counter uint u0)
(define-data-var platform-fee-percentage uint u5)
(define-data-var minimum-voting-period uint u144)

;; Data Maps

;; Projects map storing all collaborative music projects
(define-map projects
    { project-id: uint }
    {
        creator: principal,
        title: (string-ascii 100),
        genre: (string-ascii 50),
        status: uint,
        created-at: uint,
        target-release: uint,
        total-contributors: uint,
        max-contributors: uint,
        total-weight: uint,
        metadata-uri: (string-ascii 256),
        is-active: bool
    }
)

;; Contributors map tracking user participation in projects
(define-map contributors
    { project-id: uint, contributor: principal }
    {
        total-weight: uint,
        contribution-count: uint,
        joined-at: uint,
        ownership-percentage: uint,
        is-active: bool
    }
)

;; Contributions map storing individual work items
(define-map contributions
    { contribution-id: uint }
    {
        project-id: uint,
        contributor: principal,
        contribution-type: uint,
        weight: uint,
        timestamp: uint,
        description: (string-ascii 256),
        metadata-uri: (string-ascii 256),
        is-approved: bool
    }
)

;; Proposals map for governance decisions
(define-map proposals
    { proposal-id: uint }
    {
        project-id: uint,
        proposer: principal,
        proposal-type: uint,
        description: (string-ascii 256),
        created-at: uint,
        voting-ends: uint,
        votes-for: uint,
        votes-against: uint,
        total-votes: uint,
        is-executed: bool,
        is-active: bool,
        target-data: (string-ascii 256)
    }
)

;; Vote records tracking who voted on what
(define-map votes
    { proposal-id: uint, voter: principal }
    {
        vote-weight: uint,
        vote-for: bool,
        timestamp: uint
    }
)

;; Royalty splits for distribution tracking
(define-map royalty-splits
    { project-id: uint, contributor: principal }
    {
        percentage: uint,
        total-earned: uint,
        last-updated: uint
    }
)

;; Project contribution tracking
(define-map project-contributions
    { project-id: uint, contribution-id: uint }
    {
        exists: bool
    }
)

;; Read-Only Functions

;; Get project details
(define-read-only (get-project (project-id uint))
    (map-get? projects { project-id: project-id })
)

;; Get contributor info for a project
(define-read-only (get-contributor (project-id uint) (contributor principal))
    (map-get? contributors { project-id: project-id, contributor: contributor })
)

;; Get contribution details
(define-read-only (get-contribution (contribution-id uint))
    (map-get? contributions { contribution-id: contribution-id })
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals { proposal-id: proposal-id })
)

;; Get vote record
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Get royalty split
(define-read-only (get-royalty-split (project-id uint) (contributor principal))
    (map-get? royalty-splits { project-id: project-id, contributor: contributor })
)

;; Get project counter
(define-read-only (get-project-counter)
    (ok (var-get project-counter))
)

;; Get contribution counter
(define-read-only (get-contribution-counter)
    (ok (var-get contribution-counter))
)

;; Get proposal counter
(define-read-only (get-proposal-counter)
    (ok (var-get proposal-counter))
)

;; Calculate ownership percentage for a contributor
(define-read-only (calculate-ownership-percentage (project-id uint) (contributor principal))
    (let
        (
            (project-data (unwrap! (get-project project-id) ERR_PROJECT_NOT_FOUND))
            (contributor-data (unwrap! (get-contributor project-id contributor) ERR_NOT_CONTRIBUTOR))
            (total-weight (get total-weight project-data))
            (contributor-weight (get total-weight contributor-data))
        )
        (if (is-eq total-weight u0)
            (ok u0)
            (ok (/ (* contributor-weight u10000) total-weight))
        )
    )
)

;; Check if address is a contributor on a project
(define-read-only (is-project-contributor (project-id uint) (address principal))
    (match (get-contributor project-id address)
        contributor-data (get is-active contributor-data)
        false
    )
)

;; Get voting power for an address on a project
(define-read-only (get-voting-power (project-id uint) (voter principal))
    (match (get-contributor project-id voter)
        contributor-data (ok (get total-weight contributor-data))
        ERR_NOT_CONTRIBUTOR
    )
)

;; Public Functions

;; Create a new collaborative music project
(define-public (create-project 
    (title (string-ascii 100))
    (genre (string-ascii 50))
    (target-release uint)
    (max-contributors uint)
    (metadata-uri (string-ascii 256))
)
    (let
        (
            (project-id (+ (var-get project-counter) u1))
            (current-block stacks-block-height)
        )
        (asserts! (> max-contributors u0) ERR_INVALID_PARAMS)
        (asserts! (> target-release current-block) ERR_INVALID_PARAMS)
        (asserts! (> (len title) u0) ERR_INVALID_PARAMS)
        
        (map-set projects
            { project-id: project-id }
            {
                creator: tx-sender,
                title: title,
                genre: genre,
                status: STATUS_PLANNING,
                created-at: current-block,
                target-release: target-release,
                total-contributors: u1,
                max-contributors: max-contributors,
                total-weight: u0,
                metadata-uri: metadata-uri,
                is-active: true
            }
        )
        
        (map-set contributors
            { project-id: project-id, contributor: tx-sender }
            {
                total-weight: u0,
                contribution-count: u0,
                joined-at: current-block,
                ownership-percentage: u0,
                is-active: true
            }
        )
        
        (var-set project-counter project-id)
        (ok project-id)
    )
)

;; Add a contribution to a project
(define-public (add-contribution
    (project-id uint)
    (contribution-type uint)
    (weight uint)
    (description (string-ascii 256))
    (metadata-uri (string-ascii 256))
)
    (let
        (
            (contribution-id (+ (var-get contribution-counter) u1))
            (project-data (unwrap! (get-project project-id) ERR_PROJECT_NOT_FOUND))
            (contributor-data (unwrap! (get-contributor project-id tx-sender) ERR_NOT_CONTRIBUTOR))
            (current-block stacks-block-height)
        )
        (asserts! (get is-active project-data) ERR_PROJECT_COMPLETED)
        (asserts! (not (is-eq (get status project-data) STATUS_COMPLETED)) ERR_PROJECT_COMPLETED)
        (asserts! (> weight u0) ERR_INVALID_PARAMS)
        (asserts! (<= contribution-type CONTRIB_INSTRUMENTS) ERR_INVALID_PARAMS)
        (asserts! (>= contribution-type CONTRIB_VOCALS) ERR_INVALID_PARAMS)
        
        (map-set contributions
            { contribution-id: contribution-id }
            {
                project-id: project-id,
                contributor: tx-sender,
                contribution-type: contribution-type,
                weight: weight,
                timestamp: current-block,
                description: description,
                metadata-uri: metadata-uri,
                is-approved: true
            }
        )
        
        (map-set project-contributions
            { project-id: project-id, contribution-id: contribution-id }
            { exists: true }
        )
        
        (map-set contributors
            { project-id: project-id, contributor: tx-sender }
            {
                total-weight: (+ (get total-weight contributor-data) weight),
                contribution-count: (+ (get contribution-count contributor-data) u1),
                joined-at: (get joined-at contributor-data),
                ownership-percentage: (get ownership-percentage contributor-data),
                is-active: true
            }
        )
        
        (map-set projects
            { project-id: project-id }
            (merge project-data { 
                total-weight: (+ (get total-weight project-data) weight)
            })
        )
        
        (try! (update-royalty-splits project-id))
        (var-set contribution-counter contribution-id)
        (ok contribution-id)
    )
)

;; Join a project as a new contributor
(define-public (join-project (project-id uint))
    (let
        (
            (project-data (unwrap! (get-project project-id) ERR_PROJECT_NOT_FOUND))
            (current-block stacks-block-height)
        )
        (asserts! (get is-active project-data) ERR_PROJECT_COMPLETED)
        (asserts! (is-none (get-contributor project-id tx-sender)) ERR_ALREADY_EXISTS)
        (asserts! (< (get total-contributors project-data) (get max-contributors project-data)) ERR_MAX_CONTRIBUTORS)
        
        (map-set contributors
            { project-id: project-id, contributor: tx-sender }
            {
                total-weight: u0,
                contribution-count: u0,
                joined-at: current-block,
                ownership-percentage: u0,
                is-active: true
            }
        )
        
        (map-set projects
            { project-id: project-id }
            (merge project-data {
                total-contributors: (+ (get total-contributors project-data) u1)
            })
        )
        
        (ok true)
    )
)

;; Create a proposal for project governance
(define-public (create-proposal
    (project-id uint)
    (proposal-type uint)
    (description (string-ascii 256))
    (voting-period uint)
    (target-data (string-ascii 256))
)
    (let
        (
            (proposal-id (+ (var-get proposal-counter) u1))
            (project-data (unwrap! (get-project project-id) ERR_PROJECT_NOT_FOUND))
            (contributor-data (unwrap! (get-contributor project-id tx-sender) ERR_NOT_CONTRIBUTOR))
            (current-block stacks-block-height)
        )
        (asserts! (get is-active contributor-data) ERR_NOT_CONTRIBUTOR)
        (asserts! (get is-active project-data) ERR_PROJECT_COMPLETED)
        (asserts! (>= voting-period (var-get minimum-voting-period)) ERR_INVALID_PARAMS)
        (asserts! (<= proposal-type PROPOSAL_REMOVE_CONTRIBUTOR) ERR_INVALID_PARAMS)
        
        (map-set proposals
            { proposal-id: proposal-id }
            {
                project-id: project-id,
                proposer: tx-sender,
                proposal-type: proposal-type,
                description: description,
                created-at: current-block,
                voting-ends: (+ current-block voting-period),
                votes-for: u0,
                votes-against: u0,
                total-votes: u0,
                is-executed: false,
                is-active: true,
                target-data: target-data
            }
        )
        
        (var-set proposal-counter proposal-id)
        (ok proposal-id)
    )
)

;; Vote on a proposal
(define-public (vote-on-proposal
    (proposal-id uint)
    (vote-for bool)
)
    (let
        (
            (proposal-data (unwrap! (get-proposal proposal-id) ERR_PROPOSAL_NOT_FOUND))
            (project-id (get project-id proposal-data))
            (voting-power (unwrap! (get-voting-power project-id tx-sender) ERR_NOT_CONTRIBUTOR))
            (current-block stacks-block-height)
        )
        (asserts! (get is-active proposal-data) ERR_VOTING_CLOSED)
        (asserts! (< current-block (get voting-ends proposal-data)) ERR_VOTING_CLOSED)
        (asserts! (is-none (get-vote proposal-id tx-sender)) ERR_ALREADY_VOTED)
        (asserts! (> voting-power u0) ERR_INSUFFICIENT_STAKE)
        
        (map-set votes
            { proposal-id: proposal-id, voter: tx-sender }
            {
                vote-weight: voting-power,
                vote-for: vote-for,
                timestamp: current-block
            }
        )
        
        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal-data {
                votes-for: (if vote-for 
                    (+ (get votes-for proposal-data) voting-power)
                    (get votes-for proposal-data)
                ),
                votes-against: (if (not vote-for)
                    (+ (get votes-against proposal-data) voting-power)
                    (get votes-against proposal-data)
                ),
                total-votes: (+ (get total-votes proposal-data) voting-power)
            })
        )
        
        (ok true)
    )
)

;; Update project status
(define-public (update-project-status (project-id uint) (new-status uint))
    (let
        (
            (project-data (unwrap! (get-project project-id) ERR_PROJECT_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get creator project-data)) ERR_UNAUTHORIZED)
        (asserts! (<= new-status STATUS_CANCELLED) ERR_INVALID_STATUS)
        (asserts! (>= new-status STATUS_PLANNING) ERR_INVALID_STATUS)
        
        (map-set projects
            { project-id: project-id }
            (merge project-data { status: new-status })
        )
        
        (ok true)
    )
)

;; Update royalty splits for all contributors
(define-private (update-royalty-splits (project-id uint))
    (let
        (
            (project-data (unwrap! (get-project project-id) ERR_PROJECT_NOT_FOUND))
            (total-weight (get total-weight project-data))
            (current-block stacks-block-height)
        )
        (ok true)
    )
)

;; Close a proposal after voting period
(define-public (close-proposal (proposal-id uint))
    (let
        (
            (proposal-data (unwrap! (get-proposal proposal-id) ERR_PROPOSAL_NOT_FOUND))
            (current-block stacks-block-height)
        )
        (asserts! (>= current-block (get voting-ends proposal-data)) ERR_VOTING_CLOSED)
        (asserts! (get is-active proposal-data) ERR_VOTING_CLOSED)
        
        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal-data { is-active: false })
        )
        
        (ok true)
    )
)

;; Set platform fee (owner only)
(define-public (set-platform-fee (new-fee uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= new-fee u100) ERR_INVALID_PARAMS)
        (var-set platform-fee-percentage new-fee)
        (ok true)
    )
)

;; Set minimum voting period (owner only)
(define-public (set-minimum-voting-period (new-period uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> new-period u0) ERR_INVALID_PARAMS)
        (var-set minimum-voting-period new-period)
        (ok true)
    )
)

;; Get platform fee
(define-read-only (get-platform-fee)
    (ok (var-get platform-fee-percentage))
)

;; Get minimum voting period
(define-read-only (get-minimum-voting-period)
    (ok (var-get minimum-voting-period))
)

