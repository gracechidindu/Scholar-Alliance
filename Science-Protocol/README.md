# Academic Research DAO Smart Contract

## Overview

The Academic Research DAO is a decentralized autonomous organization built on the Stacks blockchain that enables researchers to collaborate, publish papers, conduct peer reviews, and collectively govern funding allocation through token-weighted voting mechanisms. Members gain reputation through active participation, which influences their governance power.

## Features

### Core Functionality

- **Membership System**: Stake-based membership with reputation tracking
- **Proposal Governance**: Create and vote on funding proposals
- **Academic Publishing**: Publish research papers with IPFS integration
- **Peer Review**: Collaborative peer review system with quality ratings
- **Project Management**: Start and track collaborative research projects
- **Treasury Management**: Decentralized fund allocation and management

## Contract Constants

### Error Codes

- `ERR-UNAUTHORIZED-ACCESS (u100)`: Caller lacks required permissions
- `ERR-RESOURCE-NOT-FOUND (u101)`: Requested resource does not exist
- `ERR-DUPLICATE-ENTRY (u102)`: Attempting to create duplicate entry
- `ERR-INSUFFICIENT-STAKE-AMOUNT (u103)`: Stake below minimum requirement
- `ERR-VOTING-PERIOD-ENDED (u104)`: Voting period has expired
- `ERR-DUPLICATE-VOTE (u105)`: Member has already voted
- `ERR-MEMBERSHIP-REQUIRED (u106)`: Action requires DAO membership
- `ERR-INVALID-DURATION (u107)`: Invalid voting period duration
- `ERR-PROPOSAL-NOT-ACTIVE (u108)`: Proposal is not in active state
- `ERR-INSUFFICIENT-TREASURY-FUNDS (u109)`: Treasury lacks required funds
- `ERR-MEMBERSHIP-EXISTS (u110)`: Wallet already has membership
- `ERR-INVALID-RATING-VALUE (u111)`: Rating outside valid range
- `ERR-INVALID-INPUT (u112)`: Invalid input parameter
- `ERR-INVALID-MEMBER-LIST (u113)`: Invalid member list provided

### Platform Parameters

- **Minimum Stake**: 1,000,000 microSTX (1 STX)
- **Proposal Fee**: 500,000 microSTX (0.5 STX)
- **Voting Period Range**: 144 to 10,080 blocks (approximately 1 day to 1 week)
- **Maximum Proposal Funding**: 100,000,000,000 microSTX (100,000 STX)
- **Approval Threshold**: 60% of votes cast
- **Initial Reputation**: 100 points for new members

## Public Functions

### Membership Functions

#### join-dao
```clarity
(join-dao (initial-stake uint))
```
Registers a new member with an initial stake. Returns the new member ID.

**Requirements**:
- Stake must be at least 1 STX
- Wallet must not already be a member

**Rewards**: 100 initial reputation points

#### increase-stake
```clarity
(increase-stake (additional-amount uint))
```
Increases a member's staked amount to gain greater voting power.

**Requirements**:
- Caller must be a DAO member

### Governance Functions

#### create-proposal
```clarity
(create-proposal 
    (proposal-title (string-ascii 100))
    (proposal-description (string-ascii 500))
    (requested-amount uint)
    (voting-period-blocks uint)
    (proposal-category (string-ascii 50))
)
```
Creates a new funding proposal for community vote.

**Requirements**:
- Caller must be a DAO member
- Proposal fee of 0.5 STX required
- Voting period must be between 144 and 10,080 blocks
- Requested amount cannot exceed 100,000 STX

**Rewards**: 10 reputation points

#### vote-on-proposal
```clarity
(vote-on-proposal (proposal-id uint) (vote-in-favor bool))
```
Submits a weighted vote on an active proposal.

**Requirements**:
- Caller must be a DAO member
- Proposal must be active
- Voting period must not have ended
- Member cannot vote twice on same proposal

**Vote Weight Calculation**: `(stake / 100,000) + (reputation / 10)`

**Rewards**: 5 reputation points

#### finalize-proposal
```clarity
(finalize-proposal (proposal-id uint))
```
Finalizes a proposal after the voting period and executes if approved.

**Requirements**:
- Voting period must have ended
- Proposal must be in active state
- Treasury must have sufficient funds if proposal passed

**Execution**: Transfers requested funds to proposer if 60% approval threshold met

### Publishing Functions

#### publish-paper
```clarity
(publish-paper
    (paper-title (string-ascii 100))
    (paper-abstract (string-ascii 1000))
    (co-authors (list 10 uint))
    (content-hash (string-ascii 100))
    (field (string-ascii 50))
    (open-access bool)
)
```
Publishes a new research paper with IPFS content reference.

**Requirements**:
- Caller must be a DAO member
- Valid IPFS content hash required
- All co-author IDs must be valid

**Rewards**: 25 reputation points

#### review-paper
```clarity
(review-paper 
    (paper-id uint)
    (quality-rating uint)
    (review-content-hash (string-ascii 100))
)
```
Submits a peer review for a published paper.

**Requirements**:
- Caller must be a DAO member
- Rating must be between 1 and 10
- Reviewer cannot be the lead author
- Valid IPFS hash for review content

**Rewards**: 15 reputation points

### Project Management Functions

#### start-project
```clarity
(start-project
    (project-title (string-ascii 100))
    (project-description (string-ascii 500))
    (team-members (list 20 uint))
)
```
Starts a new collaborative research project.

**Requirements**:
- Caller must be a DAO member
- All team member IDs must be valid

#### finish-project
```clarity
(finish-project (project-id uint))
```
Marks a project as completed.

**Requirements**:
- Caller must be the project lead
- Project must exist

## Read-Only Functions

### get-member
```clarity
(get-member (member-id uint))
```
Retrieves member profile data including stake, reputation, and activity metrics.

### lookup-member-id
```clarity
(lookup-member-id (wallet principal))
```
Looks up member ID from wallet address.

### get-proposal
```clarity
(get-proposal (proposal-id uint))
```
Retrieves proposal information including voting status.

### get-paper
```clarity
(get-paper (paper-id uint))
```
Retrieves published paper information.

### get-review
```clarity
(get-review (paper-id uint) (reviewer-id uint))
```
Retrieves review information for a specific paper and reviewer.

### get-project
```clarity
(get-project (project-id uint))
```
Retrieves project information and status.

### get-treasury
```clarity
(get-treasury)
```
Returns current treasury balance.

### get-member-count
```clarity
(get-member-count)
```
Returns total number of DAO members.

### get-proposal-count
```clarity
(get-proposal-count)
```
Returns total number of proposals created.

### get-paper-count
```clarity
(get-paper-count)
```
Returns total number of papers published.

## Data Structures

### Member Record
- Wallet address
- Staked amount
- Reputation points
- Join block height
- Active status
- Activity metrics (proposals created, votes cast, papers published)

### Proposal Record
- Title and description
- Proposer ID
- Funding amount requested
- Voting deadline
- Vote tallies (for/against)
- Status (active/passed/failed/executed)
- Category

### Paper Record
- Title and abstract
- Author IDs (lead and co-authors)
- IPFS content hash
- Review statistics
- Publication block
- Field of study
- Open access status

### Review Record
- Quality rating (1-10)
- Review content hash (IPFS)
- Submission block

### Project Record
- Title and description
- Team composition
- Timeline (start/completion blocks)
- Status

## Reputation System

Members earn reputation points through active participation:

- Join DAO: 100 points
- Create proposal: 10 points
- Vote on proposal: 5 points
- Publish paper: 25 points
- Review paper: 15 points

Reputation influences voting power and demonstrates contribution to the DAO.

## Voting Mechanics

**Vote Weight Formula**: `(staked_amount / 100,000) + (reputation_points / 10)`

**Approval Threshold**: 60% of total votes cast must be in favor

**Voting Period**: Between 1 day (144 blocks) and 1 week (10,080 blocks)

## Security Considerations

- Only contract deployer has special privileges
- Members cannot review their own papers
- Duplicate votes are prevented
- All stake transfers are validated
- Treasury withdrawals require successful proposal execution

## Integration with IPFS

Papers and reviews reference IPFS content hashes for:
- Full paper content
- Detailed peer review content
- Supporting materials

This ensures censorship-resistant, permanent storage of research outputs.