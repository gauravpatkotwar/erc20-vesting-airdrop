// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";

/**
 * @title MyToken
 * @dev ERC20 with team vesting (linear, cliff) and Merkle airdrop.
 * Vesting: beneficiary can claim unlocked portion over duration after cliff.
 * Airdrop: one-time claim per leaf via Merkle proof.
 */
contract MyToken is ERC20, ERC20Burnable, Ownable {
    // Vesting schedule per beneficiary
    struct VestingSchedule {
        uint256 totalAmount;
        uint256 startTime;
        uint256 cliffDuration;
        uint256 vestingDuration;
        uint256 claimedAmount;
        bool revoked;
    }

    // Airdrop state
    bytes32 public immutable merkleRoot;
    mapping(bytes32 => bool) public claimedLeaves;
    uint256 public immutable airdropTotal;
    uint256 public airdropClaimed;

    mapping(address => VestingSchedule) public vestingSchedules;
    address[] public vestingBeneficiaries;

    event VestingCreated(address indexed beneficiary, uint256 amount, uint256 start, uint256 cliff, uint256 duration);
    event VestingClaimed(address indexed beneficiary, uint256 amount);
    event VestingRevoked(address indexed beneficiary);
    event AirdropClaimed(address indexed account, uint256 amount, bytes32 indexed leaf);
    event MerkleRootUpdated(bytes32 indexed newRoot);

    constructor(
        string memory name_,
        string memory symbol_,
        uint256 initialSupply_,
        bytes32 merkleRoot_,
        uint256 airdropTotal_
    ) ERC20(name_, symbol_) Ownable(msg.sender) {
        _mint(msg.sender, initialSupply_);
        merkleRoot = merkleRoot_;
        airdropTotal = airdropTotal_;
    }

    // ===== VESTING =====

    function createVestingSchedule(
        address beneficiary,
        uint256 amount,
        uint256 startTime,
        uint256 cliffDuration,
        uint256 vestingDuration
    ) external onlyOwner {
        require(beneficiary != address(0), "Zero address");
        require(amount > 0, "Zero amount");
        require(vestingDuration > 0, "Zero duration");
        require(balanceOf(address(this)) >= amount, "Insufficient contract balance");

        vestingSchedules[beneficiary] = VestingSchedule({
            totalAmount: amount,
            startTime: startTime,
            cliffDuration: cliffDuration,
            vestingDuration: vestingDuration,
            claimedAmount: 0,
            revoked: false
        });
        vestingBeneficiaries.push(beneficiary);
        emit VestingCreated(beneficiary, amount, startTime, cliffDuration, vestingDuration);
    }

    function revokeVesting(address beneficiary) external onlyOwner {
        VestingSchedule storage vs = vestingSchedules[beneficiary];
        require(!vs.revoked, "Already revoked");
        vs.revoked = true;
        emit VestingRevoked(beneficiary);
    }

    function _vestedAmount(VestingSchedule storage vs) internal view returns (uint256) {
        if (vs.revoked || block.timestamp < vs.startTime + vs.cliffDuration) return 0;
        if (block.timestamp >= vs.startTime + vs.cliffDuration + vs.vestingDuration) {
            return vs.totalAmount;
        }
        uint256 elapsed = block.timestamp - (vs.startTime + vs.cliffDuration);
        return (vs.totalAmount * elapsed) / vs.vestingDuration;
    }

    function claimVesting() external {
        VestingSchedule storage vs = vestingSchedules[msg.sender];
        require(vs.totalAmount > 0, "No vesting schedule");
        require(!vs.revoked, "Revoked");

        uint256 vested = _vestedAmount(vs);
        uint256 claimable = vested - vs.claimedAmount;
        require(claimable > 0, "Nothing to claim");

        vs.claimedAmount += claimable;
        _transfer(address(this), msg.sender, claimable);
        emit VestingClaimed(msg.sender, claimable);
    }

    function claimableVesting(address account) external view returns (uint256) {
        VestingSchedule storage vs = vestingSchedules[account];
        if (vs.totalAmount == 0 || vs.revoked) return 0;
        uint256 vested = _vestedAmount(vs);
        return vested > vs.claimedAmount ? vested - vs.claimedAmount : 0;
    }

    // ===== MERKLE AIRDROP =====

    function claimAirdrop(bytes32[] calldata proof, uint256 amount) external {
        bytes32 leaf = keccak256(abi.encodePacked(msg.sender, amount));
        require(!claimedLeaves[leaf], "Already claimed");
        require(MerkleProof.verify(proof, merkleRoot, leaf), "Invalid proof");
        require(airdropClaimed + amount <= airdropTotal, "Exceeds airdrop total");

        claimedLeaves[leaf] = true;
        airdropClaimed += amount;
        _transfer(address(this), msg.sender, amount);
        emit AirdropClaimed(msg.sender, amount, leaf);
    }

    // ===== ADMIN =====

    function updateMerkleRoot(bytes32 newRoot) external onlyOwner {
        merkleRoot = newRoot;
        emit MerkleRootUpdated(newRoot);
    }

    function recoverERC20(address token, uint256 amount) external onlyOwner {
        IERC20(token).safeTransfer(owner(), amount);
    }
}

// Minimal IERC20 for recover
interface IERC20 {
    function safeTransfer(address to, uint256 value) external;
}