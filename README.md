# SkillFi - Skill-Build Token Rewards Platform

## Overview

SkillFi is a decentralized learning incentive platform built on the Stacks blockchain that rewards users with tokens for skill development and knowledge acquisition. The platform creates a gamified learning ecosystem where users earn tokens by completing educational milestones, demonstrating skills, and contributing to the community knowledge base.

## Features

### Core Functionality
- **Skill Registration**: Users can register various skills they want to develop or have mastered
- **Learning Milestones**: Track progress through structured learning paths with token rewards
- **Achievement Verification**: Community-driven verification system for skill demonstrations  
- **Token Rewards**: Earn SkillFi tokens (SKILL) for completing learning objectives
- **Reputation System**: Build credibility through consistent skill development and community validation
- **Mentor Rewards**: Advanced users earn tokens for mentoring others

### Smart Contracts
1. **Skill Registry Contract** (`skill-registry.clar`)
   - Register and manage skill categories and learning paths
   - Track user progress and achievement milestones
   - Handle skill verification and community validation
   - Manage skill difficulty levels and reward multipliers

2. **Token Rewards Contract** (`token-rewards.clar`)  
   - Distribute SKILL tokens based on learning achievements
   - Handle milestone completion rewards
   - Process mentor compensation and bonus distributions
   - Manage staking mechanisms for enhanced rewards

## How It Works

1. **Skill Registration**: Users register skills they want to learn or validate existing expertise
2. **Learning Paths**: Follow structured learning paths with defined milestones and objectives
3. **Progress Tracking**: Complete tasks, submit proof of work, and track advancement
4. **Community Verification**: Peers and mentors verify skill demonstrations and achievements
5. **Token Rewards**: Earn SKILL tokens for completed milestones, verified achievements, and community contributions
6. **Reputation Building**: Accumulate reputation through consistent learning and helping others

## Technical Architecture

- **Blockchain**: Stacks blockchain for secure, decentralized operations
- **Smart Contracts**: Clarity language for robust contract logic  
- **Token System**: Native SKILL token for learning incentives
- **Verification**: Community-driven validation mechanisms
- **Data Storage**: On-chain storage for achievements, off-chain for learning content

## Token Economics

### SKILL Token Distribution
- **Learning Milestones**: 50-200 SKILL per completed milestone (based on difficulty)
- **Skill Verification**: 100-500 SKILL for verified skill demonstrations
- **Mentoring Rewards**: 25-100 SKILL for successful mentoring sessions
- **Community Contributions**: 10-50 SKILL for reviews, feedback, and content creation
- **Staking Bonuses**: Up to 2x multiplier for staked token holders

### Reward Tiers
- **Beginner**: 1x base rewards for foundational skills
- **Intermediate**: 1.5x multiplier for advanced learning paths
- **Expert**: 2x multiplier for specialized or cutting-edge skills
- **Mentor**: 2.5x multiplier for teaching and verification activities

## Getting Started

### Prerequisites
- Clarinet CLI tool
- Node.js and npm
- Stacks wallet for testing

### Installation
1. Clone this repository
2. Install dependencies: `npm install`
3. Check contracts: `clarinet check`
4. Run tests: `npm test`

### Deployment
1. Configure network settings in `settings/` directory
2. Deploy using Clarinet: `clarinet deploy`
3. Test on devnet before mainnet deployment

## Contract Functions

### Skill Registry
- `register-skill`: Add a new skill to the platform
- `create-learning-path`: Define structured learning objectives
- `submit-milestone`: Submit proof of milestone completion  
- `verify-achievement`: Community verification of skill demonstrations
- `get-skill-progress`: Track user advancement through learning paths

### Token Rewards
- `claim-milestone-reward`: Collect tokens for completed milestones
- `distribute-mentor-rewards`: Compensate mentors for guidance
- `stake-for-bonus`: Stake tokens for enhanced reward multipliers
- `get-user-balance`: Check SKILL token balance
- `transfer-tokens`: Send tokens between users

## Learning Categories

### Technology Skills
- Programming languages (JavaScript, Python, Rust, Clarity)
- Web development frameworks and tools
- Blockchain development and smart contracts
- DevOps and cloud infrastructure

### Creative Skills  
- Digital design and user experience
- Content creation and marketing
- Audio/video production and editing
- Creative writing and storytelling

### Business Skills
- Project management and leadership  
- Data analysis and business intelligence
- Marketing and sales strategies
- Entrepreneurship and innovation

### Personal Development
- Communication and presentation skills
- Time management and productivity
- Critical thinking and problem solving
- Emotional intelligence and teamwork

## Community Features

- **Peer Review**: Community members validate skill demonstrations
- **Mentorship Matching**: Connect learners with experienced practitioners  
- **Study Groups**: Collaborative learning environments with shared rewards
- **Skill Challenges**: Time-bound competitions with bonus token prizes
- **Knowledge Sharing**: Reward system for creating and sharing learning resources

## Security Features

- Input validation for all contract functions
- Multi-signature verification for high-value rewards
- Rate limiting to prevent gaming the system
- Community governance for platform upgrades
- Transparent reward distribution mechanisms

## Contributing

We welcome contributions to improve the SkillFi platform. Please follow the contribution guidelines and ensure all tests pass before submitting pull requests.

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For support and questions, please open an issue in this repository or contact the development team.

---

*Empowering lifelong learning through blockchain incentives* 🗂️
