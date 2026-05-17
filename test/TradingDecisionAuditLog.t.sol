// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../src/TradingDecisionAuditLog.sol";

contract TradingDecisionAuditLogTest is Test {
    // 2026-05-16: renamed `log` → `auditLog` because forge-std's Test
    // base class declares an `event log(string)` which collides on the
    // newer Solidity name-resolution rules.
    TradingDecisionAuditLog auditLog;
    address agent = address(0xA9E47);
    address attacker = address(0xBAD);

    // Local event declarations so vm.expectEmit can reference them
    // without the `Contract.Event` qualified-name syntax (which
    // requires Solidity ≥0.8.22 with specific compiler flags).
    event DecisionLogged(
        uint256 indexed tradeId,
        bytes32 indexed decisionHash,
        uint8 kind,
        uint64 ts
    );
    event AgentSignerRotated(address indexed previous, address indexed next);

    function setUp() public {
        auditLog = new TradingDecisionAuditLog(agent);
    }

    // ----------------------- construction -----------------------

    function test_zero_address_signer_reverts() public {
        vm.expectRevert(TradingDecisionAuditLog.ZeroAddress.selector);
        new TradingDecisionAuditLog(address(0));
    }

    function test_owner_is_deployer() public view {
        assertEq(auditLog.owner(), address(this));
    }

    function test_initial_signer_set() public view {
        assertEq(auditLog.agentSigner(), agent);
    }

    // ----------------------- logDecision -----------------------

    function test_agent_can_log() public {
        bytes32 h = keccak256("trade-1");
        vm.prank(agent);
        auditLog.logDecision(1, h, 1);
        (bytes32 stored, uint64 ts, uint8 kind) = auditLog.getDecision(1);
        assertEq(stored, h);
        assertEq(kind, 1);
        assertGt(ts, 0);
        assertEq(auditLog.total(), 1);
    }

    function test_attacker_cannot_log() public {
        bytes32 h = keccak256("trade-1");
        vm.prank(attacker);
        vm.expectRevert(TradingDecisionAuditLog.NotAgentSigner.selector);
        auditLog.logDecision(1, h, 1);
    }

    function test_same_tradeid_cannot_be_logged_twice() public {
        bytes32 h = keccak256("trade-1");
        vm.startPrank(agent);
        auditLog.logDecision(1, h, 1);
        vm.expectRevert(
            abi.encodeWithSelector(
                TradingDecisionAuditLog.DecisionAlreadyLogged.selector,
                1
            )
        );
        auditLog.logDecision(1, h, 2);
        vm.stopPrank();
    }

    function test_zero_hash_reverts() public {
        vm.prank(agent);
        vm.expectRevert(TradingDecisionAuditLog.ZeroHash.selector);
        auditLog.logDecision(1, bytes32(0), 1);
    }

    function test_invalid_kind_reverts() public {
        bytes32 h = keccak256("trade-1");
        vm.prank(agent);
        vm.expectRevert(
            abi.encodeWithSelector(
                TradingDecisionAuditLog.InvalidKind.selector,
                uint8(0)
            )
        );
        auditLog.logDecision(1, h, 0);
        vm.prank(agent);
        vm.expectRevert(
            abi.encodeWithSelector(
                TradingDecisionAuditLog.InvalidKind.selector,
                uint8(5)
            )
        );
        auditLog.logDecision(1, h, 5);
    }

    function test_emits_event() public {
        bytes32 h = keccak256("trade-1");
        vm.expectEmit(true, true, false, true);
        emit DecisionLogged(1, h, 1, uint64(block.timestamp));
        vm.prank(agent);
        auditLog.logDecision(1, h, 1);
    }

    function test_total_counter_increments() public {
        vm.startPrank(agent);
        auditLog.logDecision(1, keccak256("a"), 1);
        auditLog.logDecision(2, keccak256("b"), 2);
        auditLog.logDecision(99, keccak256("c"), 3);
        vm.stopPrank();
        assertEq(auditLog.total(), 3);
    }

    // ----------------------- isLogged -----------------------

    function test_isLogged_returns_false_for_unwritten() public view {
        assertEq(auditLog.isLogged(42), false);
    }

    function test_isLogged_returns_true_after_write() public {
        vm.prank(agent);
        auditLog.logDecision(42, keccak256("x"), 1);
        assertEq(auditLog.isLogged(42), true);
    }

    // ----------------------- signer rotation -----------------------

    function test_owner_can_rotate_signer() public {
        address newSigner = address(0xC0FFEE);
        vm.expectEmit(true, true, false, false);
        emit AgentSignerRotated(agent, newSigner);
        auditLog.rotateAgentSigner(newSigner);
        assertEq(auditLog.agentSigner(), newSigner);
    }

    function test_old_signer_cannot_log_after_rotation() public {
        address newSigner = address(0xC0FFEE);
        auditLog.rotateAgentSigner(newSigner);
        vm.prank(agent);
        vm.expectRevert(TradingDecisionAuditLog.NotAgentSigner.selector);
        auditLog.logDecision(1, keccak256("x"), 1);
    }

    function test_new_signer_can_log_after_rotation() public {
        address newSigner = address(0xC0FFEE);
        auditLog.rotateAgentSigner(newSigner);
        vm.prank(newSigner);
        auditLog.logDecision(1, keccak256("x"), 1);
        assertEq(auditLog.total(), 1);
    }

    function test_non_owner_cannot_rotate() public {
        vm.prank(attacker);
        vm.expectRevert(TradingDecisionAuditLog.NotOwner.selector);
        auditLog.rotateAgentSigner(attacker);
    }

    function test_rotate_to_zero_reverts() public {
        vm.expectRevert(TradingDecisionAuditLog.ZeroAddress.selector);
        auditLog.rotateAgentSigner(address(0));
    }
}
