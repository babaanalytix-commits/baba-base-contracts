# baba-base-contracts

On-chain primitives for the **BABA Capital Engine** — a multi-strategy
crypto trading system spanning perpetual futures (Hyperliquid, GRVT,
Pacifica) and prediction markets (Polymarket).

This repository holds the Solidity contracts that anchor the off-chain
agent's claims on a public chain. Built for **Base**.

---

## What's here

### `TradingDecisionAuditLog`

A minimal append-only log of trading decisions. Every time the
off-chain agent commits to an action (open / close / skip-with-reason /
adjust), it computes `keccak256(canonical-decision-JSON)` and writes
the hash on-chain.

Stored on-chain (per decision):
- `decisionHash` — `keccak256` of the canonical JSON
- `ts` — block timestamp at which it was recorded
- `kind` — 1=open, 2=close, 3=skip, 4=adjust

Stored off-chain (anyone can verify by hashing it):
- The full decision JSON, including strategy name, asset, side,
  size, reasoning, expected return, risk gates that fired, etc.

### Why this exists

Trading systems make claims (PnL, win rate, edge persistence) that
are notoriously hard to verify after the fact. With this contract,
every claim can be audited: "yes, at block N the agent committed to
this exact decision before the outcome was knowable, and the hash
matches the JSON we're showing you now."

Three audiences benefit:
1. **Grant evaluators** — proves we're a real Base builder shipping
   transactions, not just a marketing site.
2. **Subscribers** — back-tested results presented for sale can be
   cross-checked against the on-chain commitment.
3. **Future capital partners** — building a public, tamper-evident
   reputation that compounds over time.

---

## Authorization model

Single agent signer (rotatable by deployer):

```
deployer ──────owner────────► rotate agentSigner
agentSigner ──onlyAgentSigner─► logDecision()
```

If the off-chain key is compromised, the deployer rotates it via
`rotateAgentSigner`. No upgrade path on the log itself — if the
contract needs structural changes, deploy a new one and the
off-chain agent reads from the registry to find the canonical log.

---

## Gas profile

Writing one entry on Base: ~50,000 gas.
At Base mainnet ~0.005 gwei average gas, one entry costs fractions
of a cent. Cheap enough to log every agent action without
strategic gas-bucket budgeting.

---

## Local development

```bash
forge install foundry-rs/forge-std
forge build
forge test
```

15 unit tests covering construction, authorization, decision logging,
event emission, counter integrity, and signer rotation.

---

## Deployment

```bash
# Base Sepolia testnet
forge create \
  --rpc-url $BASE_SEPOLIA_RPC \
  --private-key $DEPLOYER_PRIVATE_KEY \
  src/TradingDecisionAuditLog.sol:TradingDecisionAuditLog \
  --constructor-args $AGENT_SIGNER_ADDRESS

# Verify on Basescan Sepolia
forge verify-contract \
  --rpc-url $BASE_SEPOLIA_RPC \
  --etherscan-api-key $BASESCAN_API_KEY \
  $DEPLOYED_ADDRESS \
  src/TradingDecisionAuditLog.sol:TradingDecisionAuditLog \
  --constructor-args $(cast abi-encode "constructor(address)" $AGENT_SIGNER_ADDRESS)
```

Off-chain integration: `ops/onchain/audit_log_writer.py` (in the
`baba-capital-engine` repo) computes the canonical hash and calls
`logDecision`.

---

## License

MIT.
