# Eskrowa Smart Contract

A comprehensive decentralized freelance marketplace and escrow system built on the Stacks blockchain using Clarity smart contract language.

## Overview

Eskrowa is a blockchain-based platform that connects clients with freelancers while providing secure escrow services, quality review mechanisms, and reputation tracking. The smart contract manages the entire lifecycle of freelance gigs from posting to completion and payment.

## Features

### Core Functionality
- **Gig Management**: Post, track, and manage freelance projects
- **Secure Escrow**: Lock funds in smart contract until work is completed
- **Deliverable Tracking**: Submit and approve work deliverables
- **Quality Review System**: Authorized reviewers validate completed work
- **Reputation System**: Track talent profiles with ratings and statistics
- **Multi-Phase Workflow**: Structured gig progression from posted to approved

### Security Features
- Role-based access control (clients, freelancers, reviewers, platform owner)
- Escrow protection for payments
- Platform pause functionality for emergency situations
- Reviewer authorization system

## Contract Architecture

### Gig Phases
```
0 - Posted: Gig is published and accepting applications
1 - Ongoing: Work has started
2 - Delivered: Work submitted for review
3 - Approved: Work approved by authorized reviewer
4 - Cancelled: Gig cancelled
```

### Data Structures

#### Freelance Gigs
Stores complete gig information including client, budget, escrow amount, phase, and reviewer details.

#### Gig Deliverables
Tracks submitted work with quality scores, measurement units, and approval status.

#### Talent Profiles
Maintains user reputation including username, rating, total earnings, and gig statistics.

#### Quality Reviewers
Manages authorized reviewers who can approve deliverables and gigs.

## Usage Guide

### For Clients

#### 1. Register as Talent
```clarity
(contract-call? .talenthub register-talent "YourUsername")
```

#### 2. Post a Gig
```clarity
(contract-call? .talenthub post-gig 
  "Website Development" 
  "Need a responsive e-commerce website" 
  "Web Development" 
  u5000000000) ;; 5000 STX in microSTX
```

#### 3. Start the Gig
```clarity
(contract-call? .talenthub start-gig u1)
```

#### 4. Submit Deliverables
```clarity
(contract-call? .talenthub submit-deliverable 
  u1 
  "Homepage completed" 
  u95 
  "percentage")
```

#### 5. Mark as Delivered
```clarity
(contract-call? .talenthub mark-delivered u1)
```

#### 6. Release Escrow (after approval)
```clarity
(contract-call? .talenthub release-escrow u1 u5000000000)
```

### For Freelancers

#### 1. Register Profile
```clarity
(contract-call? .talenthub register-talent "FreelancerName")
```

#### 2. Accept Work & Escrow Payment
```clarity
(contract-call? .talenthub escrow-payment u1 u5000000000)
```
*Note: This transfers STX from freelancer to contract as escrow*

### For Reviewers

#### 1. Approve Deliverables
```clarity
(contract-call? .talenthub approve-deliverable u1 u1)
```

#### 2. Approve Completed Gig
```clarity
(contract-call? .talenthub approve-gig u1)
```
*Note: Reviewers must pay 1 STX (default) to approve a gig*

### For Platform Owner

#### 1. Authorize Reviewer
```clarity
(contract-call? .talenthub authorize-reviewer 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

#### 2. Set Reviewer Payment
```clarity
(contract-call? .talenthub set-reviewer-payment u2000000) ;; 2 STX
```

#### 3. Pause Platform
```clarity
(contract-call? .talenthub toggle-platform-pause true)
```

## Read-Only Functions

### Query Gig Information
```clarity
(contract-call? .talenthub get-gig u1)
```

### Check Talent Profile
```clarity
(contract-call? .talenthub get-talent-profile 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### Get Platform Statistics
```clarity
(contract-call? .talenthub get-platform-stats)
```

### Check Reviewer Authorization
```clarity
(contract-call? .talenthub is-authorized-reviewer 'SP2J6ZY48GV1EZ5V2V5RB9MP66SW86PYKKNRV9EJ7)
```

### View Platform Treasury
```clarity
(contract-call? .talenthub get-platform-treasury)
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u300 | err-owner-required | Action requires platform owner privileges |
| u301 | err-record-missing | Requested record does not exist |
| u302 | err-access-denied | Insufficient permissions for action |
| u303 | err-invalid-input | Invalid parameter provided |
| u304 | err-already-registered | Talent profile already exists |
| u305 | err-wrong-phase | Gig not in correct phase for this action |
| u306 | err-insufficient-balance | Not enough funds in escrow |
| u307 | Platform Paused | Platform is currently paused |

## Reputation System

### Rating Points
- **Post Gig**: Automatic profile creation/update
- **Escrow Payment**: +1 rating point
- **Mark Delivered**: +5 rating points
- **Gig Approved**: +10 rating points (for client)

### Profile Metrics
- Username
- Total rating points
- Total earnings (in microSTX)
- Gigs posted
- Gigs delivered

## Security Considerations

1. **Escrow Protection**: Funds are locked in contract until authorized release
2. **Role-Based Access**: Functions restricted to appropriate user roles
3. **Reviewer Authorization**: Only authorized reviewers can approve work
4. **Platform Controls**: Owner can pause platform in emergencies
5. **Balance Checks**: Prevents over-withdrawal from escrow

## Development & Deployment

### Prerequisites
- Stacks blockchain node or testnet access
- Clarity CLI tools
- STX tokens for transactions

### Testing
Deploy to Stacks testnet before mainnet:
1. Test all user roles (client, freelancer, reviewer, owner)
2. Verify escrow locking and releasing
3. Test phase transitions
4. Verify error handling

### Deployment Steps
1. Deploy contract to Stacks blockchain
2. Authorize initial reviewers
3. Set reviewer payment amount
4. Announce contract address to users

## Limitations & Future Improvements

### Current Limitations
- Single deliverable approval per gig
- Fixed reviewer payment structure
- No dispute resolution mechanism
- No automatic payment release

### Potential Enhancements
- Multi-milestone support
- Percentage-based platform fees
- Automated dispute arbitration
- Time-locked escrow releases
- Freelancer application system
- Skill verification badges
- Multi-party gigs (teams)