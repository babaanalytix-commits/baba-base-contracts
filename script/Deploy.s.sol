// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../src/TradingDecisionAuditLog.sol";

/**
 * @notice Deploy TradingDecisionAuditLog to the configured network.
 *
 * Required env:
 *   DEPLOYER_PRIVATE_KEY  - 0x... 64-hex deployer key (becomes owner)
 *   AGENT_SIGNER_ADDRESS  - 0x... 40-hex signer that can call logDecision
 *
 * Usage:
 *   forge script script/Deploy.s.sol:Deploy \
 *     --rpc-url base_sepolia \
 *     --broadcast \
 *     --verify
 */
contract Deploy is Script {
    function run() external returns (TradingDecisionAuditLog log) {
        uint256 pk = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address agentSigner = vm.envAddress("AGENT_SIGNER_ADDRESS");
        require(agentSigner != address(0), "AGENT_SIGNER_ADDRESS=0x0");

        vm.startBroadcast(pk);
        log = new TradingDecisionAuditLog(agentSigner);
        vm.stopBroadcast();

        console.log("TradingDecisionAuditLog deployed at:", address(log));
        console.log("Owner:", log.owner());
        console.log("AgentSigner:", log.agentSigner());
    }
}
