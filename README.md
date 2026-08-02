# storage-packing-utils

Packing helpers for three small integers that share one storage word.

- `pack(a, b, c)` returns a `uint192` word.
- `unpack(word)` returns the three `uint64` values.

```
python3 compile.py --solc "$(command -v solc)"
```

More notes land as the contract grows.
