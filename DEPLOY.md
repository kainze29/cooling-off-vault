# Deploy runbook, Cooling-Off Vault

Deployer wallet: 0x4Ab26C1B078FEfe013DF39ff45C80fc233EE60A5
Key file (0600, never print): ~/workspace/goals/reactive-omni-buildathon-cooling-off-vault/hidden_files/deployer.json
Load key in shell: export KEY=$(python3 -c "import json;print(json.load(open('$HOME/workspace/goals/reactive-omni-buildathon-cooling-off-vault/hidden_files/deployer.json'))['privateKey'])")

## Funding (testnet only)
1. Get Ethereum Sepolia ETH to the deployer (Google Cloud faucet failed
   27 Nov with a generic error; pk910 PoW faucet is the fallback).
2. Bridge part to Base Sepolia via L1StandardBridge (Ethereum Sepolia)
   0xfd0Bf71F60660E2f608ed56e1659C450eB113120, function
   bridgeETH(uint32 _minGasLimit, bytes _extraData) payable, minGasLimit 200000.
   Verified against docs.base.org base-contracts page 27 Nov.
3. Convert part to lREACT: send Sepolia ETH to the Reactive faucet contract
   (Ethereum Sepolia 0x9b9BB25f1A81078C544C829c5EB7822d747Cf434 or Base
   Sepolia 0x2afaFD298b23b62760711756088F75B7409f5967). 1 ETH = 100 lREACT,
   credited on Lasna to the sender address. 0.02 ETH -> 2 lREACT is plenty.

## Deploy order (cycle broken at the locker)
1. Base Sepolia: MockPriceFeed(200_000_000_000)
   forge create src/MockPriceFeed.sol:MockPriceFeed --rpc-url https://sepolia.base.org --private-key $KEY --constructor-args 200000000000
2. Lasna: ReactiveLocker(feed) with seed value 0.5 lREACT
   forge create src/ReactiveLocker.sol:ReactiveLocker --rpc-url https://lasna-rpc.rnk.dev/ --private-key $KEY --constructor-args <FEED> --value 0.5ether
3. Base Sepolia: CoolingOffVault(locker)
   forge create src/CoolingOffVault.sol:CoolingOffVault --rpc-url https://sepolia.base.org --private-key $KEY --constructor-args <LOCKER>
4. Lasna: cast send <LOCKER> "setRecipient(address)" <VAULT> --rpc-url https://lasna-rpc.rnk.dev/ --private-key $KEY
5. Fund vault debt surplus: cast send <VAULT> "fundSurplus()" --value 0.01ether (Base Sepolia)
   Fund locker reserves if needed: system contract depositTo(locker) with lREACT.

## End-to-end loop test
1. Deposit into vault from deployer (Base Sepolia): cast send <VAULT> "deposit()" --value 0.05ether
2. Set demo duration: cast send <LOCKER> "setBaseDuration(uint256)" 120 (Lasna) so the demo lock lasts minutes, not days.
3. Crash the feed: cast send <FEED> "crash(uint256)" 2000 (Base Sepolia, -20%)
4. Wait for the reactive tx on Lasna (lockRequests becomes 1, LockRequested event) and the callback landing on Base Sepolia (vault isLocked() true, coolingOffUntil set, VaultLocked event).
5. Try withdraw while locked: must revert Locked.
6. Wait out the lock, withdraw succeeds.
7. Restore baseDuration to 3 days for the final submission state.
8. Collect every tx hash into SUBMISSION.md for the DoraHacks entry.
