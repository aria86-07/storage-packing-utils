# Storage layout notes

## Word layout

| bits     | lane | field |
|----------|------|-------|
| 0..63    | 0    | a     |
| 64..127  | 1    | b     |
| 128..191 | 2    | c     |

The top 64 bits of the 256-bit slot stay zero, which keeps the word safe to
compare and to log.

## Gas sketch

- One packed write touches one storage slot: 20k gas cold, 5k warm.
- Writing three separate `uint64` state variables touches three slots.
- `storeMany` amortises the admin check and the freeze check across a batch.
- View helpers (`lane`, `unpack`, `maskLow`) cost no gas off-chain.

## Things that surprised me

- Shifting a `uint192` by 128 bits is fine; shifting by 192 would silently
  produce zero, so lane indices are checked before every shift.
- `type(uint192).max >> (192 - bits)` is the cheapest way to build a prefix
  mask for one, two, or three lanes.
- Solidity 0.8 checked arithmetic does not apply to shifts, so bounds checks
  live in the functions instead of relying on the compiler.
