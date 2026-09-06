#!/usr/bin/env bash
set -euo pipefail

solc --version
solc --bin --abi DividendDistributor.sol

printf 'Compiled DividendDistributor.sol\n'
