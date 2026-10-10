# Claim Sequence

1. The administrator calls `distribute{value: amount}()`.
2. The accumulator increases by `amount * 1e18 / totalShares`.
3. An account calls `claim()`.
4. `claim()` settles accrued dividends into `pendingDividends`.
5. The pending balance is zeroed before the native-token transfer.
6. The account receives the settled amount.

## Failure cases

- `NothingToClaim` when the settled balance is zero.
- `InsufficientContractBalance` when the contract cannot cover the claim.
- `ReentrantCall` when a claim attempts to re-enter during settlement.

## Invariant

The contract balance must remain at least the sum of all pending dividends plus unclaimed accrued dividends. `availableDividends` exposes the current balance for operational checks.
