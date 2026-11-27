# Demo video script, Cooling-Off Vault

Format: 16:9, 1920x1080. Target length 60 to 90 seconds, hard cap under 3 minutes.
NO voiceover (user decision 27 Nov 2026: an AI voice would be obvious; text only).
The lines below appear as large on-screen text, one scene at a time, each held long
enough to read comfortably (roughly 0.45 seconds per word, minimum 4 seconds).
A very quiet instrumental music bed is allowed; no voice of any kind.
Visuals: real screenshots of the live frontend at https://kainze29.github.io/cooling-off-vault/
plus explorer pages for the real test transactions. No mockups.

## On-screen text (verbatim)

1. TITLE
"This is Cooling-Off Vault, built on the Reactive Network, for the Set It and Forget It track."

2. PROBLEM
"When markets crash, people panic-sell at the bottom. Warnings do not help. So this vault removes the choice, automatically, exactly when it matters."

3. HOW IT WORKS / DEPOSIT
"Users deposit ETH into the vault on Base Sepolia. A price feed publishes the ETH price on the same chain. On Lasna, the Reactive Network chain, a reactive contract is subscribed to that feed. Nobody calls it. It simply watches."

4. CRASH
"Now we simulate a crash. The price drops twenty percent in a single move."

5. LOCK
"The reactive contract sees the drop and fires a callback across chains. Seconds later, the vault on Base Sepolia is locked. Withdrawals now revert, for everyone, including the vault owner. There is no admin key and no early unlock."

6. SCALING
"The lock length scales with the size of the drop. A ten percent drop locks for three days, twenty percent for six days, capped at thirty days."

7. UNLOCK
"When the cooling-off period ends, withdrawals work again, exactly as before. And the callback costs are paid from a separate owner-funded reserve, never from user deposits."

8. CLOSE
"Set it, forget it, and let the contract keep its cool when you cannot. Cooling-Off Vault, live on Base Sepolia and Lasna today."

## Shot list

1. Title card: project name, track, live links (Pages URL + GitHub repo).
2. Live frontend, calm state: price $2,000, vault unlocked, lock count visible.
3. Live frontend or explorer: the deposit transaction and vault totals.
4. Live frontend: price after the crash ($1,600), drop highlighted.
5. Live frontend: LOCKED state with the countdown running (captured during a real
   240 second demo lock, coordinated live with the operator).
6. Card: withdrawal attempt reverts with the contract error Locked(until),
   plus the BaseScan page of a crash transaction.
7. Live frontend: unlocked again; withdrawal transaction on BaseScan.
8. Closing card: three-box diagram (PriceFeed, ReactiveLocker on Lasna,
   CoolingOffVault), tagline, links.

## Production notes

- The demo lock uses a temporary 120 second base duration (240 second lock for a
  20 percent drop); production configuration is 3 days base, restored after filming.
- Music: very quiet instrumental bed only, no voice. Scene timing comes from text length, not audio.
- Copy the finished MP4 to Google Drive immediately after rendering, before
  reporting back, with file name, size and sha256.
