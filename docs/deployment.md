# Deployment notes

1. Compile with `solc --bin --abi src/DutchAuction.sol -o build`.
2. Pick `startTime_` in the future and keep `duration_` short enough to fit in `uint64`.
3. Confirm `startPrice_ >= reservePrice_`; the constructor rejects inverted curves.
4. Deploy with the seller address, item label, prices, start timestamp, and duration.
5. The contract holds proceeds until the seller calls `withdraw()` or `withdrawTo(address)`.
6. `buy()` accepts exactly `price()`; a stale quote reverts with `IncorrectPayment`.
7. Purchases are valid from `startTime` through `endTime` inclusive.
8. At the exact `endTime` block a purchase is still valid; the next block is closed.
9. After `endTime`, `price()` remains at `reservePrice` but `buy()` is closed.
10. Run `python3 scripts/check_contract.py` before broadcasting a deployment.
