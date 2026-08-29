# Accounting Notes

## Accumulator

Dividends are tracked with a fixed-point accumulator scaled by `PRECISION = 1e18`.

For a distribution of `D` over `S` outstanding shares:

```text
accDividendPerShare += (D * 1e18) / S
```

Each account stores the accumulator value at its last settlement. The newly accrued amount is:

```text
shares * (accDividendPerShare - lastAccDividendPerShare) / 1e18
```

## Settlement boundaries

- `setShares` and `setSharesBatch` settle the account before changing its balance.
- `claim` settles the caller, zeros pending dividends, then transfers native tokens.
- Rounding dust remains in the accumulator and is not assigned to an account.

## View helpers

`owed(address)` returns pending plus newly accrued dividends without mutating state. `owedBatch` and `sharesBatch` provide read-only access for indexers and dashboards.

## Worked rounding example

With `S = 3` and `D = 10`, integer division stores `3` units per share and leaves `1` unit of dust in the accumulator. The dust is not claimable by any single account.
