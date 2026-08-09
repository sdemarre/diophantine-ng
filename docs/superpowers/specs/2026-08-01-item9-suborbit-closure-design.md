# TODO item 9 — sub-orbit closure in the Legendre hyperbolic path

**Status:** design, approved. Implements the fix for `docs/TODO.md` item 9, the
library's last known silent wrong answer.

## 1. The defect

`%solve_hyperbolic_legendre` enumerates candidate seeds of the homogeneous form
`a·X² + b·X·Y + c·Y² = n'`, then keeps the ones whose affine lift
`x = (X+α)/sc, y = (Y+β)/sc` is integral. The candidates come from
`%form_norm1_seeds`, which returns *whichever* representatives a two-period PQa
expansion happens to reach.

Let `M₀` be the fundamental matrix automorph of the **primitive** form and
`k = automorph_power` the ladder rung `%form_automorph` selects — by
construction the least power whose affine shift is integral. The emitted
recurrence matrix is `Pm = ±M₀^k`.

The lift gate is invariant under `⟨Pm⟩`, not under `⟨±M₀⟩`. **Corrected after
implementation:** an earlier draft of this section said `⟨±M₀^k⟩`, which is
wrong — that group contains `−I`, and the gate is not `−I`-invariant, since it
keeps `(X+α)/sc` and `(Y+β)/sc` integral and that survives `[X,Y] → [−X,−Y]`
only when `sc | 2α` and `sc | 2β`, false on all five reproducers
(`[-6,-6,6,2,-2,-4]`: `α = 12, β = 36, sc = 180`). `⟨Pm⟩` has index **`2k`** in
`⟨±M₀⟩`, with transversal `±M₀^j`, `j = 0 … k−1`. So each `⟨±M₀⟩`-orbit of the
homogeneous form splits into `2k` cosets of the gate-invariant subgroup, and
the gate accepts only some of them. When `k = 1` the powers coincide and only
the sign coset remains, which `%form_norm1_seeds` already covers, so nothing can
go wrong. When `k > 1` and the
representatives `%form_norm1_seeds` returns all land in rejected cosets, **the
entire class is dropped** — no error, just a shorter class list, or
`solutions = []` for an equation with infinitely many solutions.

This is *not* about primitivity as such. Item 9 was filed as a non-primitive
defect because `cg > 1` is what makes `k > 1` common, but the mechanism depends
only on `k`.

## 2. The fix

Close the candidate set under `M₀` before the lift gate:

```
raw ← raw ∪ { M₀^j · p : p ∈ raw, j = 1 … k−1 }
```

Each of the `k` **power** cosets of `⟨Pm⟩` in `⟨±M₀⟩` then has a candidate,
whichever one the PQa scan reached. The remaining `k` **sign** cosets are
covered by `%form_norm1_seeds`, which already closes under `[X,Y] → [−X,−Y]`
(its SIGN CLOSURE note) and whose downstream rungs preserve that closure because
each maps seeds linearly.

**Corrected after implementation:** an earlier draft said negation "needs no
separate handling", which reads as though the `j`-walk subsumed it. It does not
— the two halves cover disjoint halves of the transversal and **both are
load-bearing**. Measured with this closure in place and the negation append
removed: 66 of 464 sweep tuples change class count, 37 of them with `k > 1`;
`[3,3,-4,1,1,0]` (`k = 2`) falls from 3 classes to 0. Do not delete the append
as redundant.

The closure is **sound by construction**: `M₀` preserves the form value, so
every added point is a genuine solution of the homogeneous equation, and the
lift gate still decides integrality. It cannot manufacture a wrong answer, only
recover a missed one. It is **bounded by construction**: `k−1` 2×2 integer
multiplies per seed, with `k` a computed quantity — unlike a PQa period count,
which has no known sufficient value.

### Rejected alternative

Deepening the PQa scan from 2 periods to 8 (the one-character change that
first diagnosed the defect) is a symptom fix. The sufficient depth is unknown,
and item 12 measured that deepening multiplies `%form_norm1_seeds`' cost — 11.4
s on `x²−1621y²−900900` — by roughly the depth ratio. See §5 for why that cost
does *not* apply to the closure.

## 3. Changes to `diophantine_solver.mac`

### (a) `%form_automorph` returns `M₀` as a fourth element

It already computes `e4 = %pell_unit_4(fD)` and owns the primitive
parametrisation (`cg`, `fa/fb/fc`, `fD`, `r = (t − fb·u)/2`). Build

```
M₀ = [[r₁, −fc·s₁], [fa·s₁, r₁ + fb·s₁]],  (r₁,s₁) = ((t−fb·u)/2, u) from e4
```

and carry it on both the `throw` and the fall-through return. `M₀` is
**unnegated**, unlike `Pm`, and independent of which rung wins — it is always
the ε_fD¹ matrix.

Recomputing `M₀` at the call site was rejected: it would duplicate exactly the
`D`-versus-`fD` parametrisation logic that item 8 worked to centralise here,
which `docs/TODO.md` §8 calls this project's signature failure mode.

Backward compatible — every consumer reads by index `[1]`/`[2]`/`[3]`:
`%solve_hyperbolic_legendre:1725`, seven sites in `test_diophantine_solver.mac`,
and `scratch/verify_automorph_ladder.mac:60`.

### (b) New helper `%form_coset_closure(pts, M0, k)`

Returns `pts` unchanged when `k = 1`; otherwise `pts` followed by `M₀^j·p` for
each `p ∈ pts` and `j = 1 … k−1`. Accumulate with `cons` + `reverse`, not
`endcons` (item 15's house style — this is a new loop, so it starts correct).
No early exit: every point contributes.

The helper knows nothing of forms, lifts, or PQa — it maps a list of integer
pairs through powers of a matrix. That makes it unit-testable in isolation.

### (c) One call site

In `%solve_hyperbolic_legendre`'s `n ≠ 0` branch, between the `for g in scales`
accumulation loop and the lift gate:

```maxima
raw : %form_coset_closure(raw, M0, kpow),
```

Placement is forced: after the gate the rejected candidates are already
discarded, and before the scale loop there is nothing to close. The `n = 0`
branch is untouched — it has exactly one candidate and a degenerate orbit.

### Scope boundary

This fixes **sub-orbit coverage**, not **class-enumeration depth**. If a
two-period scan ever misses a whole `⟨±M₀⟩`-orbit, the closure cannot recover
it. That is item 1's territory (`docs/lmm-extra-period-design.md`) and stays
open. The code comment must say so, or the next reader will assume the PQa
depth question is settled.

### Docstrings to update

- `%solve_hyperbolic_legendre`'s five-stage list gains a stage 4b.
- `%form_norm1_seeds`'s "Two periods" note gains a pointer: depth 2 is now
  sufficient *for sub-orbits*, with class enumeration still item 1's.
- `%form_automorph`'s header documents the fourth return value and why it is
  unnegated.

## 4. Tests

### Rewrite `test_known_class_loss_item9` → `test_class_coverage_item9`

`test_diophantine_solver.mac:2755`, call site `:3128`. The current name asserts
the opposite of what the block will check. Its header already states the target
values; this follows them.

| equation | assertions |
|---|---|
| `[-6,-6,6,2,-2,-4]` | carries `'classes`, `automorph_power = 4`, **2 classes**, lost brute-force points **`[]`** |
| `[-4,4,4,1,-2,-3]` | carries `'classes`, `automorph_power = 6`, **2 classes**, lost points **`[]`** |
| `[-3,-6,6,1,1,0]` | **live shape** — carries `'classes`, no `'solutions` key — expansion covers `[0,0]` |
| `[3,6,-6,1,1,0]` | same |

Shape, never `infinite_p`. The file-header HOUSE RULE forbids a sub-solver
writing that key; `%answer_infinite_p`'s hyperbolic row derives `true` from the
live shape with no further change.

### New: pin the fifth reproducer

`26x² − 91xy − 26y² − 58x − 59y − 71` (`cg = 13`, `D = 10985`, `k = 13`) as a
**class-count** assertion — 2, not 1 — plus a direct check that both emitted
seeds satisfy the equation exactly. No brute-force oracle is possible: the
second class contains `[4611818748, 1224735049]` and a 21-digit pair. Measured
cost 0.06 s. This case proves the fix reaches a `k` far outside any sweep grid.

### New unit tests

- **`%form_coset_closure`** — `k = 1` is the identity; `k = 3` yields `3×` the
  input length with the expected points; every output point has the same form
  value as its input.
- **`%form_automorph`'s fourth element** — `M₀` has determinant 1 and satisfies
  the automorph identity for the primitive form; `Pm = ±M₀^kpow` across the
  existing seven-equation corpus, including case 10 where `kpow = 2`. This is
  the assertion that catches `M₀` built from the wrong rung or the wrong
  parametrisation.

### Item 21(b), two of four

The `assoc(infinite_p, r) = false` assertions at `:2792` and `:2801` are
**deleted**, not converted: both sit on equations that now return the live
shape, so the shape assertions above are their correct replacement. `:974` and
`:1707` stay open; the TODO must say so rather than marking 21(b) done.

### Bare `assoc` keys on rewritten lines

The block reads `assoc(classes, r)`, `assoc(automorph_power, r)`,
`assoc(solutions, r)` with bare keys while the library constructs them quoted
(`'classes = classes_out`). That is item 18's second half. Quote the keys **on
the lines this change rewrites anyway** — the construction side is already
quoted, so this is a one-sided read fix, not the symmetric hazard item 18 warns
about. Item 18 stays open for every other site, and the TODO must say so.

### Gate

Full suite green, with **no** pre-existing assertion outside the item 9 block
changing value. The baseline is 634 passed / 0 failed; the new total is 634
plus the new assertions, minus the two deleted under 21(b), plus or minus the
item 9 block's own rewrite delta — state the arithmetic explicitly in the
commit rather than quoting a number that has to be reverse-engineered. The
sweep in §5 predicts no other movement, so anything else is a finding to
report, not to absorb.

## 5. Evidence

All measured against this commit, not inferred.

### The five reproducers

| equation | `cg` | `k` | old → new classes |
|---|---|---|---|
| `[-6,-6,6,2,-2,-4]` | 6 | 4 | 1 → **2** |
| `[-4,4,4,1,-2,-3]` | 4 | 6 | 1 → **2** |
| `[-3,-6,6,1,1,0]` | 3 | 6 | 0, `solutions = []` → **1** |
| `[3,6,-6,1,1,0]` | 3 | 6 | 0, `solutions = []` → **1** |
| `26x²−91xy−26y²−58x−59y−71` | 13 | 13 | 1 → **2**, second seed `[4611818748, 1224735049]` |

The fifth recovers precisely the seed `docs/TODO.md` item 9 names.

### The closure does not over-collect

Sweep over `|a|,|b|,|c| ≤ 6` × `(d,e,f) ∈ {(2,−2,−4), (1,1,0), (1,−2,−3),
(0,0,−1)}` — 3,360 hyperbolic tuples, of which **1,002 have `k > 1`** and are
therefore touched:

- **4** change class count — exactly the four known grid reproducers.
- **0** primitive forms change, so spec case 10 (`D = 28`, `k = 2`) is
  bit-for-bit unaffected. Note the closure *runs* on case 10 — it is primitive
  but `k = 2`, and per §1 the mechanism depends only on `k`. "No primitive form
  changes" is a measurement over this sweep, not a structural guarantee, and a
  re-validation must not skip primitive forms on the strength of it.
- **0** newly emitted seeds fail to satisfy their equation.
- **0** errors raised.

### `k` is sufficient, not merely helpful

Running the closure **together with** an 8-period PQa scan — quadrupling the
seed enumeration depth on top of the fix — changes nothing:

- all five reproducers: identical class counts (2, 2, 1, 1, 2);
- 280 sampled `k > 1` tuples (`|a|,|b|,|c| ≤ 5`, two `(d,e,f)` triples):
  **0 class-count differences**.

So the closure is not masking a residual depth problem. The sufficiency of `k`
remains an argument plus this measurement, not a proof; the reasoning is in §1
and the code comment must not overstate it.

### Item 12's predicted regression does not occur

`docs/TODO.md` item 12 warns that item 9's fix "will likely raise the work per
call" and should be done together with a performance measurement. Measured, it
does not — that warning applies to the rejected deeper-PQa fix:

| equation | `k` | old | new |
|---|---|---|---|
| `x²−1621y²−900900` (item 12's hot case) | 1 | 12.2 s | 9.8 s |
| `9y²+42y−425x²+5100x−15226` | 1 | 1.30 s | unchanged |
| `14y²+90xy−82y+3x²−25x−26` | 2 | 0.13 s | unchanged |
| 149-case | 1 | 0.005 s | 0.006 s |
| reproducer 5 | 13 | 0.056 s | 0.062 s |

Every one of item 12's hot inputs has `k = 1`, where the closure is skipped
entirely. **The `12.2 s → 9.8 s` row is run-to-run variance, not a speedup** —
`k = 1` makes the closure a provable no-op on that equation, so it cannot have
bought 2.4 s. The load-bearing rows are the "unchanged" ones. Where `k > 1` the overhead is `k−1` 2×2 integer multiplies per seed.
Item 12 must be corrected to say so; it stays open on its own merits.

### Baseline

`maxima --very-quiet -b test_diophantine_solver.mac` → **634 passed, 0 failed**,
9.1 s.

## 6. Docs to update

- `docs/TODO.md` item 9 → RESOLVED, with §5's measurements.
- The file's opening ⚠️ block, which currently names item 9 as the open silent
  wrong answer to read first.
- Item 12's interaction paragraph, per §5.
- Item 21(b) → half done, naming the two that remain.
- Item 18 → note that the item 9 block's reads are now quoted and the rest is
  still open.
