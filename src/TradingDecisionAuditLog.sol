// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title TradingDecisionAuditLog
 * @notice Append-only on-chain log of trading decisions made by the
 *         BABA Capital Engine.
 *
 * Each decision the off-chain agent makes (open / close / skip-with-
 * reason) is hashed and written here. The contract stores ONLY the
 * hash plus minimal metadata — the full decision JSON lives off-chain
 * (IPFS or our own audit storage). On-chain anyone can verify "yes,
 * at block N the agent committed to this exact decision before the
 * outcome was knowable".
 *
 * Why this exists:
 *   1. Grant credibility — proves we're a real Base builder shipping
 *      tx volume, not just a marketing site.
 *   2. Auditable performance — every back-tested or live PnL claim
 *      can be cross-checked against the on-chain commitment.
 *   3. Reputation primitive — over time this builds a public,
 *      tamper-evident record that prospective subscribers (or
 *      capital partners) can independently verify.
 *
 * Gas profile (Base): writing 1 entry is ~50k gas. At Base mainnet
 * average gas ~0.005 gwei the cost per entry is fractions of a cent.
 * Cheap enough to log every action.
 *
 * Authorization model: a single `agentSigner` is permitted to write.
 * Owner (deployer) can rotate the signer if the off-chain key is
 * compromised. No upgrade path — if the contract needs to change
 * we deploy a new one and the off-chain agent reads from the
 * registry to find the current canonical log.
 */
contract TradingDecisionAuditLog {
    // -----------------------------------------------------------------
    // Types
    // -----------------------------------------------------------------

    struct Decision {
        bytes32 decisionHash; // keccak256 of canonical JSON
        uint64 ts;            // block timestamp at which it was logged
        uint8 kind;           // 1=open, 2=close, 3=skip, 4=adjust
    }

    // -----------------------------------------------------------------
    // Storage
    // -----------------------------------------------------------------

    /// @notice tradeId → recorded decision. tradeId is the agent's
    ///         internal monotonically-increasing identifier; the agent
    ///         is responsible for not reusing it.
    mapping(uint256 => Decision) public decisions;

    /// @notice total number of distinct decisions logged. Convenience
    ///         counter; the canonical `total` is the count of non-zero
    ///         entries in `decisions`.
    uint256 public total;

    /// @notice address authorised to call logDecision.
    address public agentSigner;

    /// @notice deployer; can rotate the signer.
    address public immutable owner;

    // -----------------------------------------------------------------
    // Events
    // -----------------------------------------------------------------

    event DecisionLogged(
        uint256 indexed tradeId,
        bytes32 indexed decisionHash,
        uint8 kind,
        uint64 ts
    );

    event AgentSignerRotated(address indexed previous, address indexed next);

    // -----------------------------------------------------------------
    // Errors
    // -----------------------------------------------------------------

    error NotOwner();
    error NotAgentSigner();
    error DecisionAlreadyLogged(uint256 tradeId);
    error InvalidKind(uint8 kind);
    error ZeroHash();
    error ZeroAddress();

    // -----------------------------------------------------------------
    // Construction
    // -----------------------------------------------------------------

    constructor(address initialAgentSigner) {
        if (initialAgentSigner == address(0)) revert ZeroAddress();
        owner = msg.sender;
        agentSigner = initialAgentSigner;
    }

    // -----------------------------------------------------------------
    // Modifiers
    // -----------------------------------------------------------------

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    modifier onlyAgentSigner() {
        if (msg.sender != agentSigner) revert NotAgentSigner();
        _;
    }

    // -----------------------------------------------------------------
    // Core: log a decision
    // -----------------------------------------------------------------

    /**
     * @notice Record a decision hash. Idempotent only in the sense
     *         that the same tradeId cannot be logged twice — the
     *         second call reverts.
     * @param tradeId Agent-side monotonic identifier for this decision.
     * @param decisionHash keccak256 of the canonical-JSON decision.
     * @param kind 1=open, 2=close, 3=skip, 4=adjust.
     */
    function logDecision(
        uint256 tradeId,
        bytes32 decisionHash,
        uint8 kind
    ) external onlyAgentSigner {
        if (decisionHash == bytes32(0)) revert ZeroHash();
        if (kind == 0 || kind > 4) revert InvalidKind(kind);
        if (decisions[tradeId].decisionHash != bytes32(0)) {
            revert DecisionAlreadyLogged(tradeId);
        }
        decisions[tradeId] = Decision({
            decisionHash: decisionHash,
            ts: uint64(block.timestamp),
            kind: kind
        });
        unchecked { total++; }
        emit DecisionLogged(tradeId, decisionHash, kind, uint64(block.timestamp));
    }

    // -----------------------------------------------------------------
    // Admin: rotate the off-chain agent signer
    // -----------------------------------------------------------------

    function rotateAgentSigner(address next) external onlyOwner {
        if (next == address(0)) revert ZeroAddress();
        address prev = agentSigner;
        agentSigner = next;
        emit AgentSignerRotated(prev, next);
    }

    // -----------------------------------------------------------------
    // Read helpers
    // -----------------------------------------------------------------

    function isLogged(uint256 tradeId) external view returns (bool) {
        return decisions[tradeId].decisionHash != bytes32(0);
    }

    function getDecision(uint256 tradeId)
        external
        view
        returns (bytes32 decisionHash, uint64 ts, uint8 kind)
    {
        Decision memory d = decisions[tradeId];
        return (d.decisionHash, d.ts, d.kind);
    }
}
