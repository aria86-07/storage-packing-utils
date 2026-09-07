# storage-packing-utils

Three small unsigned integers rarely need three storage slots. This contract
packs them into a single 192-bit word so a mapping value or a state variable
costs one warm slot instead of three.

## What it does

- `pack(a, b, c)` folds three `uint64` values into one `uint192`.
- `unpack(word)` returns the same triple in the original order.
- Lane helpers (`lane`, `withLane`, `swapLanes`) read or rewrite one value
  without touching the other two.
- `store` and `storeMany` write packed words through an admin-only path and
  emit `WordStored` for each write.
- `setFrozen(true)` stops writes without redeploying the contract.

## Edge cases worth knowing

- Values are `uint64`, so the packing step rejects nothing; overflow is
  prevented by the type system before the call is made.
- `lane` and `withLane` revert with `LengthMismatch` for an index above 2.
- `storeMany` requires a flat array whose length is a multiple of three.
- The contract keeps only the most recent word; historical words belong in
  events or in your own mapping.

## Usage

```solidity
StoragePacking packing = new StoragePacking();
uint192 word = packing.pack(7, 42, 9001);
(uint64 a, uint64 b, uint64 c) = packing.unpack(word);
```

Compile with a local solc:

```
python3 compile.py --solc "$(command -v solc)"
```

## Caveats

- The write path is intentionally small: no upgrade hooks, no proxies.
- Packing saves storage only when the three values genuinely fit in 64 bits.
- This repository targets solc 0.8.20 and newer; there are no imports to pin.

## Tests

There is no test framework dependency. `compile.py` compiles the contract and
fails the process on any solc error, which is the check used in CI.
