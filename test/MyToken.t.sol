// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "../src/MyToken.sol";

contract MyTokenTest is Test {
    MyToken token;
    address owner = address(0x1);
    address alice = address(0x2);
    address bob = address(0x3);
    address carol = address(0x4);

    uint256 constant INITIAL_SUPPLY = 1_000_000 ether;
    uint256 constant AIRDROP_TOTAL = 100_000 ether;
    uint256 constant AIRDROP_AMOUNT = 1000 ether;

    bytes32[] leaves;
    bytes32 merkleRoot;

    function setUp() public {
        vm.prank(owner);
        // Build merkle tree for 3 recipients
        address[] memory recipients = new address[](3);
        recipients[0] = alice;
        recipients[1] = bob;
        recipients[2] = carol;

        leaves = new bytes32[](3);
        for (uint i = 0; i < 3; i++) {
            leaves[i] = keccak256(abi.encodePacked(recipients[i], AIRDROP_AMOUNT));
        }
        merkleRoot = _buildRoot(leaves);

        token = new MyToken("MyToken", "MTK", INITIAL_SUPPLY, merkleRoot, AIRDROP_TOTAL);
        // Give contract some tokens for vesting
        vm.prank(owner);
        token.transfer(address(token), 500_000 ether);
    }

    function _buildRoot(bytes32[] memory leaves) internal pure returns (bytes32) {
        if (leaves.length == 0) return bytes32(0);
        bytes32[] memory current = leaves;
        while (current.length > 1) {
            bytes32[] memory next = new bytes32[]((current.length + 1) / 2);
            for (uint i = 0; i < current.length; i += 2) {
                if (i + 1 == current.length) next[i / 2] = current[i];
                else next[i / 2] = keccak256(abi.encodePacked(current[i], current[i + 1]));
            }
            current = next;
        }
        return current[0];
    }

    function _getProof(uint256 index) internal view returns (bytes32[] memory) {
        // Simplified proof generation for test
        bytes32[] memory proof = new bytes32[](1);
        uint256 siblingIndex = index % 2 == 0 ? index + 1 : index - 1;
        proof[0] = leaves[siblingIndex];
        return proof;
    }

    // ===== BASIC ERC20 =====

    function testNameSymbol() public {
        assertEq(token.name(), "MyToken");
        assertEq(token.symbol(), "MTK");
    }

    function testInitialSupply() public {
        assertEq(token.totalSupply(), INITIAL_SUPPLY);
        assertEq(token.balanceOf(owner), INITIAL_SUPPLY);
    }

    function testTransfer() public {
        vm.prank(owner);
        token.transfer(alice, 100 ether);
        assertEq(token.balanceOf(alice), 100 ether);
    }

    function testBurn() public {
        vm.prank(owner);
        token.burn(100 ether);
        assertEq(token.totalSupply(), INITIAL_SUPPLY - 100 ether);
    }

    // ===== VESTING =====

    function testCreateVesting() public {
        vm.prank(owner);
        token.createVestingSchedule(alice, 1000 ether, block.timestamp, 3600, 86400); // 1h cliff, 1d vest
        assertEq(token.vestingSchedules(alice).totalAmount, 1000 ether);
    }

    function testVestingCliff() public {
        vm.prank(owner);
        token.createVestingSchedule(alice, 1000 ether, block.timestamp, 3600, 86400);
        // Before cliff - nothing claimable
        assertEq(token.claimableVesting(alice), 0);
        // After cliff
        vm.warp(block.timestamp + 3601);
        assertGt(token.claimableVesting(alice), 0);
    }

    function testVestingLinear() public {
        vm.prank(owner);
        token.createVestingSchedule(alice, 1000 ether, block.timestamp, 0, 100); // no cliff, 100s vest
        vm.warp(block.timestamp + 50); // halfway
        uint256 claimable = token.claimableVesting(alice);
        assertEq(claimable, 500 ether); // 50%
    }

    function testClaimVesting() public {
        vm.prank(owner);
        token.createVestingSchedule(alice, 1000 ether, block.timestamp, 0, 100);
        vm.warp(block.timestamp + 100); // fully vested
        vm.prank(alice);
        token.claimVesting();
        assertEq(token.balanceOf(alice), 1000 ether);
    }

    function testRevokedVesting() public {
        vm.prank(owner);
        token.createVestingSchedule(alice, 1000 ether, block.timestamp, 0, 100);
        vm.prank(owner);
        token.revokeVesting(alice);
        vm.warp(block.timestamp + 200);
        assertEq(token.claimableVesting(alice), 0);
    }

    // ===== AIRDROP =====

    function testClaimAirdrop() public {
        bytes32[] memory proof = _getProof(0); // alice's proof
        vm.prank(alice);
        token.claimAirdrop(proof, AIRDROP_AMOUNT);
        assertEq(token.balanceOf(alice), AIRDROP_AMOUNT);
        assertEq(token.airdropClaimed(), AIRDROP_AMOUNT);
    }

    function testDoubleClaimAirdropFails() public {
        bytes32[] memory proof = _getProof(0);
        vm.prank(alice);
        token.claimAirdrop(proof, AIRDROP_AMOUNT);
        vm.prank(alice);
        vm.expectRevert("Already claimed");
        token.claimAirdrop(proof, AIRDROP_AMOUNT);
    }

    function testInvalidProofFails() public {
        bytes32[] memory proof = new bytes32[](1);
        proof[0] = bytes32(0xdead);
        vm.prank(alice);
        vm.expectRevert("Invalid proof");
        token.claimAirdrop(proof, AIRDROP_AMOUNT);
    }

    function testAirdropExceedsTotalFails() public {
        // Try to claim more than airdropTotal
        bytes32[] memory proof = _getProof(0);
        vm.prank(alice);
        vm.expectRevert("Exceeds airdrop total");
        token.claimAirdrop(proof, AIRDROP_TOTAL + 1 ether);
    }

    // ===== FUZZ TESTS =====

    function testFuzzTransfer(uint256 amount) public {
        vm.assume(amount <= INITIAL_SUPPLY);
        vm.prank(owner);
        token.transfer(alice, amount);
        assertEq(token.balanceOf(alice), amount);
    }

    function testFuzzVestingClaim(uint256 amount, uint256 duration) public {
        vm.assume(amount > 0 && amount <= 10000 ether);
        vm.assume(duration > 0 && duration <= 365 days);
        vm.prank(owner);
        token.createVestingSchedule(alice, amount, block.timestamp, 0, duration);
        vm.warp(block.timestamp + duration);
        vm.prank(alice);
        token.claimVesting();
        assertEq(token.balanceOf(alice), amount);
    }

    // ===== INVARIANT =====

    invariantTotalSupplyConsistent() public {
        // Total supply should always equal initial supply (no minting except airdrop/vesting from contract balance)
        // This is a simplified invariant - in reality, airdrop/vesting tokens come from contract balance
        assertEq(token.totalSupply(), INITIAL_SUPPLY);
    }
}