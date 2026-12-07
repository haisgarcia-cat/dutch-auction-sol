# dutch-auction-sol

Single-item Dutch auction. The asking price falls in a straight line from `startPrice` to `reservePrice`; the first caller to send the exact current price becomes the buyer.

## Quick start

```sh
solc --bin --abi src/DutchAuction.sol -o build
python3 scripts/check_contract.py
```

No package manager, imports, or external libraries are required.

## Constructor

| Argument | Type | Notes |
| --- | --- | --- |
| `seller_` | `address payable` | Receives auction proceeds through `withdrawTo`. |
| `item_` | `string` | Human-readable item label; must be non-empty. |
| `startPrice_` | `uint256` | Price at `startTime_`. |
| `reservePrice_` | `uint256` | Floor price at `endTime`. |
| `startTime_` | `uint64` | Unix timestamp for the first valid purchase. |
| `duration_` | `uint64` | Seconds until the auction closes. |

## Entrypoints

| Function | Access | Result |
| --- | --- | --- |
| `price()` | anyone | Current price from the linear curve. |
| `quoteAt(uint256)` | anyone | Price at an arbitrary timestamp. |
| `buy()` | anyone, payable | Buys the item for the exact current price. |
| `withdraw()` | seller | Sends proceeds to the seller. |
| `withdrawTo(address payable)` | seller | Sends proceeds to a chosen address. |
| `auctionState()` | anyone | Current price, sale flag, buyer, paid price, proceeds, end time. |
| `timeLeft()` | anyone | Seconds remaining, floored at zero. |

## Sample call

```sh
cast call $AUCTION 'price()(uint256)'
# 742500000000000000

cast send $AUCTION 'buy()' --value 742500000000000000
```

A purchase must match `price()` exactly. If the next block changes the price, the transaction reverts with `IncorrectPayment(expected, received)`.

## Exit codes

`scripts/check_contract.py` is a source-level smoke check.

| Code | Meaning |
| --- | --- |
| `0` | Contract shape and required entrypoints are present. |
| `1` | A required marker is missing or the file is malformed. |

## Tests

```sh
python3 scripts/check_contract.py
solc --bin --abi src/DutchAuction.sol -o build
```

The checker verifies the SPDX header, pragma, absence of imports, required functions, and minimum non-empty line count.
