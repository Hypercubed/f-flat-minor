# Taylor-core error profile (atan/atanh), grid-checked outside tested ranges

Date: 2026-12-23. Reference: mpmath 80 dps, floor comparison, word output via
the Bun interpreter on preprocessed cores. Ratios r = u/v in
{0.1,0.25,1/3,0.4,0.5,0.6,0.7,0.8,0.9,0.95,0.98,0.99}, N (digits) in
{5,10,20,30,40}; 60 points per core, all outside the `.test.ffp` ranges where
noted.

## Headline

- `_atan__core_scaled` and `_atanh__core_scaled` are **exact at every sampled
  N for r <= 0.4** (0 diffs).
- **atan core**: r=0.5 inexact only at N=40; r>=0.6 inexact from N=20; r>=0.9
  inexact at every N including N=5. Worst relative error 1.3e-2 (r=0.99,N=5);
  still 2.6e-3 at r=0.99,N=30. Error does not vanish with N near r=1.
- **atanh core**: worse throughout. Worst relative error 1.5e-1 (r=0.99,N=5),
  4.6e-2 at N=30; r>=0.6 inexact from N=10.

## Sample points (word vs reference floor)

atan: (99,100,N=30) word ...114326109316 vs ref ...898871517272,
diff ~2.1e18 abs (~2.6e-3 rel). (7,10,N=10) diff 8 ulps. (4,5,N=10) diff 3676.
atanh: (4,5,N=10) word 10986107467 vs ref 10986122886 (off 15419, 1.4e-6 rel);
(49,50,N=30) ~5e-3 rel; (2,3,N=10) off 2 from true floor 8047189562.

## Cause

Taylor term count (6N+4)/5+10 is insufficient for ratios near 1 (term ratio
r^2; r=0.99 needs ~460 terms for 1e-2 at any N, so no bounded constant-term
fix covers the range), and the cores carry **no internal range reduction** --
reduction lives only in the atan.ffp wrappers (`__atan_pos_scaled` pi/4
branch). Wrapper-grid points looked clean because of that reduction, not core
accuracy.

## Consequence

No correctness claim for iln, atan-inv guard digits, nln2, or anything built
on the cores until a range-reducing core (or the parked induction work) lands.
A term-count-only word fix is not bounded; range reduction inside the cores is
a definition rewrite requiring the behavior-equivalence protocol and was not
forced per the working rules.
