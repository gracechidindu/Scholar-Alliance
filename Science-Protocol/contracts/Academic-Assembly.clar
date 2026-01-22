;; Academic Research DAO Smart Contract
;; A decentralized platform enabling researchers to collaborate, publish papers, conduct peer reviews,
;; and collectively govern funding allocation through token-weighted voting mechanisms.
;; Members gain reputation through active participation, which influences their governance power.

;; Contract deployer address stored at deployment time
(define-constant contract-deployer tx-sender)

;; Access control and validation error responses
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-RESOURCE-NOT-FOUND (err u101))
(define-constant ERR-DUPLICATE-ENTRY (err u102))
(define-constant ERR-INSUFFICIENT-STAKE-AMOUNT (err u103))
(define-constant ERR-VOTING-PERIOD-ENDED (err u104))
(define-constant ERR-DUPLICATE-VOTE (err u105))
(define-constant ERR-MEMBERSHIP-REQUIRED (err u106))
(define-constant ERR-INVALID-DURATION (err u107))
(define-constant ERR-PROPOSAL-NOT-ACTIVE (err u108))
(define-constant ERR-INSUFFICIENT-TREASURY-FUNDS (err u109))
(define-constant ERR-MEMBERSHIP-EXISTS (err u110))
(define-constant ERR-INVALID-RATING-VALUE (err u111))
(define-constant ERR-INVALID-INPUT (err u112))
(define-constant ERR-INVALID-MEMBER-LIST (err u113))

;; Platform operational parameters
(define-constant min-stake-for-membership u1000000)
(define-constant proposal-fee u500000)
(define-constant max-vote-duration-blocks u10080)
(define-constant min-vote-duration-blocks u144)
(define-constant reputation-decay-rate u95)
(define-constant max-proposal-funding u100000000000)
(define-constant max-platform-fee-basis-points u1000)

;; Auto-incrementing identifiers for platform entities
(define-data-var member-id-nonce uint u1)
(define-data-var proposal-id-nonce uint u1)
(define-data-var paper-id-nonce uint u1)
(define-data-var project-id-nonce uint u1)

;; Platform treasury and statistics
(define-data-var treasury-balance uint u0)
(define-data-var total-member-count uint u0)
(define-data-var platform-fee-basis-points uint u50)

;; Member account data with activity metrics
(define-map members 
    { member-id: uint }
    {
        wallet: principal,
        staked-amount: uint,
        reputation-points: uint,
        joined-at-block: uint,
        is-active: bool,
        proposals-created: uint,
        votes-cast: uint,
        papers-published: uint
    }
)

;; Lookup table mapping wallet addresses to member IDs
(define-map wallet-to-member 
    { wallet: principal }
    { member-id: uint }
)

;; Funding proposal records with voting state
(define-map proposals
    { proposal-id: uint }
    {
        title: (string-ascii 100),
        description: (string-ascii 500),
        proposer-id: uint,
        funding-requested: uint,
        vote-ends-at-block: uint,
        votes-for: uint,
        votes-against: uint,
        voter-count: uint,
        status: (string-ascii 20),
        created-at-block: uint,
        category: (string-ascii 50)
    }
)

;; Individual voting records with weighted influence
(define-map votes
    { proposal-id: uint, member-id: uint }
    { supports-proposal: bool, vote-weight: uint }
)

;; Published academic papers with metadata
(define-map papers
    { paper-id: uint }
    {
        title: (string-ascii 100),
        abstract: (string-ascii 1000),
        lead-author-id: uint,
        co-author-ids: (list 10 uint),
        ipfs-content-hash: (string-ascii 100),
        review-count: uint,
        total-rating: uint,
        published-at-block: uint,
        field-of-study: (string-ascii 50),
        is-open-access: bool
    }
)

;; Peer review submissions with ratings
(define-map reviews
    { paper-id: uint, reviewer-id: uint }
    {
        rating: uint,
        review-hash: (string-ascii 100),
        submitted-at-block: uint
    }
)

;; Collaborative research project tracking
(define-map projects
    { project-id: uint }
    {
        title: (string-ascii 100),
        description: (string-ascii 500),
        lead-researcher-id: uint,
        team-member-ids: (list 20 uint),
        started-at-block: uint,
        completed-at-block: (optional uint),
        project-status: (string-ascii 20)
    }
)

;; Validates that a string is not empty
(define-private (valid-string (text (string-ascii 100)))
    (> (len text) u0)
)

;; Validates that a medium-length string is not empty
(define-private (valid-medium-string (text (string-ascii 500)))
    (> (len text) u0)
)

;; Validates that a long string is not empty
(define-private (valid-long-string (text (string-ascii 1000)))
    (> (len text) u0)
)

;; Validates content hash format
(define-private (valid-hash (hash (string-ascii 100)))
    (and (> (len hash) u0) (<= (len hash) u100))
)

;; Validates category string is not empty
(define-private (valid-category (category (string-ascii 50)))
    (> (len category) u0)
)

;; Checks if a proposal exists in storage
(define-private (proposal-exists (proposal-id uint))
    (is-some (map-get? proposals { proposal-id: proposal-id }))
)

;; Checks if a paper exists in storage
(define-private (paper-exists (paper-id uint))
    (is-some (map-get? papers { paper-id: paper-id }))
)

;; Validates a member ID is within valid range
(define-private (valid-member-id (member-id uint))
    (or (is-eq member-id u0) (< member-id (var-get member-id-nonce)))
)

;; Validates a list of up to 10 member IDs
(define-private (validate-member-list-small (member-list (list 10 uint)))
    (fold check-member-validity-small member-list true)
)

;; Helper for validating individual member IDs in small lists
(define-private (check-member-validity-small (member-id uint) (is-valid bool))
    (and is-valid (valid-member-id member-id))
)

;; Validates a list of up to 20 member IDs
(define-private (validate-member-list-large (member-list (list 20 uint)))
    (fold check-member-validity-large member-list true)
)

;; Helper for validating individual member IDs in large lists
(define-private (check-member-validity-large (member-id uint) (is-valid bool))
    (and is-valid (valid-member-id member-id))
)

;; Retrieves member record by wallet address
(define-private (get-member-by-wallet (wallet principal))
    (map-get? wallet-to-member { wallet: wallet })
)

;; Calculates voting power based on stake and reputation
(define-private (calculate-vote-weight (stake uint) (reputation uint))
    (let ((stake-weight (/ stake u100000)))
        (+ stake-weight (/ reputation u10))
    )
)

;; Registers a new member with initial stake
(define-public (join-dao (initial-stake uint))
    (let 
        (
            (caller-wallet tx-sender)
            (new-member-id (var-get member-id-nonce))
        )
        (asserts! (>= initial-stake min-stake-for-membership) ERR-INSUFFICIENT-STAKE-AMOUNT)
        (asserts! (is-none (map-get? wallet-to-member { wallet: caller-wallet })) ERR-MEMBERSHIP-EXISTS)
        
        (try! (stx-transfer? initial-stake caller-wallet (as-contract tx-sender)))
        
        (map-set members
            { member-id: new-member-id }
            {
                wallet: caller-wallet,
                staked-amount: initial-stake,
                reputation-points: u100,
                joined-at-block: block-height,
                is-active: true,
                proposals-created: u0,
                votes-cast: u0,
                papers-published: u0
            }
        )
        
        (map-set wallet-to-member
            { wallet: caller-wallet }
            { member-id: new-member-id }
        )
        
        (var-set member-id-nonce (+ new-member-id u1))
        (var-set total-member-count (+ (var-get total-member-count) u1))
        
        (ok new-member-id)
    )
)

;; Increases member's staked amount for greater voting power
(define-public (increase-stake (additional-amount uint))
    (let 
        (
            (member-lookup (unwrap! (get-member-by-wallet tx-sender) ERR-MEMBERSHIP-REQUIRED))
            (member-id (get member-id member-lookup))
            (member-data (unwrap! (map-get? members { member-id: member-id }) ERR-RESOURCE-NOT-FOUND))
        )
        (try! (stx-transfer? additional-amount tx-sender (as-contract tx-sender)))
        
        (map-set members
            { member-id: member-id }
            (merge member-data { staked-amount: (+ (get staked-amount member-data) additional-amount) })
        )
        
        (ok (+ (get staked-amount member-data) additional-amount))
    )
)

;; Creates a new funding proposal for community vote
(define-public (create-proposal 
    (proposal-title (string-ascii 100))
    (proposal-description (string-ascii 500))
    (requested-amount uint)
    (voting-period-blocks uint)
    (proposal-category (string-ascii 50))
)
    (let 
        (
            (member-lookup (unwrap! (get-member-by-wallet tx-sender) ERR-MEMBERSHIP-REQUIRED))
            (proposer-member-id (get member-id member-lookup))
            (new-proposal-id (var-get proposal-id-nonce))
            (voting-deadline (+ block-height voting-period-blocks))
        )
        (asserts! (valid-string proposal-title) ERR-INVALID-INPUT)
        (asserts! (valid-medium-string proposal-description) ERR-INVALID-INPUT)
        (asserts! (<= requested-amount max-proposal-funding) ERR-INVALID-INPUT)
        (asserts! (valid-category proposal-category) ERR-INVALID-INPUT)
        (asserts! (and (>= voting-period-blocks min-vote-duration-blocks) (<= voting-period-blocks max-vote-duration-blocks)) ERR-INVALID-DURATION)
        
        (try! (stx-transfer? proposal-fee tx-sender (as-contract tx-sender)))
        
        (map-set proposals
            { proposal-id: new-proposal-id }
            {
                title: proposal-title,
                description: proposal-description,
                proposer-id: proposer-member-id,
                funding-requested: requested-amount,
                vote-ends-at-block: voting-deadline,
                votes-for: u0,
                votes-against: u0,
                voter-count: u0,
                status: "active",
                created-at-block: block-height,
                category: proposal-category
            }
        )
        
        (let ((proposer-data (unwrap! (map-get? members { member-id: proposer-member-id }) ERR-RESOURCE-NOT-FOUND)))
            (map-set members
                { member-id: proposer-member-id }
                (merge proposer-data 
                    { 
                        proposals-created: (+ (get proposals-created proposer-data) u1),
                        reputation-points: (+ (get reputation-points proposer-data) u10)
                    }
                )
            )
        )
        
        (var-set treasury-balance (+ (var-get treasury-balance) proposal-fee))
        (var-set proposal-id-nonce (+ new-proposal-id u1))
        
        (ok new-proposal-id)
    )
)

;; Submits a weighted vote on an active proposal
(define-public (vote-on-proposal (proposal-id uint) (vote-in-favor bool))
    (let 
        (
            (member-lookup (unwrap! (get-member-by-wallet tx-sender) ERR-MEMBERSHIP-REQUIRED))
            (voter-member-id (get member-id member-lookup))
            (voter-data (unwrap! (map-get? members { member-id: voter-member-id }) ERR-RESOURCE-NOT-FOUND))
        )
        (asserts! (proposal-exists proposal-id) ERR-RESOURCE-NOT-FOUND)
        
        (let 
            (
                (proposal-data (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-RESOURCE-NOT-FOUND))
                (voting-power (calculate-vote-weight (get staked-amount voter-data) (get reputation-points voter-data)))
            )
            (asserts! (<= block-height (get vote-ends-at-block proposal-data)) ERR-VOTING-PERIOD-ENDED)
            (asserts! (is-eq (get status proposal-data) "active") ERR-PROPOSAL-NOT-ACTIVE)
            (asserts! (is-none (map-get? votes { proposal-id: proposal-id, member-id: voter-member-id })) ERR-DUPLICATE-VOTE)
            
            (map-set votes
                { proposal-id: proposal-id, member-id: voter-member-id }
                { supports-proposal: vote-in-favor, vote-weight: voting-power }
            )
            
            (let 
                (
                    (new-votes-for (if vote-in-favor (+ (get votes-for proposal-data) voting-power) (get votes-for proposal-data)))
                    (new-votes-against (if (not vote-in-favor) (+ (get votes-against proposal-data) voting-power) (get votes-against proposal-data)))
                )
                (map-set proposals
                    { proposal-id: proposal-id }
                    (merge proposal-data 
                        {
                            votes-for: new-votes-for,
                            votes-against: new-votes-against,
                            voter-count: (+ (get voter-count proposal-data) u1)
                        }
                    )
                )
            )
            
            (map-set members
                { member-id: voter-member-id }
                (merge voter-data 
                    {
                        votes-cast: (+ (get votes-cast voter-data) u1),
                        reputation-points: (+ (get reputation-points voter-data) u5)
                    }
                )
            )
            
            (ok true)
        )
    )
)

;; Finalizes proposal after voting period and executes if approved
(define-public (finalize-proposal (proposal-id uint))
    (let ()
        (asserts! (proposal-exists proposal-id) ERR-RESOURCE-NOT-FOUND)
        
        (let 
            (
                (proposal-data (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR-RESOURCE-NOT-FOUND))
            )
            (asserts! (> block-height (get vote-ends-at-block proposal-data)) ERR-VOTING-PERIOD-ENDED)
            (asserts! (is-eq (get status proposal-data) "active") ERR-PROPOSAL-NOT-ACTIVE)
            
            (let 
                (
                    (total-votes (+ (get votes-for proposal-data) (get votes-against proposal-data)))
                    (approval-threshold (/ (* total-votes u60) u100))
                    (outcome (if (>= (get votes-for proposal-data) approval-threshold) "passed" "failed"))
                )
                (map-set proposals
                    { proposal-id: proposal-id }
                    (merge proposal-data { status: outcome })
                )
                
                (if (and (is-eq outcome "passed") (> (get funding-requested proposal-data) u0))
                    (begin
                        (asserts! (>= (var-get treasury-balance) (get funding-requested proposal-data)) ERR-INSUFFICIENT-TREASURY-FUNDS)
                        (let ((proposer-wallet (get wallet (unwrap! (map-get? members { member-id: (get proposer-id proposal-data) }) ERR-RESOURCE-NOT-FOUND))))
                            (try! (as-contract (stx-transfer? (get funding-requested proposal-data) tx-sender proposer-wallet)))
                            (var-set treasury-balance (- (var-get treasury-balance) (get funding-requested proposal-data)))
                            (map-set proposals { proposal-id: proposal-id } (merge proposal-data { status: "executed" }))
                            (ok true)
                        )
                    )
                    (ok true)
                )
            )
        )
    )
)

;; Publishes a new research paper with IPFS reference
(define-public (publish-paper
    (paper-title (string-ascii 100))
    (paper-abstract (string-ascii 1000))
    (co-authors (list 10 uint))
    (content-hash (string-ascii 100))
    (field (string-ascii 50))
    (open-access bool)
)
    (let 
        (
            (member-lookup (unwrap! (get-member-by-wallet tx-sender) ERR-MEMBERSHIP-REQUIRED))
            (author-member-id (get member-id member-lookup))
            (new-paper-id (var-get paper-id-nonce))
        )
        (asserts! (valid-string paper-title) ERR-INVALID-INPUT)
        (asserts! (valid-long-string paper-abstract) ERR-INVALID-INPUT)
        (asserts! (valid-hash content-hash) ERR-INVALID-INPUT)
        (asserts! (valid-category field) ERR-INVALID-INPUT)
        (asserts! (validate-member-list-small co-authors) ERR-INVALID-MEMBER-LIST)
        
        (map-set papers
            { paper-id: new-paper-id }
            {
                title: paper-title,
                abstract: paper-abstract,
                lead-author-id: author-member-id,
                co-author-ids: co-authors,
                ipfs-content-hash: content-hash,
                review-count: u0,
                total-rating: u0,
                published-at-block: block-height,
                field-of-study: field,
                is-open-access: open-access
            }
        )
        
        (let ((author-data (unwrap! (map-get? members { member-id: author-member-id }) ERR-RESOURCE-NOT-FOUND)))
            (map-set members
                { member-id: author-member-id }
                (merge author-data 
                    {
                        papers-published: (+ (get papers-published author-data) u1),
                        reputation-points: (+ (get reputation-points author-data) u25)
                    }
                )
            )
        )
        
        (var-set paper-id-nonce (+ new-paper-id u1))
        
        (ok new-paper-id)
    )
)

;; Submits a peer review for a published paper
(define-public (review-paper 
    (paper-id uint)
    (quality-rating uint)
    (review-content-hash (string-ascii 100))
)
    (let 
        (
            (member-lookup (unwrap! (get-member-by-wallet tx-sender) ERR-MEMBERSHIP-REQUIRED))
            (reviewer-member-id (get member-id member-lookup))
        )
        (asserts! (and (>= quality-rating u1) (<= quality-rating u10)) ERR-INVALID-RATING-VALUE)
        (asserts! (paper-exists paper-id) ERR-RESOURCE-NOT-FOUND)
        (asserts! (valid-hash review-content-hash) ERR-INVALID-INPUT)
        
        (let 
            (
                (paper-data (unwrap! (map-get? papers { paper-id: paper-id }) ERR-RESOURCE-NOT-FOUND))
            )
            (asserts! (not (is-eq reviewer-member-id (get lead-author-id paper-data))) ERR-UNAUTHORIZED-ACCESS)
            
            (map-set reviews
                { paper-id: paper-id, reviewer-id: reviewer-member-id }
                {
                    rating: quality-rating,
                    review-hash: review-content-hash,
                    submitted-at-block: block-height
                }
            )
            
            (let ((updated-reviews (+ (get review-count paper-data) u1))
                  (updated-ratings (+ (get total-rating paper-data) quality-rating)))
                
                (map-set papers
                    { paper-id: paper-id }
                    (merge paper-data 
                        {
                            review-count: updated-reviews,
                            total-rating: updated-ratings
                        }
                    )
                )
            )
            
            (let ((reviewer-data (unwrap! (map-get? members { member-id: reviewer-member-id }) ERR-RESOURCE-NOT-FOUND)))
                (map-set members
                    { member-id: reviewer-member-id }
                    (merge reviewer-data 
                        { reputation-points: (+ (get reputation-points reviewer-data) u15) }
                    )
                )
            )
            
            (ok true)
        )
    )
)

;; Starts a new collaborative research project
(define-public (start-project
    (project-title (string-ascii 100))
    (project-description (string-ascii 500))
    (team-members (list 20 uint))
)
    (let 
        (
            (member-lookup (unwrap! (get-member-by-wallet tx-sender) ERR-MEMBERSHIP-REQUIRED))
            (lead-member-id (get member-id member-lookup))
            (new-project-id (var-get project-id-nonce))
        )
        (asserts! (valid-string project-title) ERR-INVALID-INPUT)
        (asserts! (valid-medium-string project-description) ERR-INVALID-INPUT)
        (asserts! (validate-member-list-large team-members) ERR-INVALID-MEMBER-LIST)
        
        (map-set projects
            { project-id: new-project-id }
            {
                title: project-title,
                description: project-description,
                lead-researcher-id: lead-member-id,
                team-member-ids: team-members,
                started-at-block: block-height,
                completed-at-block: none,
                project-status: "active"
            }
        )
        
        (var-set project-id-nonce (+ new-project-id u1))
        
        (ok new-project-id)
    )
)

;; Checks if a project exists in storage
(define-private (project-exists (project-id uint))
    (is-some (map-get? projects { project-id: project-id }))
)

;; Marks a project as completed
(define-public (finish-project (project-id uint))
    (let ()
        (asserts! (project-exists project-id) ERR-RESOURCE-NOT-FOUND)
        
        (let 
            (
                (project-data (unwrap! (map-get? projects { project-id: project-id }) ERR-RESOURCE-NOT-FOUND))
            )
            (asserts! (is-eq tx-sender (get wallet (unwrap! (map-get? members { member-id: (get lead-researcher-id project-data) }) ERR-RESOURCE-NOT-FOUND))) ERR-UNAUTHORIZED-ACCESS)
            
            (map-set projects
                { project-id: project-id }
                (merge project-data 
                    {
                        completed-at-block: (some block-height),
                        project-status: "completed"
                    }
                )
            )
            
            (ok true)
        )
    )
)

;; Retrieves member profile data
(define-read-only (get-member (member-id uint))
    (map-get? members { member-id: member-id })
)

;; Looks up member ID from wallet address
(define-read-only (lookup-member-id (wallet principal))
    (map-get? wallet-to-member { wallet: wallet })
)

;; Retrieves proposal information
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals { proposal-id: proposal-id })
)

;; Retrieves paper information
(define-read-only (get-paper (paper-id uint))
    (map-get? papers { paper-id: paper-id })
)

;; Retrieves review information
(define-read-only (get-review (paper-id uint) (reviewer-id uint))
    (map-get? reviews { paper-id: paper-id, reviewer-id: reviewer-id })
)

;; Retrieves project information
(define-read-only (get-project (project-id uint))
    (map-get? projects { project-id: project-id })
)

;; Returns current treasury balance
(define-read-only (get-treasury)
    (ok (var-get treasury-balance))
)

;; Returns total member count
(define-read-only (get-member-count)
    (ok (var-get total-member-count))
)

;; Returns next proposal ID
(define-read-only (get-proposal-count)
    (ok (var-get proposal-id-nonce))
)

;; Returns next paper ID
(define-read-only (get-paper-count)
    (ok (var-get paper-id-nonce))
)