# Composed-cond census (2026-11-30)

Spike for the checker gap JAIC reported (evidence §24): `fbm_verify`
cannot yet close a word whose branch/`?` flag is computed by a
lib-word call. Question: is `ilog` alone in that shape, or a family?

## Method

`spikes/composed-cond-census.py` (static, top-level dispatch only).
Parses the freshly regenerated prelude with the emitter's own
parser; for each effected word with a top-level `branch` or `?`,
takes the token run before the dispatch quot(s), strips pure
stack shuffles and literals, and classifies the last remaining
token: input flag / primitive-computed / lib-word-computed
(COMPOSED) / REVIEW. Recursion is approximate (name in body or
inside a quot string). Nested dispatch inside a quot is not
covered; parked words have no live `@effect` and are out of scope.

## Result: 15 dispatch words

| verdict | count | words |
|---|---|---|
| primitive-cond | 6 | `__next`, `ilb`, `isqrt`, `nsqrt`, `pushtop`, `sort2` |
| input-flag | 4 | `!`, `_loop`, `choose`, `gcd` |
| COMPOSED | 3 | `abs`, `__pick`, `ilog` |
| REVIEW | 2 | `or_else`, `and_also` |

## Conclusion: the full blocker shape has exactly one member

- `ilog` is the ONLY word combining composed-cond with
  recursion: `dup 10 >= [...] [...] branch`, cond-word `>=`
  (lib word `ge`), recursive, quots present. It is the only red
  word in the new-path run (`new2-prelude.tap`, test 128).
- The other two COMPOSED words are non-recursive and GREEN via
  the new path: `abs` (ok 80, cond-word `negitive?`, `?`
  dispatch) and `__math_sqrt_ffp_1m6zvi0__pick` (ok 104,
  cond-word `<=`). Composed-cond alone does not block.
- Contrasts that narrow the shape: `!` (input-flag +
  recursive, GREEN) and `ilb` (primitive-cond + recursive,
  GREEN). The blocker needs composed-cond AND recursion
  together (plus the eval/branch shape JAIC diagnosed).
- REVIEW words (`or_else`, `and_also`) compute the flag by
  running a quot via `dip` — a different mechanism, and both
  are GREEN (ok 61/62). Census artifact, no action.

So the checker gap is a single-word gap, not a family. Growing
the checker for it unblocks one non-core word (`ilog`, in
`math/log.ffp`, not `core.ff`). That bounds the ROI side of the
estimate; the cost side (minimal checker change) still needs
JAIC's patch to reproduce the stuck goals.
