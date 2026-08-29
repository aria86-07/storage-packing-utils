# Deployment checklist

1. Pin a solc release (0.8.20 or newer) and record its version in the release
   notes.
2. Run `python3 compile.py --solc /path/to/solc` and keep the produced ABI
   with the deployment record.
3. Deploy from the account that should own the write path; the constructor
   assigns the admin role to the deployer.
4. Confirm `admin()` returns the expected address and `frozen()` returns false.
5. Write one word with `store(1, 2, 3)` and read it back with `readStored()`.
6. If the contract should be read-only after setup, call `setFrozen(true)`.
7. Hand the admin role to a multisig with `transferAdmin` when the deployer
   key is not the long-term owner.

## Rollback

There is no upgrade path. A faulty deployment is replaced by a new address,
and consumers are pointed at it through whatever registry you already use.
