// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "../src/MyToken.sol";

contract DeployScript is Script {
    function run() external returns (MyToken) {
        // Params - CHANGE THESE FOR YOUR DEPLOY
        string memory name = "MyToken";
        string memory symbol = "MTK";
        uint256 initialSupply = 1_000_000 ether;
        bytes32 merkleRoot = 0x0; // Generate from script/MerkleAirdrop.s.sol
        uint256 airdropTotal = 100_000 ether;

        vm.startBroadcast();
        MyToken token = new MyToken(name, symbol, initialSupply, merkleRoot, airdropTotal);
        vm.stopBroadcast();

        console.log("Deployed MyToken at:", address(token));
        return token;
    }
}