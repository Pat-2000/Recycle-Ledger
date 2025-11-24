#  **RecycLedger DAO – Smart Waste Recycling & Project Funding Protocol**

*RecycLedger.clar · Version 1.1*

RecycLedger is an on-chain DAO built on **Clarity** for incentivizing recycling activities, tracking submissions, issuing token rewards, and funding environmental projects through decentralized proposal voting.

This contract implements a fully transparent and trust-minimized system where users can:

*  Submit recycling reports
*  Receive token rewards after admin verification
*  Stake tokens for voting power
* Vote on project proposals
*  Execute approved proposals based on quorum
*  Manage DAO treasury using an internal token ledger

---

##  **Features**

###  Recycling Rewards

* Users submit recycling reports with a weight score.
* Admin verifies reports.
* Verified reports grant token rewards:

  ```
  reward = weight × REWARD_MULTIPLIER
  ```

###  DAO Treasury

* Internal ledger holds DAO funds under a special principal.
* Users can mint internal tokens and donate them to the treasury.

## Staking & Voting

* Users stake tokens to gain voting power.
* Staked tokens represent governance influence.
* Unstaking returns tokens back to the user.

### Proposal Governance

* Any user can create a proposal with a title, description hash (IPFS), and requested funding amount.
* Voters use staking power to vote once per proposal.
* Proposals require quorum (`VOTES_REQUIRED`) before execution.
* Upon success, DAO funds are transferred to the proposal creator.

 Admin Controls

* Only the admin can verify submissions.
* Admin can be updated via `change-admin`.

---

 **Contract Structure**

```
RecycLedger.clar
├── Error Codes
├── Admin Management
├── Token Balances (internal)
├── Staking Ledger
├── Recycling Submissions
├── Proposals & Voting
├── Treasury Logic
├── Execution & Quorum Checks
└── Read-Only Getters
```

---

 **Key Constants**

| Constant            | Purpose                                                   |
| ------------------- | --------------------------------------------------------- |
| `REWARD-MULTIPLIER` | Reward factor for verified submissions                    |
| `VOTES_REQUIRED`    | Minimum stake-based votes required for proposal execution |
| `DAO-PRINCIPAL`     | Special internal key representing DAO treasury            |

---

## **Core Public Functions**

###  Mint Tokens

```
(mint-tokens amount)
```

### Donate to Treasury

```
(donate-to-treasury amount)
```

###  Submit Recycling Report

```
(submit-recycling weight)
```

###  Verify Submission (Admin Only)

```
(verify-submission id)
```

 Stake / Unstake Tokens

```
(stake-tokens amount)
(unstake-tokens amount)
```

 Governance

```
(create-proposal title description-hash amount)
(vote-on-proposal proposal-id)
(execute-proposal proposal-id)
```

 Utility Getters

```
(get-balance user)
(get-stake user)
(get-submission id)
(get-proposal id)
(get-next-submission-id)
(get-next-proposal-id)
(get-admin)
```

---

 **Testing (Clarinet)**

This contract is fully **Clarinet-friendly**.

Recommended workflow:

```
clarinet test
clarinet console
clarinet check
```

---

## 📜 **Events Emitted**

All events follow a consistent pattern using `print`:

| Event Name             | Trigger                             |
| ---------------------- | ----------------------------------- |
| `donation`             | Tokens minted                       |
| `submission-submitted` | New recycling entry created         |
| `submission-verified`  | Admin verifies entry & rewards user |
| `stake`                | User stakes tokens                  |
| `unstake`              | User unstakes tokens                |
| `proposal-created`     | New governance proposal             |
| `vote-cast`            | Vote submitted                      |
| `proposal-executed`    | Proposal funded                     |
| `admin-changed`        | Admin updated                       |

---

 **Security Considerations**

* Internal balance checks prevent overspending.
* Anti-double-voting implemented via `votes` map.
* Proposal execution blocked if quorum is not met.
* Admin privileges tightly controlled.
* No external token dependencies (fully internal ledger).

---

 **License**

This project is open for use, modification, and learning. Add your license information here (MIT recommended):

```
MIT License

 **Contributing**

Pull requests, optimizations, and audits are welcome.
Please follow commit message conventions and include tests when possible.


