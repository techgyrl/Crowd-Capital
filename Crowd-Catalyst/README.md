# Crowdfunding Smart Contract

A comprehensive crowdfunding platform built on the Stacks blockchain using Clarity smart contract language.

## Overview

This smart contract enables users to create crowdfunding campaigns, contribute to existing campaigns, and manage funds based on campaign success or failure. The platform includes built-in fee mechanisms and comprehensive tracking of contributions and contributors.

## Features

- **Campaign Creation**: Users can create campaigns with custom titles, descriptions, funding goals, and deadlines
- **Contribution System**: Users can contribute STX tokens to active campaigns
- **Automatic Fund Management**: Successful campaigns allow creators to withdraw funds, while failed campaigns enable contributor refunds
- **Platform Fees**: Configurable platform fee system (default 2.5%)
- **Campaign Tracking**: Complete tracking of contributors, contributions, and campaign status
- **Admin Controls**: Owner-only functions for platform management and emergency controls

## Constants

### Error Codes
- `ERR-OWNER-ONLY (u100)`: Operation restricted to contract owner
- `ERR-NOT-FOUND (u101)`: Requested resource not found
- `ERR-UNAUTHORIZED (u102)`: User not authorized for operation
- `ERR-ALREADY-EXISTS (u103)`: Resource already exists
- `ERR-INVALID-AMOUNT (u104)`: Invalid amount provided
- `ERR-CAMPAIGN-ENDED (u105)`: Campaign has ended
- `ERR-CAMPAIGN-NOT-ENDED (u106)`: Campaign has not ended yet
- `ERR-GOAL-NOT-MET (u107)`: Campaign goal not met
- `ERR-GOAL-ALREADY-MET (u108)`: Campaign goal already met
- `ERR-ALREADY-WITHDRAWN (u109)`: Funds already withdrawn
- `ERR-NO-CONTRIBUTIONS (u110)`: No contributions found
- `ERR-REFUND-NOT-AVAILABLE (u111)`: Refund not available
- `ERR-INVALID-DEADLINE (u112)`: Invalid deadline specified
- `ERR-CAMPAIGN-ACTIVE (u113)`: Campaign is still active
- `ERR-TRANSFER-FAILED (u114)`: STX transfer failed

### Platform Settings
- **Platform Fee Rate**: 2.5% (250/10000)
- **Minimum Campaign Duration**: 144 blocks (~1 day)
- **Maximum Campaign Duration**: 52,560 blocks (~1 year)

## Data Structures

### Campaign Structure
```clarity
{
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    goal: uint,
    deadline: uint,
    total-raised: uint,
    withdrawn: bool,
    active: bool,
    created-at: uint
}
```

### Data Maps
- `campaigns`: Maps campaign ID to campaign details
- `contributions`: Maps {campaign-id, contributor} to contribution amount
- `contributor-campaigns`: Maps user to list of campaigns they've contributed to
- `campaign-contributors`: Maps campaign ID to list of contributors
- `user-total-contributions`: Maps user to total contribution amount across all campaigns

## Public Functions

### Campaign Management

#### `create-campaign`
Creates a new crowdfunding campaign.

**Parameters:**
- `title` (string-ascii 100): Campaign title
- `description` (string-ascii 500): Campaign description
- `goal` (uint): Funding goal in microSTX
- `duration` (uint): Campaign duration in blocks

**Returns:** Campaign ID on success

**Validation:**
- Goal must be greater than 0
- Duration must be between min and max allowed duration
- Title and description must not be empty

#### `contribute`
Contribute STX tokens to an active campaign.

**Parameters:**
- `campaign-id` (uint): ID of the campaign to contribute to
- `amount` (uint): Amount to contribute in microSTX

**Returns:** New total contribution amount for the user

**Validation:**
- Amount must be greater than 0
- Campaign must be active
- Campaign deadline must not have passed

#### `withdraw-funds`
Withdraw funds from a successful campaign (creator only).

**Parameters:**
- `campaign-id` (uint): ID of the campaign

**Returns:** Amount withdrawn (after platform fees)

**Requirements:**
- Must be called by campaign creator
- Campaign must have ended
- Campaign goal must be met
- Funds must not have been withdrawn already

#### `request-refund`
Request refund from a failed campaign.

**Parameters:**
- `campaign-id` (uint): ID of the campaign

**Returns:** Refund amount

**Requirements:**
- User must have contributed to the campaign
- Campaign must have ended
- Campaign goal must not be met

#### `cancel-campaign`
Cancel a campaign (creator only, before any contributions).

**Parameters:**
- `campaign-id` (uint): ID of the campaign

**Requirements:**
- Must be called by campaign creator
- Campaign must have no contributions
- Campaign must be active

### Read-Only Functions

#### `get-campaign`
Retrieve campaign details by ID.

#### `get-contribution`
Get contribution amount for a specific user and campaign.

#### `get-user-total-contributions`
Get total contributions made by a user across all campaigns.

#### `get-user-campaigns`
Get list of campaigns a user has contributed to.

#### `get-campaign-contributors`
Get list of contributors for a campaign.

#### `is-goal-met`
Check if campaign has reached its funding goal.

#### `has-campaign-ended`
Check if campaign deadline has passed.

#### `are-refunds-available`
Check if refunds are available for a campaign.

#### `get-campaign-status`
Get comprehensive status information for a campaign.

## Admin Functions

### `set-platform-fee-rate`
Update the platform fee rate (owner only).

**Parameters:**
- `new-rate` (uint): New fee rate (basis points, max 1000 = 10%)

### `set-min-campaign-duration`
Update minimum campaign duration (owner only).

### `set-max-campaign-duration`
Update maximum campaign duration (owner only).

### `emergency-pause-campaign`
Emergency pause for any campaign (owner only).