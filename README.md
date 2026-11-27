# Cooling-Off Vault

A vault that locks your funds automatically when the market crashes, so a
panic sell becomes physically impossible until you have cooled off.

Built for the **Reactive Omni Buildathon** on DoraHacks, track
**Set It and Forget It**. No keeper, no bot, no AI in the loop: the lock is
a deterministic on-chain reaction to an on-chain event.

## How it works

1. `MockPriceFeed` (Base Sepolia) stands in for an oracle price feed. When
   the price drops it emits `PriceDrop(oldPrice, newPrice, dropBps)`.
2. `ReactiveLocker` (Reactive Lasna testnet) subscribes to that event. Its
   `react()` decodes the drop, ignores anything below the 10% threshold,
   and otherwise requests a callback. The lock duration scales with the
   drop: a 20% crash locks twice as long as a 10% crash (capped at 30 days).
3. `CoolingOffVault` (Base Sepolia) receives the callback through the Base
   Sepolia callback proxy. The callback is authenticated twice: the caller
   must be the proxy, and the sender the proxy injects into the payload
   must be the authorized reactive contract. While locked, `withdraw()`
   reverts for everyone, including the vault owner. The lock can only be
   extended by a new crash, never shortened.

Callback debt on the vault is settled only from funds held above total
user deposits, so user funds can never be spent on network fees.

## Layout

- `src/MockPriceFeed.sol` - origin-chain price feed emitting PriceDrop
- `src/ReactiveLocker.sol` - reactive contract on Lasna (AbstractReactive)
- `src/CoolingOffVault.sol` - destination vault (AbstractCallback)
- `test/CoolingOff.t.sol` - unit tests with an etched mock system contract
- `lib/reactive-lib` - Reactive Network Omni SDK (reactive-lib-omni)

## Networks

| Piece | Chain | ID |
| --- | --- | --- |
| Price feed + vault | Base Sepolia | 84532 |
| Reactive contract | Reactive Lasna | 5318007 |

Base Sepolia callback proxy: `0x476F44b11F5C942c58f4c8E3d0300E5710743585`
Reactive system contract: `0x8888888888888888888888888888888888888888`

## Build and test

```bash
forge build
forge test
```

## Status

Contracts written and unit-tested locally (8/8). Testnet deployment,
end-to-end loop run, frontend, and demo video in progress.
Deadline: 5 Dec 2026, 20:00 UTC.
