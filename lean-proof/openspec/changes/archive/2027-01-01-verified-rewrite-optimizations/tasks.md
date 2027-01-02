# Tasks: verified-rewrite-optimizations

- [x] 1.1 Inventory TS optimizer rules with implement/deferred classification.
- [x] 1.2 State rewrites as `_rw_*` words in ff/lib/rewrites.ff (null sequences, algebraic identities, swap-commutativity; push dup deferred with reason).
- [x] 2.1 Prelude-load rewrites.ff like primitives.ff (trusted-base accounting, gate target proves); emitter registers candidates in sealed allowances; fbm_verify tries rewrites after ordinary callees + sealed-head check (sealed-rewrites pin: idpos/caller fails, ownzero proves).
- [x] 2.2 Pin file: each rewrite word proves through automation; pins.py checks.
- [x] 3.1 Measure gate counts/sealing/time before-after; lake build, pins exit 0; sync spec and archive.
