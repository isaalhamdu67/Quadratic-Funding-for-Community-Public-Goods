# 🌟 Quadratic Funding for Community Public Goods

A Clarity smart contract implementing quadratic funding mechanics for fair community resource allocation on the Stacks blockchain.

## 🎯 Overview

This contract enables communities to fund public goods projects using quadratic funding, where matching funds are distributed based on the number of contributors rather than just the amount contributed. This creates a more democratic and participation-focused funding model.

## ✨ Key Features

- 🏆 **Project Registration**: Community members can propose public goods projects
- 💰 **Direct Contributions**: Users contribute STX directly to projects they support
- 📊 **Quadratic Matching**: Matching funds distributed based on sqrt of contributor count
- ⏰ **Funding Rounds**: Time-bounded funding cycles with clear start/end periods
- 🔒 **Secure Withdrawals**: Project creators can withdraw funds after round completion

## 🚀 Quick Start

### For Round Administrators

1. **Start a Funding Round**
```clarity
(contract-call? .quadratic-funding start-round u144 u1000000)
;; Start round for 144 blocks (~24 hours) with 1 STX matching pool
```

2. **Finalize Round**
```clarity
(contract-call? .quadratic-funding finalize-round)
;; Call after round end-height to distribute matching funds
```

### For Project Creators

1. **Create a Project**
```clarity
(contract-call? .quadratic-funding create-project 
  "Community Garden" 
  "Building a shared garden space for local food production")
```

2. **Withdraw Funds**
```clarity
(contract-call? .quadratic-funding withdraw-funds u1)
;; Withdraw after round finalization
```

### For Contributors

**Support a Project**
```clarity
(contract-call? .quadratic-funding contribute u1 u100000)
;; Contribute 0.1 STX to project #1
```

## 📖 Contract Functions

### Public Functions

| Function | Description | Parameters |
|----------|-------------|------------|
| `start-round` | 🏁 Initialize new funding round | `duration`, `matching-pool` |
| `create-project` | 📝 Register new project | `title`, `description` |
| `contribute` | 💝 Support a project | `project-id`, `amount` |
| `finalize-round` | 🏆 End round & distribute matching | - |
| `withdraw-funds` | 💸 Creator withdraws project funds | `project-id` |

### Read-Only Functions

| Function | Description | Returns |
|----------|-------------|---------|
| `get-project` | 📋 Project details | Project info |
| `get-contribution` | 💰 User contribution amount | Contribution data |
| `get-round-info` | ⏱️ Current round status | Round details |
| `get-project-contributors` | 👥 Project supporter list | Contributors |
| `calculate-project-matching` | 🧮 Estimated matching funds | Matching amount |

## 🔧 Usage Examples

### Complete Funding Cycle

1. **Admin starts round**
2. **Projects get created**
3. **Community contributes**
4. **Round ends, admin finalizes**
5. **Creators withdraw combined funds**

### Quadratic Matching Formula

```
matching = sqrt(contributor_count) * total_raised / 1000000
```

This formula ensures projects with broader community support receive proportionally more matching funds.

## 🛡️ Security Features

- ✅ Owner-only administrative functions
- ✅ Round timing validation
- ✅ Contribution amount validation
- ✅ Secure fund transfers
- ✅ Project creator authorization

## 📊 Data Structures

- **Projects**: Store project metadata, funding totals, and creator info
- **Contributions**: Track individual user contributions per project
- **Round Stats**: Historical data for each funding round

## 🌐 Network Compatibility

Built for Stacks blockchain using:
- Clarity smart contract language
- STX token for contributions
- Block height for timing

## 🤝 Contributing

Contributions welcome! This contract prioritizes simplicity and security for community funding use cases.

## 📄 License

Open source - built for community benefit.
