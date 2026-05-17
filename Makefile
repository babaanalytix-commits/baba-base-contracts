# BABA Base Contracts — Makefile
# Run `make help` for usage.

.PHONY: help install build test test-verbose clean fmt deploy-sepolia deploy-mainnet verify-sepolia verify-mainnet

help:
	@echo "BABA Base Contracts — common targets:"
	@echo ""
	@echo "  make install         Install forge-std into ./lib"
	@echo "  make build           forge build"
	@echo "  make test            forge test"
	@echo "  make test-verbose    forge test -vvv (full traces)"
	@echo "  make fmt             forge fmt"
	@echo "  make clean           Remove out/ + cache/"
	@echo ""
	@echo "  make deploy-sepolia  Deploy + verify on Base Sepolia"
	@echo "  make deploy-mainnet  Deploy + verify on Base Mainnet"
	@echo ""
	@echo "  make verify-sepolia ADDR=0x... CONSTRUCTOR=0x..."
	@echo "  make verify-mainnet ADDR=0x... CONSTRUCTOR=0x..."
	@echo ""
	@echo "Required env (in .env or shell):"
	@echo "  DEPLOYER_PRIVATE_KEY    deployer wallet 0x...64hex"
	@echo "  AGENT_SIGNER_ADDRESS    signer wallet 0x...40hex"
	@echo "  BASE_SEPOLIA_RPC        Sepolia RPC URL"
	@echo "  BASE_MAINNET_RPC        Mainnet RPC URL"
	@echo "  BASESCAN_API_KEY        for verification"

install:
	# Forge installs dependencies as git submodules — directory must be
	# a git repo first. Idempotent: `git init` is safe to re-run.
	@if [ ! -d .git ]; then \
		echo "Initialising git repo..."; \
		git init -q; \
		git config user.name "babaanalytix-commits" 2>/dev/null || true; \
		git config user.email "baba.analytix@gmail.com" 2>/dev/null || true; \
	fi
	forge install foundry-rs/forge-std

build:
	forge build

test:
	forge test

test-verbose:
	forge test -vvv

fmt:
	forge fmt

clean:
	forge clean

# ─────────────── deploy ───────────────

deploy-sepolia:
	@test -n "$$DEPLOYER_PRIVATE_KEY" || (echo "DEPLOYER_PRIVATE_KEY not set"; exit 1)
	@test -n "$$AGENT_SIGNER_ADDRESS" || (echo "AGENT_SIGNER_ADDRESS not set"; exit 1)
	forge script script/Deploy.s.sol:Deploy \
		--rpc-url base_sepolia \
		--broadcast \
		--verify \
		--etherscan-api-key $$BASESCAN_API_KEY \
		-vvvv

deploy-mainnet:
	@test -n "$$DEPLOYER_PRIVATE_KEY" || (echo "DEPLOYER_PRIVATE_KEY not set"; exit 1)
	@test -n "$$AGENT_SIGNER_ADDRESS" || (echo "AGENT_SIGNER_ADDRESS not set"; exit 1)
	@echo "⚠ DEPLOYING TO BASE MAINNET — using real ETH."
	@read -p "Type 'yes' to proceed: " ans && [ "$$ans" = "yes" ] || (echo "aborted"; exit 1)
	forge script script/Deploy.s.sol:Deploy \
		--rpc-url base_mainnet \
		--broadcast \
		--verify \
		--etherscan-api-key $$BASESCAN_API_KEY \
		-vvvv

# ─────────────── manual verify ───────────────
# Use after a successful deploy if --verify was skipped.

verify-sepolia:
	@test -n "$(ADDR)" || (echo "Usage: make verify-sepolia ADDR=0x... CONSTRUCTOR=0x..."; exit 1)
	forge verify-contract \
		--chain-id 84532 \
		--etherscan-api-key $$BASESCAN_API_KEY \
		--constructor-args $(CONSTRUCTOR) \
		$(ADDR) \
		src/TradingDecisionAuditLog.sol:TradingDecisionAuditLog

verify-mainnet:
	@test -n "$(ADDR)" || (echo "Usage: make verify-mainnet ADDR=0x... CONSTRUCTOR=0x..."; exit 1)
	forge verify-contract \
		--chain-id 8453 \
		--etherscan-api-key $$BASESCAN_API_KEY \
		--constructor-args $(CONSTRUCTOR) \
		$(ADDR) \
		src/TradingDecisionAuditLog.sol:TradingDecisionAuditLog
