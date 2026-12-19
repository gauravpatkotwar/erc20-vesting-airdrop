# MyToken — ERC20 with Vesting & Merkle Airdrop

[![CI](https://github.com/gauravpatkotwar/erc20-vesting-airdrop/actions/workflows/ci.yml/badge.svg)](https://github.com/gauravpatkotwar/erc20-vesting-airdrop/actions/workflows/ci.yml)
[![Solidity](https://img.shields.io/badge/Solidity-0.8.24-%23363636.svg)](https://soliditylang.org/)
[![Foundry](https://img.shields.io/badge/Foundry-v1.11.0-%23F7931A.svg)](https://getfoundry.sh/)

Production-ready ERC20 token with **team vesting (linear, cliff)** and **Merkle airdrop** claims. Built with Foundry, OpenZeppelin, and comprehensive tests including fuzzing.

## Features

- ✅ **ERC20 + Burnable** (OpenZeppelin)
- ✅ **Vesting schedules** — linear unlock after optional cliff, revocable by owner
- ✅ **Merkle airdrop** — one-time claims via Merkle proofs, gas-efficient
- ✅ **Owner controls** — create/revoke vesting, update Merkle root, recover stuck tokens
- ✅ **Fuzz tested** — Foundry property-based testing
- ✅ **Gas snapshots** — CI tracks gas regressions
- ✅ **Slither static analysis** — automated security scanning

## Quick Start

### Prerequisites

- [Foundry](https://getfoundry.sh/) (`curl -L https://foundry.paradigm.xyz | bash && foundryup`)
- Node.js (for Merkle tree generation scripts)

### Install

```bash
git clone https://github.com/gauravpatkotwar/erc20-vesting-airdrop.git
cd erc20-vesting-airdrop
forge install
```

### Test

```bash
# Run all tests with verbosity
forge test -vvv

# Run fuzz tests with more runs
forge test --fuzz-runs 10000

# Gas snapshot
forge snapshot
```

### Generate Merkle Tree (for airdrop)

```bash
# Create a simple Node script to generate root + proofs
cat > generate-merkle.js << 'SCRIPTEOF'
const { MerkleTree } = require('merkletreejs');
const keccak256 = require('keccak256');

const recipients = [
  { address: '0x1111...', amount: '1000000000000000000000' }, // 1000 tokens
  { address: '0x2222...', amount: '1000000000000000000000' },
  { address: '0x3333...', amount: '1000000000000000000000' },
];

const leaves = recipients.map(r => keccak256(Buffer.from(r.address.slice(2) + r.amount.slice(2), 'hex')));
const tree = new MerkleTree(leaves, keccak256, { sortPairs: true });
const root = tree.getHexRoot();

console.log('Merkle Root:', root);
recipients.forEach((r, i) => {
  const proof = tree.getHexProof(leaves[i]);
  console.log(`${r.address}: proof =`, proof);
});
SCRIPTEOF

npm init -y && npm install merkletreejs keccak256
node generate-merkle.js
```

### Deploy to Sepolia

```bash
# Set env vars
export SEPOLIA_RPC_URL=https://eth-sepolia.g.alchemy.com/v2/YOUR_KEY
export PRIVATE_KEY=your_private_key
export ETHERSCAN_API_KEY=your_etherscan_key

# Deploy
forge script script/Deploy.s.sol --rpc-url $SEPOLIA_RPC_URL --private-key $PRIVATE_KEY --broadcast --verify --etherscan-api-key $ETHERSCAN_API_KEY
```

## Contract API

### Vesting

| Function | Description |
|----------|-------------|
| `createVestingSchedule(beneficiary, amount, start, cliff, duration)` | Owner only. Creates linear vesting with optional cliff. |
| `claimVesting()` | Beneficiary claims unlocked tokens. |
| `claimableVesting(account)` | View: claimable amount for account. |
| `revokeVesting(beneficiary)` | Owner revokes unclaimed vesting. |

### Airdrop

| Function | Description |
|----------|-------------|
| `claimAirdrop(proof, amount)` | Claim via Merkle proof. One-time per leaf. |
| `updateMerkleRoot(newRoot)` | Owner updates root (e.g., new airdrop round). |

### Events

- `VestingCreated`, `VestingClaimed`, `VestingRevoked`
- `AirdropClaimed`, `MerkleRootUpdated`

## Project Structure

```
├── src/
│   └── MyToken.sol          # Main contract
├── script/
│   ├── Deploy.s.sol         # Deployment script
│   └── MerkleAirdrop.s.sol  # Merkle root generation
├── test/
│   └── MyToken.t.sol        # Unit + fuzz + invariant tests
├── lib/
│   └── openzeppelin-contracts/
├── .github/workflows/ci.yml # CI: test, fmt, slither, gas
├── foundry.toml             # Foundry config
└── README.md
```

## Gas Estimates (Sepolia)

| Operation | Gas |
|-----------|-----|
| Deploy | ~2.1M |
| Create vesting | ~85k |
| Claim vesting | ~55k |
| Claim airdrop | ~75k |

## Security

- Uses OpenZeppelin audited ERC20/Ownable/MerkleProof
- No external calls in vesting/airdrop logic (reentrancy-safe)
- Fuzz tests cover edge cases
- Slither runs in CI

## License

MIT