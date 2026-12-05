#!/usr/bin/env python3
'''Source-level checks for the DutchAuction contract.'''
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
CONTRACT = ROOT / 'src' / 'DutchAuction.sol'
REQUIRED = (
    'function price()',
    'function buy()',
    'function withdraw()',
    'function withdrawTo(',
    'function auctionState()',
    'function quoteAt(',
)


def fail(message: str) -> int:
    print(f'check: {message}', file=sys.stderr)
    return 1


def main() -> int:
    if not CONTRACT.is_file():
        return fail(f'missing {CONTRACT.relative_to(ROOT)}')
    text = CONTRACT.read_text(encoding='utf-8')
    non_empty = [line for line in text.splitlines() if line.strip()]

    if '// SPDX-License-Identifier: MIT' not in text:
        return fail('missing SPDX header')
    if 'pragma solidity ^0.8.20;' not in text:
        return fail('missing pragma')
    if any(line.strip().startswith('import ') for line in text.splitlines()):
        return fail('imports are not allowed')
    for marker in REQUIRED:
        if marker not in text:
            return fail(f'missing marker: {marker}')
    if len(non_empty) < 140:
        return fail(f'expected at least 140 non-empty lines, got {len(non_empty)}')

    print(f'contract: {CONTRACT.relative_to(ROOT)}')
    print(f'non-empty lines: {len(non_empty)}')
    print('check: ok')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
