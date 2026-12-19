// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "../src/MyToken.sol";

contract MerkleAirdropScript is Script {
    function run() external {
        // Example: generate merkle root for 3 recipients
        // In production, use a proper JS/TS script with merkletreejs
        address[] memory recipients = new address[](3);
        recipients[0] = 0x1111111111111111111111111111111111111111;
        recipients[1] = 0x2222222222222222222222222222222222222222;
        recipients[2] = 0x3333333333333333333333333333333333333333;

        uint256 amount = 1000 ether;
        bytes32[] memory leaves = new bytes32[](3);
        for (uint i = 0; i < 3; i++) {
            leaves[i] = keccak256(abi.encodePacked(recipients[i], amount));
        }

        // Build tree manually (simplified - use merkletreejs in real scripts)
        bytes32 root = _buildRoot(leaves);
        console.log("Merkle Root:", root);
    }

    function _buildRoot(bytes32[] memory leaves) internal pure returns (bytes32) {
        if (leaves.length == 0) return bytes32(0);
        bytes32[] memory current = leaves;
        while (current.length > 1) {
            bytes32[] memory next = new bytes32[]((current.length + 1) / 2);
            for (uint i = 0; i < current.length; i += 2) {
                if (i + 1 == current.length) {
                    next[i / 2] = current[i];
                } else {
                    next[i / 2] = keccak256(abi.encodePacked(current[i], current[i + 1]));
                }
            }
            current = next;
        }
        return current[0];
    }
}