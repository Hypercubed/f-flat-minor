# Hyperoperation grid evidence (salvage artifact)

Recorded from the completed evidence subtask for the hyperoperation discharge stop.
Scope: targets `ack`, `^^`, `^^^` and private helpers only as far public proof needs.
No primes, tail-loop, or seq notation. Grid compares the Node ff-run interpreter against
Python models built from interpreter probes. Repo files were untouched by the evidence run;
scratch copies lived outside the repo.

## Models

- tet(A,B): B = 0 -> 1 regardless A; B > 0 -> A ** tet(A,B-1), right-associated tower.
- pent(A,B): B = 0 -> 1; B > 0 -> tet(A, pent(A,B-1)).
- buckF(m,n): m=0 n+1; m=1 n+2; m=2 2n; m=3 2^n; m=4 tet(2,n); m=5 pent(2,n), inside stated domain M <= 5.
- public ack(M,N): M < 6 -> buckF(M, N+3) - 3; else standard Mathlib Nat.ack(M,N); nonneg domain guard raises outside domain.

## Feasible grid results

All feasible in-domain rows matched the model exactly; zero mismatches wherever the
interpreter returned OK.

- tet A^^B 0..3 x 0..3: 16/16 match, including A=0 row 1,0,1,0 and 3^^3 = 7625597484987.
- tet boundary extras: 8/8 match, including (2,5) 19729 digits exact and (4,3) 155 digits exact.
- pent feasible 0..3 grid: 15 feasible cells match; (3,3) infeasible skipped.
- pent extras: 4/4 match; (2,4) infeasible skipped.
- ack M,N 0..3 x 0..3: 16/16 match.
- ack boundary extras: 8/8 match, including repo test values; ack(4,2) mod 10^60 assertion exact.
- buckF m0..5 n0..3: 24/24 match.
- buckF boundary extras: 6/6 match.
- private helpers __F_4 N=0..5 and __F_5 N=0..3: all match inside annotated domain.
- Totals: 97 grid rows plus 10 helper rows exact match inside feasible public domain; 18 outside-domain OK rows also equal unguarded model exactly, but outside contract claims none.

## Outside-domain exit classes

Each run isolated; hang = timeout kill exit 124 empty stdout; crash = exit 1 error.

- tet negatives: (-1,0) OK 1; (-1,1) OK -1; (-2,1) OK -2; negative-A B>=2 crash RangeError POW; (2,-1) hang 15s; (0,-1) hang 12s.
- pent negatives: B=0/1 OK model; (-1,2),(-2,2) hang 15s; (2,-1) hang 15s; (0,-1) hang 12s.
- pow negatives: 2^(-1) crash RangeError POW; negative base integer powers OK.
- ack outside: negative M<6 fallthrough returned junk values matching unguarded model dispatch exactly, but outside contract; M=6 N=-1 hang (negative N outside domain).
- helper negatives: __F_4 N=-1 hang 25s; __F_5 N=-1 hang 20s.
- infeasible-in-domain resource exits excluded from grids: tet(3,4) crash Maximum BigInt quick; __F_5 4 = pent(2,4) crash; ack(6,0), ack(7,0), ack(6,1) crash Maximum BigInt; larger same resource class not individually probed. Direct full-output runs not executed; modular or feasible-boundary evidence used instead: pent(3,3) skipped; ack(4,2) mod 10^60 assertion executed exact.

## No overclaim

Outside-domain OK rows are recorded, not claimed as contract behavior. Resource-infeasible
in-domain values are outside reasonable compute; grid used feasible boundaries and modular
evidence instead of claiming them.
