# Deployment Checklist

1. Compile with `solc --bin --abi DividendDistributor.sol` using solc 0.8.20 or newer.
2. Deploy from the administrator account.
3. Confirm `owner()` returns the intended administrator.
4. Set initial share balances with `setShares` or `setSharesBatch`.
5. Fund the first distribution with `distribute{value: amount}()`.
6. Verify `owed(account)` for a sample account.
7. Exercise `claim()` from a non-administrator account.
8. Keep the deployment transaction hash and ABI with release notes.

## Operational limits

- `distribute` requires a non-zero share supply.
- A single account cannot exceed `MAX_SHARES_PER_ACCOUNT`.
- Claims require the contract balance to cover the settled amount.
- `setSharesBatch` rejects mismatched argument lengths.
