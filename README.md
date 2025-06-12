# 📚 Peer Review Smart Contract

A decentralized academic peer review system that rewards reviewers with tokenized incentives for providing quality feedback on research papers.

## 🌟 Features

- 📝 **Paper Submission**: Authors can submit papers with reward pools
- 🔍 **Peer Review**: Reviewers earn tokens for providing ratings and feedback
- 🏆 **Reputation System**: Track reviewer performance and author statistics
- 💰 **Token Rewards**: Fungible token system for incentivizing quality reviews
- 📊 **Rating System**: 1-5 star rating system with average calculations
- 🔒 **Anti-Gaming**: Prevents self-reviews and duplicate reviews

## 🚀 Getting Started

### Prerequisites

- Clarinet CLI installed
- Stacks wallet for testing

### Installation

```bash
clarinet new peer-review-project
cd peer-review-project
```

Copy the contract code into `contracts/peer-review.clar`

### Testing

```bash
clarinet console
```

## 📖 Usage

### Submit a Paper

```clarity
(contract-call? .peer-review submit-paper "My Research Title" "This is the abstract of my research paper..." u500)
```

### Submit a Review

```clarity
(contract-call? .peer-review submit-review u1 u4 "Great paper with solid methodology. Minor improvements needed in conclusion.")
```

### Check Paper Details

```clarity
(contract-call? .peer-review get-paper u1)
```

### View Reviewer Stats

```clarity
(contract-call? .peer-review get-reviewer-stats 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Transfer Tokens

```clarity
(contract-call? .peer-review transfer-tokens u50 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)
```

## 🎯 Core Functions

### Public Functions

- `submit-paper` - Submit a new paper for review
- `submit-review` - Submit a review for a paper
- `close-paper` - Close paper and reclaim unused rewards
- `set-review-reward` - Admin function to set review rewards
- `transfer-tokens` - Transfer review tokens between users

### Read-Only Functions

- `get-paper` - Get paper details
- `get-review` - Get review details
- `get-reviewer-stats` - Get reviewer statistics
- `get-author-stats` - Get author statistics
- `has-reviewed` - Check if user has reviewed a paper
- `get-token-balance` - Get user's token balance

## 💡 How It Works

1. **Authors** submit papers with a reward pool of tokens
2. **Reviewers** provide ratings (1-5) and written feedback
3. **Smart contract** automatically distributes tokens to reviewers
4. **Reputation scores** are built based on review activity
5. **Papers** can be closed by authors to reclaim unused rewards

## 🔧 Configuration

- Default review reward: 100 tokens
- Rating scale: 1-5 stars
- Maximum title length: 100 characters
- Maximum abstract length: 500 characters
- Maximum feedback length: 1000 characters

## 🛡️ Security Features

- Authors cannot review their own papers
- Users cannot review the same paper twice
- Only paper authors can close their papers
- Only contract owner can modify reward amounts

## 📈 Token Economics

- Authors fund reward pools when submitting papers
- Reviewers earn tokens for each review submitted
- Unused tokens are returned to authors when papers are closed
- Tokens can be transferred between users

## 🤝 Contributing

1. Fork the repository
2. Create a feature branch
3. Add tests for new functionality
4. Submit a pull request

## 📄 License

MIT License - feel free to use this contract as a foundation for your own peer review systems!
```

**Git Commit Message:**
```
feat: implement peer review smart contract with tokenized incentives
```

**GitHub Pull Request Title:**
```
🚀 Add MVP Peer Review Smart Contract with Token Rewards
```

**GitHub Pull Request Description:**
```
## 📚 Peer Review Smart Contract MVP

This PR introduces a complete MVP implementation of a decentralized peer review system for academic papers.

### ✨ What's Added

- **Core Smart Contract** (`peer-review.clar`) - 200+ lines of Clarity code
- **Paper submission system** with reward pools
- **Review submission** with 1-5 star ratings and written feedback
- **Fungible token rewards** for reviewers
- **Reputation tracking** for both authors and reviewers
- **Anti-gaming mechanisms** (no self-reviews, no duplicate reviews)
- **Token transfer functionality**
- **Comprehensive read-only functions** for data access

### 🎯 Key Features

- Authors submit papers with token reward pools
- Reviewers earn tokens for providing quality feedback
- Automatic reward distribution and reputation scoring
- Paper lifecycle management (active/closed states)
- Statistical tracking for all participants

### 🔧 Technical Details

- Uses Clarity fungible tokens for rewards
- Implements proper error handling with descriptive error codes
- Includes data validation and authorization checks
- Maintains comprehensive statistics and mappings
- Ready for Clarinet testing and deployment

### 📖 Documentation

- Complete README with usage examples
- Clear function documentation
- Setup and testing instructions
- Token economics explanation

This MVP provides a solid foundation for a decentralized academic peer review platform with built-in economic incentives.
