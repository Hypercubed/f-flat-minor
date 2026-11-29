# Tasks

## 1. Countdown hook

- [ ] 1.1 Implement the tdiv-countdown hook in `Fbm/Prover.lean` (mirror `tryNeGuard`: environment scan for caller countdown lemmas, atomic apply + closer suffix, fires on countdown guard shape only). Shrink `ilog` to dep-free `fbm_verify`; TAP byte-identical; `ilb` unaffected.
- [ ] 1.2 Park with precise missing-fact name if the hook can't close it after a few attempts (do not expand scope to new induction).

## 2. Regression

- [ ] 2.1 Full suite green (`chomp test:lean` 162/162), `lake build` clean, zero placeholders. Record the hook as thin-generator's dep-deletion predecessor (unblocks cut-(a) retry).
