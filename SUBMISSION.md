# Cooling-Off Vault, submission evidence

Reactive Omni Buildathon (DoraHacks), track: Set It and Forget It.
Deployed and verified end to end on testnets, 27 Nov 2026.
SUBMITTED to DoraHacks 27 Nov 2026, status Under Review:
https://dorahacks.io/build/52134 (account: Google kusindara17@gmail.com;
video field uses the direct MP4 link to demo/cooling-off-vault-demo.mp4 in this repo).

## Contracts

| Contract | Network | Address |
|---|---|---|
| MockPriceFeed | Base Sepolia (84532) | 0xe8cC8BB17Ffe2de3AE96e80c9c67AAaF56DF66a4 |
| ReactiveLocker | Reactive Lasna (5318007) | 0xe8cC8BB17Ffe2de3AE96e80c9c67AAaF56DF66a4 |
| CoolingOffVault | Base Sepolia (84532) | 0x6c9c073cbCEB90aB7D3E04cb046B00019899b7a2 |
| Callback proxy | Base Sepolia | 0x476F44b11F5C942c58f4c8E3d0300E5710743585 |

Deployer (testnet only): 0x4Ab26C1B078FEfe013DF39ff45C80fc233EE60A5
Explorers: https://sepolia.basescan.org , https://lasna.reactscan.net , https://sepolia.etherscan.io

## Funding transactions

- lREACT conversion, 0.02 Sepolia ETH to the Reactive faucet contract (2.1 lREACT credited on Lasna):
  0x783d231e538855853fa7e72514682d14d78cabd569fe5d354612545f05d16dc4
- Bridge 0.06 ETH from Ethereum Sepolia to Base Sepolia via L1StandardBridge:
  0xde9860b919fa17b7ea9d8b2cf189d078c45b1319027f64e5a47596d857e1976a

## Deployment transactions

- MockPriceFeed deploy (Base Sepolia):
  0xac0ce789a7d0fda4f024c4241c1e5ba9bacdf578540992c545a06253fbe3e878
- ReactiveLocker deploy (Lasna, seeded with 0.5 lREACT; its constructor subscribes to the feed's PriceDrop event on chain 84532):
  0x4b26a1fe0356aa6aac7ed71fdb0e8cc26f69f749d3116c411b079ae21813df37
- CoolingOffVault deploy (Base Sepolia):
  0xcaf483b40b5922b11f82d672152212ebb8283677178b635d849b7fd2822eae44
- ReactiveLocker.setRecipient(vault) (Lasna):
  0xb43ee8a6c188c7a4463308c1ea3d55e71bdff3571624fd557d201ddbb363898f
- CoolingOffVault.fundSurplus() with 0.01 ETH (callback debt reserve, user deposits untouched):
  0xe9424691c333e6b90023e2dbdea08a4382f439e83a9f518da60f9967b0b4f246

## End-to-end loop test, 27 Nov 2026 (all verified on-chain)

For the live test the locker's base duration was temporarily set to 120 seconds
(tx 0xa83a5cf04aabcd3a4bb225ee81a93d62e1559a21b467cd2c3637cdc48d62ef65), so a
20 percent drop produced a 240 second lock instead of 6 days.

1. Price crash 1: feed.crash(2000), $2,000 to $1,600 on Base Sepolia:
   0x3824458f476c5b616eddc3606808dd81039305fad5eb25136f1c17996f607925
   The locker on Lasna reacted on its own (lockRequests = 1) and the callback
   locked the vault (lockCount = 1, isLocked = true, 240 seconds).
2. Deposit 0.02 ETH into the vault:
   0x09ab04d56a5d632b559eef3ebc56918026ac1a43b0ca00e293fcff7ffbebd261
3. Price crash 2: feed.crash(2000), $1,600 to $1,280:
   0x41ff581b3a7656c7e82751505c9eff9a4554fa4b82daf6f7e4cb17929a432e49
   Second reactive lock landed (lockRequests = 2, lockCount = 2).
4. Withdrawal attempt while locked, with a real balance: reverted with the
   contract's custom error Locked(1795776490), verified by eth_call simulation.
   No one, including the owner, can withdraw during the cooling-off period.
5. After the lock expired, withdrawal of the full 0.02 ETH succeeded:
   0x5061b2e39579bb9df0793e5c9ef5a16efd89cb1527f054e209ba4ac7537dd761
   (totalDeposits and the test balance returned to 0.)
6. Final state restored for judging: base duration back to 3 days
   (0xb1c4a4950698edfc969163080be0671371c30eafe99d3fa7577914c6d81f2061) and the
   feed price back to $2,000
   (0x4a884ccfa02a02f4f9b311d702c6a92edefc9bdaf5a166e4a6bbe3afc8316c49).

## Demo video, 27 Nov 2026

Text-only demo (no voiceover), 94 seconds, 1920x1080: demo/cooling-off-vault-demo.mp4
(also in Google Drive, folder "Cooling-Off Vault Demo").
The locked-frontend scene shows a third real lock, triggered live during filming:
base duration temporarily 120 seconds on Lasna
(0x83fa5743893ff7aca8fec6e2a31497ccc37b845b7450c2a2e27b51dcf63bc889), then
feed.crash(2000), $2,000 to $1,600
(0x077efa0196489a5060db4bcee1261d4e8cd1164c935d70a57311351e26a1c8fe);
the vault locked (lockCount = 3) and the frontend showed LOCKED with the countdown.
After filming, production state was restored again: base duration 3 days
(0x6bc736c4c60fe16fcec65af4bfaaa8e8e6f4f94c608cfd08983744cf50b0e1cc) and price $2,000
(0x4eae283176b6013a6b9b17846985c81fdc04109b64c6b352a228ffd5c9cf7e88), verified on-chain.
Transaction proof screenshots in the video use Blockscout (base-sepolia.blockscout.com)
because Basescan's Cloudflare check blocked every capture route; the hashes are identical.

## Notes

- Lock duration scales with the drop: duration = baseDuration x dropBps / thresholdBps,
  threshold 10 percent, base 3 days, capped at 30 days. A 20 percent drop locks for 6 days
  in the production configuration.
- Callback costs are paid from a separate owner-funded surplus; the vault's coverDebt()
  refuses to touch user deposits.
