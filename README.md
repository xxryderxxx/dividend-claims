# dividend-claims

A self-contained Solidity dividend distributor for pro-rata native-token payouts. The owner sets share balances, distributions accrue to a scaled accumulator, and each account withdraws with `claim()`.

```bash
solc --bin --abi DividendDistributor.sol
```

`owed(address)` reports the current claimable balance without changing state. `owedBatch` and `sharesBatch` provide read-only helpers for indexers.

See `docs/accounting-notes.md` for the accumulator model.
