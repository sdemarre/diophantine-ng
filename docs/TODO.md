# Deferred follow-ups

Open items intentionally deferred during earlier development. Each is a
robustness/performance/coverage/maintainability gap. Preserved here after the
per-plan SDD progress ledger (`.superpowers/sdd/progress.md`) was retired.

> **The "none affect the documented spec cases" caveat that used to open this
> file is no longer true.** Investigating item 6 turned up a wrong-automorph bug
> that inflates the emitted solution-class count on spec case 2 (4 classes where
> 2 exist) and on the regression anchor (6 where 1 exists), plus a forward-only
> limitation in `diophantine_instantiate_recurrence` that reaches only 7 of the
> 11 smallest anchor solutions. Findings, with the measurements behind them, are in
> [`hyperbolic-interesting-details.md`](hyperbolic-interesting-details.md). **Both
> bugs are fixed as of the item 6 resolution below** — spec case 2 and the
> regression anchor now emit the correct 2 and 1 classes respectively — but the
> history stays here since the measurements are what justified the rewrite.

> ⚠️ **The hyperbolic path is still not clean, and item 9 is the one to read
> first.** Items 6, 7 and 8 are resolved, so every documented spec case and the
> regression anchor now emit correct class counts. But **item 9 is open and is a
> correctness defect, not a robustness gap**: non-primitive forms whose
> `automorph_power > 1` can drop an entire solution class, and two known
> equations report `infinite_p = false` for an equation with infinitely many
> solutions — the worst shape a defect can take. It is pre-existing rather than
> introduced (the pre-rewrite code was worse: 9 affected equations against 4
> now), it is unreachable from the spec cases and from the 576-equation
> differential sweep, and it is pinned in the suite by
> `test_known_class_loss_item9`, whose assertions deliberately encode the
> known-wrong answers. **Do not read a green suite as "the hyperbolic solver is
> correct".**

## 1. LMM extra-period branch is a stub (correctness for untested inputs)

**Where:** `diophantine_solver.mac:955` (`/* TODO extra-period branch */`),
inside the LMM class-representative enumeration (`diophantine_solver.mac:899`).

**Issue:** the branch that would handle solution classes discovered on an extra
period of the PQA/continued-fraction expansion is unimplemented. If ever
reached, it silently drops a solution class (incomplete class list rather than a
wrong point). It is not reachable for the tested spec cases (1, 2, 8, 10), but
there is no guard proving it is unreachable in general.

**Partially delivered:** the two-period PQa expansion this item calls for is
now a real building block, `%pqa_periods` (`diophantine_solver.mac:900`),
specified in [`lmm-extra-period-design.md`](lmm-extra-period-design.md) and
consumed by `%form_norm1_seeds` in the new Legendre hyperbolic path (see item
6 below). **This stub itself is untouched** — `%pell_classes`'s LMM
enumeration was not switched over to `%pqa_periods`, and the stub at
`diophantine_solver.mac:955` still silently drops a class if ever reached.
`%pell_classes` is now reachable only from the retained differential-oracle
path (`%solve_hyperbolic_old_path`), not from `%solve_hyperbolic`'s dispatch,
so the stub's blast radius shrank, but the branch is exactly as
unimplemented as before.

**Fix:** implement the extra-period class emission, or add an explicit
error/guard if a case falls into this branch so the gap is loud rather than
silent. Full design (doc §7 step 4, two-period PQa, triggering-case
construction, brute-force oracle):
[`lmm-extra-period-design.md`](lmm-extra-period-design.md).

**The old implementation does *not* help here — it has the identical hole.**
`~/src/diophantine-old/dio_lisp_helpers.lisp:184` reaches the same fork and
handles it the same way we do: when `r² − D·s² ≠ m` it multiplies the
representative by the fundamental solution of `x² − D·y² = −1`
(`min-pos-pell-values d -1`), which is precisely our `%pell_neg_unit` branch at
`diophantine_solver.mac:948`. And it wraps that in `(when sols ...)` — so when
the negative Pell equation has no solution, the old code also silently emits
nothing. Both implementations stop at the same place; the extra period still has
to be written from the design doc, not ported.

Worth reusing from the old repo regardless: `$dio_brute_force`
(`dio_lisp_helpers.lisp:103`) is a compiled exhaustive (x,y) search over a box,
which is the oracle the design doc asks for when constructing a triggering case.

## 2. Perfect-square-discriminant hyperbolic: linear terms and `a=0` unsupported

**Where:** `diophantine_solver.mac:1007` (`%hyperbolic_factored`), guards at
lines 1012 and 1016.

**Issue:** the perfect-square-discriminant (linearly factorable) hyperbolic
handler only covers the homogeneous case `d = e = 0`. It raises
`"perfect-square hyperbolic with linear terms not yet supported"` when `d ≠ 0`
or `e ≠ 0`, and `"...with a=0 not yet supported"` when `a = 0`. These currently
error (loudly, by design) rather than solve.

**Fix:** extend the factorization to handle non-zero linear terms (complete the
square / shift variables before factoring) and the `a = 0` layout. Full design
(SFFT identity `(2kU−g)(2kW+g) = 4k²h−g²`, `C=0` degenerate lines, `a=0`
linear-in-`x` reduction): [`perfect-square-linear-design.md`](perfect-square-linear-design.md).

## 3. Single-variable Diophantine equations unsupported (missing feature)

**Where:** `%auto_vars` (`diophantine_solver.mac:152`) hard-errors on anything
but exactly 2 variables.

**Issue:** one-variable equations — linear `d·x + f = 0` and quadratic
`a·x² + d·x + f = 0` — are rejected outright (`solve_diophantine(2*x - 6)` and
`solve_diophantine(x^2 - 5*x + 6)` both error), though they have clean finite
answers.

**Fix:** relax `%auto_vars` to accept 1 or 2 variables and dispatch a
single-variable solver (integer root of a linear/quadratic; divisibility and
perfect-square-discriminant tests; parametric `0 = 0` case). Full design
(detection/dispatch, solver cases, one-element `[v = r]` output shape, tests):
[`single-variable-design.md`](single-variable-design.md).

## 4. Hand-rolled coefficient algebra where Maxima substitution would do (maintainability)

**Where:** pervasive, but the clearest instances are

- `%same_orbit` (`diophantine_solver.mac:1681`) — the backward-walk branch
  hand-computes the inverse of the automorph's 2×2 block (`xx : p[1] - K, yy :
  p[2] - L, p : [S*xx - Q*yy, -R*xx + P*yy]`) instead of calling
  `%invert_recurrence` (`diophantine_solver.mac:1244`), which now exists and
  computes exactly the same inverse for `%canonical_seed`. This instance is
  **removable** — swap the inline formula for a call to `%invert_recurrence`
  — but doing so is out of scope here; `%same_orbit` itself is slated for
  retirement once the differential oracle it serves is spent (see item 6).
- `%extract_coeffs` (`diophantine_solver.mac:161`) — pulls `d` and `e` out with
  `ratcoeff(eqn, v1) - b*v2`, i.e. it corrects for a known `ratcoeff` quirk by
  hand instead of asking Maxima for the coefficient it actually wants.
- `%solve_elliptic` (`diophantine_solver.mac:453`) — for each candidate `x` it
  rebuilds `Δ_y = (b·x+e)² − 4c(a·x²+d·x+f)` from the six coefficients and
  applies the quadratic formula by hand (`y_num1`, `y_num2`, `y_den`), rather
  than substituting `v1 = x_val` into `eqn` and solving the residual quadratic.
- `%hyperbolic_factored` (`diophantine_solver.mac:1007`) — inverts the 2×2 split
  system `2a·x+(b∓k)y = d1,d2` with hand-derived `ynum`/`xnum` numerators and
  divisibility checks, where `linsolve` on the two factor equations gives the
  same answer directly.
- `%parabolic_general` (`diophantine_solver.mac:682`) — hand-normalizes the sign
  of all six coefficients, then applies Cramer's rule to a 2×2 system as
  precomputed numerator triples (`qxA..qyC`) over the determinant `A2`.
- `%hyp_recurrence` (`diophantine_solver.mac:1066`) and `%cf_split`
  (`diophantine_solver.mac:1633`) — peel affine coefficients back out of an
  expression with `ratcoeff` + `subst(vars = 0)` after Maxima had just built it.

**Issue:** the six-coefficient vector is the library's spine, and that is fine
for *classification* (the discriminant genuinely needs `a,b,c`). But several
solvers keep working in coefficient space long after that: they destructure
`[a,b,c,d,e,f]`, re-derive an expression that Maxima could have produced by
substitution, and then invert it with hand-written algebra. Each such site is a
place where an algebraic slip is invisible (nothing cross-checks the rebuilt
form against `eqn`), where degenerate denominators must be guarded manually
(`y_den # 0`, `mod(..., 4*a)`, `A2 # 0`), and where the special-case guards of
items 2 and 3 above proliferate — the `a = 0` and `d,e ≠ 0` gaps exist precisely
because the algebra was inlined for one layout.

The codebase already has the target style in places: `%recover_from_UV`
(`diophantine_solver.mac:1053`) uses `linsolve` to invert the (U,V′) map,
`%hyp_recurrence` uses `linsolve` to fix the recurrence direction rather than
deriving it, `%parabolic_branch_check` (`diophantine_solver.mac:741`) verifies by
substituting into `eqn`, and `diophantine_instantiate_recurrence`
(Section L) explicitly delegates its arithmetic to `subst`.

**Fix:** survey the file for the pattern and convert case by case — the
sites above are a starting list, not a complete one. Prefer `subst` into the
original `eqn` over rebuilding the form, and `linsolve`/`solve` over hand-
inverted linear systems and quadratic formulas. Where coefficients are still
needed, extract them once in a way that does not need manual correction. This
is a behaviour-preserving refactor, so it should be done against the existing
suite (`test_diophantine_solver.mac`) with no expected-output changes; conversions
that *do* change output indicate a latent bug in the hand-rolled version and
should be reported, not absorbed. No design doc yet — the survey is step one.

## 5. Audit the whole file for non-idiomatic Maxima (maintainability)

**Where:** file-wide. Item 4 is one instance of this — the general principle is
broader: **we are sitting on a full computer algebra system, and should not be
hand-rolling what it already does.** Hand-written loops, hand-derived formulas
and hand-inverted algebra should be replaced by the Maxima primitive that does
the same job, unless there is a documented reason not to.

**Issue:** a first pass turns up these beyond the item-5 sites. Every
replacement listed was verified present in the installed Maxima (5.49, share
tree 5.46) — no package load required unless noted:

| Site | Currently | Idiomatic |
|---|---|---|
| `_all_divisors:74` | trial-division `while i*i <= absn` loop, then a second loop to build negatives | `listify(divisors(n))` (returns positive divisors of `abs(n)`; the ± pass still needs writing). Compare `square-divisors` in `~/src/diophantine-old/dio_lisp_helpers.lisp:122`, which builds its divisor set from `ifactors` rather than trial division |
| `%extended_gcd:49` | full Euclid loop with six state variables | `gcdex(a, b)` → `[u, v, g]` with `u·a + v·b = g`. **Use `gcdex`, not `igcdex`** — despite the name, `igcdex` is *not* builtin (it lives in `share/algebra/gcdex.mac` and needs `load("gcdex")`); `gcdex` needs no load and returns the same triple. `%crt_pair:797` already uses it |
| `%integer_sqrt:46` | `floor(sqrt(n))` — goes through a float for large `n` | `isqrt(n)`, exact integer square root; `inrt(n, k)` for higher roots |
| `%is_perfect_square:38` | sqrt-and-compare | `isqrt(n)^2 = n` |
| `%legendre:96` | manual Euler-criterion computation | `jacobi(a, p)` |
| `%expr_symbols:130` | walks the expression and dedupes by hand | `listofvars(expr)` |
| `%mat_all_integer:1043` | nested `for r/for c` over a 3×3 | `every(integerp, flatten(args(Mx)))` |
| `%quadratic_int_roots:563` | quadratic formula by hand (`num`/`den`, divisibility checks) | `solve(...)` + `integerp` filter |
| `%solve_elliptic:489` | `ceiling(min(float(root1), float(root2))) - 1`, widened by ±1 to absorb float rounding | keep the surds exact and let `ceiling`/`floor` work on the algebraic value — no widening, no rounding guard |
| `%issquare_mod_n:107` | scans every residue mod `n` | `%sqrt_mod(a, n) # []` — `%sqrt_mod` is now sub-linear (see [`modular-sqrt-design.md`](modular-sqrt-design.md)). Note `zn_nth_root` is **not** a valid replacement here: it is only correct for units, and this is called with non-units |
| loop at `242` | scans every residue mod `n` | same — route through `%sqrt_mod` rather than `zn_nth_root` |

**Explicitly out of scope: the continued-fraction machinery.** `%pqa:842` and
`%pell_classes:899` are *not* candidates. Maxima's `cf`/`cfdisrep`/`cfexpand`
were found inadequate for this library's needs and were deliberately replaced by
PQa and LMM; that is a settled decision, not an un-idiomatic leftover. Do not
reintroduce `cf` here. The "use the primitive" rule in this item applies where
the primitive is actually adequate — this is the documented exception.

Two caveats found while checking:

- `divisors(-60)` returns the *positive* divisors, so `_all_divisors`'s sign
  handling is still ours to write.
- **`return` inside a `for` inside a `block` exits only the loop, not the
  block.** A `return` that silently falls through to the rest of the block is a
  quiet wrong-answer bug, not an error. All four alternatives were tested against
  the installed Maxima (5.49); results:

  | mechanism | escapes `for`/`while`? | notes |
  |---|---|---|
  | `return(v)` | **no** | value becomes the loop's value, block continues |
  | `go(tag)` | **no** | errors with `do loop: 'go' not within 'block'`. Usable only for a jump with no loop in between, or *as* a loop (backward jump) — **not** an escape hatch |
  | `for … unless flag` / `for … while flag` | **yes**, that loop | `while`/`unless` are `do`-clauses combinable with `for …  in` and `for … thru`; needs one clause per nesting level |
  | `catch` / `throw` | **yes**, any depth | crosses function boundaries; independent of `error`/`errcatch` (a `catch` does *not* intercept `error`); a bare `throw` is a loud error |

  **A bare flag does not stop the loop — it only suppresses further effect.**
  Measured on a first-hit search over 8 elements hitting at the 3rd: plain flag
  runs **8** iterations, `unless flag` runs **3**. That makes the `%issquare_mod_n`
  row above worse than stated — it scans every residue even after the answer is
  known. `%issquare_mod_n:107`, `%local_test_p:230` and `%pell_classes:940` are
  each fixed by adding `unless found` to the loop header: **one line per site, no
  restructuring.** `%sqrt_mod:816`'s `dead` flag is the same pattern but harmless
  (few prime powers).

- **`prederror` defaults to `false`**, so a non-boolean predicate proceeds
  silently instead of erroring. Keep guards on `integerp`/`is()` rather than bare
  comparisons that could go symbolic.

**Fix:** go over the file case by case and replace hand-computation with the
Maxima primitive. Same discipline as item 4: behaviour-preserving, run against
`test_diophantine_solver.mac`, and any conversion that changes output means the
hand-rolled version had a latent bug — report it rather than silently adopting
the new answer. `%integer_sqrt` and the `%solve_elliptic` float widening are the
two where the current code is not just verbose but genuinely less correct than
the primitive, so they are the natural place to start.

## 6. Hyperbolic orbit walk blows up when the fundamental unit is large (performance) — RESOLVED

**Resolved** by the Legendre transform + modular-quadratic-class rewrite
(`docs/superpowers/specs/2026-07-25-hyperbolic-legendre-congruence-design.md`,
implemented per `docs/superpowers/plans/2026-07-25-hyperbolic-legendre-impl.md`).
`%solve_hyperbolic` now dispatches to `%solve_hyperbolic_legendre`
(`diophantine_solver.mac:1385`), which is exactly the "stronger of the two
available fixes" described below: it replaces the O(m) orbit walk with the
congruence solve `%form_class_roots` sketches, testing integrality once per
candidate seed instead of once per orbit step. The 149-case
(`5x²−13xy+y²−4x−4y−15`) now completes **well under the suite's 2 s budget**
(`test_hyperbolic_differential`, `test_diophantine_solver.mac:1786`), against
the old path's 6.5-minute non-completion. The old orbit-walk path is retained,
unreachable from the dispatcher, as `%solve_hyperbolic_old_path` — the
differential oracle (`test_hyperbolic_differential`) that proves the new
path drops no solution the old one found. Retiring that old path (and the
helpers it alone still uses — `%reduce_to_pell`, `%recover_from_UV`,
`%same_orbit`, `%pell_solve`, `%pell_classes`, `%hyp_recurrence`,
`%mat_all_integer`) is an explicit follow-up, not done here.

**Where (original bug):** the orbit walk in `%solve_hyperbolic` (`diophantine_solver.mac:1157`,
the `while done = false and g <= m + 2` loop), and `%recover_from_UV`
(`diophantine_solver.mac:1053`) called once per step.

**Reported case:** `y² − 13xy − 4y + 5x² − 4x − 15`.

| | time |
|---|---|
| this solver | **did not finish** (killed at 6.5 min) |
| `~/src/diophantine-old` (`diophantine_solve`) | **0.29 s** |

The old solver returns a parametric closed form in `%n`, leaving the unit power
`(25801741449 + 2113761020·√149)^(2n)` **unexpanded**. That is the whole
difference: it never evaluates the orbit numerically.

**Issue — it is not the Pell machinery.** Coefficients are
`[a,b,c,d,e,f] = [5,−13,1,−4,−4,−15]`, `D = 149`, and the reduced Pell equation
is `U² − 149·V² = −154480`. A single `%pell_classes(149, -154480)` call takes
**0.023 s** and returns 12 classes, so class enumeration is fine. The cost is
downstream, and it is a bignum blowup:

- `D = 149` has a large fundamental unit, `(u₁, v₁) = (25801741449, 2113761020)`.
- `m = |2D·4a| / gcd(2D, 4a) = 2980`, so the walk runs up to **2982 steps** per
  class per sign — 12 classes × 2 signs = **24 walks**.
- Each step does `U := u₁U + D·v₁V`, multiplying magnitude by ~5·10¹⁰, i.e.
  **~10.7 decimal digits per step**. Measured: `U` has 2143 digits after 200
  steps; extrapolated to step 2982 it has **~31,945 digits**.
- `%recover_from_UV` — which calls `linsolve` — runs on those numbers at *every*
  step of *every* walk.

So the work is ~24 × 2982 symbolic solves on integers averaging tens of
thousands of digits. The loop bound itself is correct (the comment's periodicity
argument holds); what is wrong is carrying full-precision `U, V` through it.

**Also: `%pell_classes` is recomputed.** Tracing shows `%pell_classes(149,
-154480)` called at least 6 times with identical arguments during one solve.
Cheap here (0.023 s) but pure waste, and it suggests the caller re-enters a
phase it should have cached.

**Fix (direction, not yet designed):** integrality of the lift depends only on
`(U, V) mod m` — that is the loop's own stated invariant. So walk the *reduced*
state `[mod(U,m), mod(V,m)]` to find which step indices `g` yield an integral
lift, and reconstruct full-precision `U, V` only for the seed actually emitted
(one per class, not one per step). That keeps every intermediate bounded by `m`
and drops `%recover_from_UV` from ~2982 calls per walk to ~1. Memoize
`%pell_classes` while there.

> **This is the weaker of the two available fixes.** It bounds the arithmetic but
> keeps the O(m) scan. Alpertron eliminates the scan entirely: the Legendre
> transform `Dx = X+α, Dy = Y+β` turns the divisibility condition into a modulus,
> and the classes become the roots of `a·T² + b·T + c ≡ 0 (mod n)` — a congruence
> solve, which `%sqrt_mod` already does sub-linearly. Integrality is then tested
> once per candidate seed (8 times for this equation) instead of once per orbit
> step (24 × 2982). Worked numbers for this equation, and the reason the two
> fixes are not independent, are in
> [`hyperbolic-interesting-details.md`](hyperbolic-interesting-details.md) §8.
>
> Note also that the large unit quoted above is itself partly self-inflicted:
> `(25801741449, 2113761020)` is the **cube** of the true form automorph
> `(3723, 305)/2`, so the measured ~10.7 digits/step should be ~3.6 (§3–§4 there).

Worth checking whether the old solver's fully-symbolic strategy — return
`(u₁ + v₁√D)^n` unexpanded and let `diophantine_instantiate_recurrence` expand
on demand — is the better shape overall, since Section L already exists to
instantiate closed forms.

**Test to add:** this equation with a wall-clock budget, plus a small-unit
hyperbolic to pin that the reduction did not change results. Note the suite has
no large-fundamental-unit case today, which is why this never showed up.

## 7. Wrong automorph inflates the class count; Section L cannot walk backward — RESOLVED

**Resolved** by the Legendre/congruence rewrite. All three numbered bugs below
are fixed, and the statement of them is kept because the measurements are what
justified the rewrite:

1. The automorph now comes from `%pell_unit_4` (`t² − Du² = 4`) via
   `%form_automorph`, not from `_pell_fundamental`'s `=1` unit. Spec case 2 emits
   2 classes and the regression anchor 1, both correct.
2. The squaring response to a non-integral shift is gone: `%form_automorph` walks
   the `(r,s)` → `(−r,−s)` → next-power ladder and returns the rung index as
   `automorph_power`. Spec case 10 (`D=28`) still needs rung 2 and is pinned as
   the guard proving the ladder cannot be short-circuited.
3. `diophantine_instantiate_recurrence` walks backward as well as forward and
   reaches all 11 of the anchor's smallest solutions from one canonical
   orbit-minimal seed.

⚠️ **This does not mean the class contract is clean in general.** Two further
instances of the same "walks a proper subgroup" defect class surfaced after this
item was written: **item 8** (non-primitive forms took the automorph from `D`
rather than `D/gcd(a,b,c)²`) — now resolved — and **item 9**, which is **still
open** and can drop an entire class. Read item 9 before trusting a class count on
a non-primitive form.

**Where:** `_pell_fundamental` (`diophantine_solver.mac:394`) and the
integrality k-loop in `%hyp_recurrence` (`diophantine_solver.mac:1066`);
`diophantine_instantiate_recurrence` (Section L).

**Issue (two bugs, both measured):**

1. The recurrence is built from the Pell unit of `t² − Du² = 1`, but the form
   automorph is the fundamental solution of `r² + b·r·s + a·c·s² = 1`
   (⟺ `t² − Du² = 4`). The `=1` unit is a **power** of it — ×2, ×3 or, combined
   with the k-loop squaring below, ×6 — so the solver walks a proper subgroup and
   emits that many redundant classes. Spec case 2 reports 4 classes where 2
   exist; the regression anchor reports 6 where 1 exists.
2. The k-loop responds to a non-integral affine shift by **squaring** the map.
   Alpertron's documented ladder is `(r,s)` → `(−r,−s)` → second automorph;
   negating is free and usually sufficient. Squaring from an already-inflated
   base is where the anchor's ×6 comes from.
3. `diophantine_instantiate_recurrence` is forward-only, but seeds sit
   *mid*-orbit and orbits are bi-infinite, so it reaches only 7 of the anchor's
   11 smallest solutions. (`diophantine_instantiate_closed_form` does support
   `n<0` and reaches all 11, but it needs `solve_rec` and returns radicals.)
   **Collapsing to minimal seeds narrows the recurrence path to 6 of 11**, since
   today's redundant seeds accidentally buy backward coverage — so negative-index
   support belongs with fixes 1 and 2, not after them.

Do not assume shift-integrality always permits the fundamental automorph: spec
case 10 (`D=28`) genuinely requires the second automorph, and that case is the
proof the ladder cannot be short-circuited.

**Fix:** derive the automorph from `t² − Du² = 4` (reachable via `%pqa(1,2,D)`
for odd `D`, squaring a norm-`−4` hit; `2×` the `=1` unit otherwise), walk the
sign/power ladder for shift integrality, emit one canonical minimal seed per
orbit, and add negative-index support to Section L. Full measurements, the
overshoot table by `D`, the §6.4 shift formula verified against Alpertron's
published output, and the affected-spec-case table:
[`hyperbolic-interesting-details.md`](hyperbolic-interesting-details.md).

## Related (already documented separately)

- **Verified findings on seeds, recurrences and orbits** — measurements behind
  items 6 and 7, including why Alpertron's "two recurrences" are one recurrence
  and its inverse:
  [`hyperbolic-interesting-details.md`](hyperbolic-interesting-details.md).
- **Bare-symbol `assoc`-key dynamic-scope hazard** in `%solve_hyperbolic` /
  `%solve_diophantine_full` — see
  [`bare-symbol-assoc-key-cleanup.md`](bare-symbol-assoc-key-cleanup.md). The
  newer Section L instantiation functions were checked against this pattern and
  are safe.

## 8. Non-primitive forms get a power of the automorph, inflating the class count — RESOLVED

**Resolved** by moving the automorph's unit and matrix to the **primitive** form
while leaving the affine shift on the **original** coefficients
(`%form_automorph`, `diophantine_solver.mac:1351`; the coefficient half of the
content reduction now runs before stage 5 in `%solve_hyperbolic_legendre`).
The three pieces come apart as follows, and getting them apart is the whole fix:

- **Matrix and unit → primitive.** `%form_automorph` computes
  `cg = gcd(a,b,c)`, `(fa,fb,fc) = (a,b,c)/cg`, `fD = D/cg²` itself and builds
  `P=r, Q=−fc·s, R=fa·s, S=r+fb·s` from `r=(t−fb·u)/2, s=u` with
  `t²−fD·u²=4`.
- **Shift → original.** The shift is `(I−M)·x₀` with `x₀ = −A⁻¹(d,e)` the
  ORIGINAL conic's centre, so `A = [[2a,b],[b,2c]]` must be the original.
  Because `%form_shift` rebuilds `M`'s entries from the `a,b,c` it is passed, it
  must be handed the **original-parametrisation** pair `(r, s/cg)` — not `(r,s)`.
  That `s/cg` is half-integral for `cg > 1` and that is harmless: only `K` and
  `L` are integrality-tested, and `−c·(s/cg) = −fc·s`, `a·(s/cg) = fa·s`,
  `r+b·(s/cg) = r+fb·s` are all integers, so the matrix is integral either way.
- **`automorph = [r,s]` → primitive**, and `automorph_power` now counts powers
  of the form's true fundamental automorph. Reading `s` back off the matrix
  therefore divides by `fa`, not `a`.

`kbound` is now multiplied by the subgroup index `[⟨ε_fD⟩:⟨ε_D⟩]`, so
`%automorph_kbound = 4` keeps the ε_D scale its 88,040-tuple measurement was
taken on. This is not cosmetic: refining the ladder to ε_fD rungs against a flat
`kbound = 4` **exhausts** on 220 of 2,376 non-primitive tuples over
`|a|,|b|,|c| ≤ 8` — a loud error where the buggy code returned an over-large but
usable automorph. The index is measured at ≤ 1.5·cg over 10,740 (cg ≤ 24,
primitive form) pairs; `cg = 1` forces index 1, so primitive forms are
bit-for-bit unchanged, including
`%form_automorph(1,0,-7,3,-2,28,4)`'s `automorph_power = 2`.

**Measured effect.** `−2x²−2xy+2y²+2 = 0`: 6 classes → **2**;
`−4x²−4xy+2y²−2 = 0`: 4 → **2**; `−2x²−2xy+2y²+2x−2y−4 = 0` (non-primitive
*with* `d,e ≠ 0`): 6 → **2**. Across the sweep grid's 48 non-primitive
equations, the four that emitted orbit-duplicates now emit the right count and
every other equation's matrix, shift and seeds are byte-identical — only
`automorph_power`'s label changes, from ε_D rungs to ε_fD rungs.

**Bonus: it also recovered lost solutions.** Over a 3,480-equation scan
(`|a|,|c| ≤ 6`, `|b| ≤ 6`, five `(d,e,f)` triples, box 120) the number of
equations losing a brute-force point fell from **9 to 4**, all of them
non-primitive, and the post-fix lossy set is a strict subset of the pre-fix one.
The residual 4 are a *different* defect — see item 9.

**Test:** `test_legendre_non_primitive` (`test_diophantine_solver.mac:1806`).
Its load-bearing assertion is a **minimality** check, not distinctness:
distinctness under the emitted `Pm` passes even on the buggy code, because the
class list is built by canonicalising under `Pm` and deduping, so a too-large
`Pm` makes over-split classes look distinct by construction. The minimality check
enumerates every integral affine automorph independently with
`%tst_affine_automorphs` — scanning `s` and testing `fD·s²+4` for squareness
rather than walking powers of a unit, which is exactly what makes it see the
rungs the buggy ladder skipped — and asserts the emitted `|s|` is the least one,
plus that the emitted `(Pm,sh)` pair is reproduced by a from-scratch solve of
`A·k = (M⁻ᵀ−I)(d,e)`. On the pre-fix library the suite reports **435 passed, 9
failed**; after, **444 passed, 0 failed**.

The rest of this entry is the original report, kept for the derivation.

### Original report

`%solve_hyperbolic_legendre` divides the homogenized form through by its content
`cg = gcd(a,b,c)` (added to fix the `%form_unimodular_sub` exhaustion error), but
still takes the automorph from `%pell_unit_4(D)` rather than
`%pell_unit_4(D/cg²)`.

Scaling a form does not change its automorphism group, but it does change the
group's *parametrisation*: the matrix built from `(t,u)` with `t²−Du²=4` equals
the one built from `(t, cg·u)` with `t²−(D/cg²)u'²=4`. So anchoring on the
original `D` reaches only the elements whose `u'` is divisible by `cg`. Whenever
the fundamental solution of `t²−(D/cg²)u²=4` has `cg ∤ u`, the emitted recurrence
is a proper **power** of the form's fundamental automorph.

That is exactly item 7's defect — walking a proper subgroup and emitting
redundant classes — recurring for non-primitive forms. It is also the **fourth**
occurrence in this codebase of the same `D`-versus-scaled-`D` slip (after
`alpertron-methods.md` §8's `C = −D/4`, `%pell_unit_4`'s `D ≡ 0 mod 4` branch,
and the `t²−Du²=1`-vs-`=4` unit itself). Treat it as this project's signature
failure mode.

### Reproducer

`−2x² − 2xy + 2y² + 2 = 0` (`cg = 2`, `D = 20`, `D/cg² = 5`) emitted **6 classes**
where 2 suffice:

```
%pell_unit_4(20) = [18,4]   ->  emitted Pm = [[13,-8],[-8,5]]
%pell_unit_4(5)  = [3,1]    ->  M' = [[2,-1],[-1,1]],  M'^3 = Pm
```

(The index is 3, not 2: `(18,4)` in the original parametrisation is `(18,8)` in
the primitive one, and `ε₅ = (3,1)` cubes to `(18,8)` — `ε₅² = (7,3)` has odd
`u'`, so it is not reachable from `D = 20`.)

`M'` is an integral automorph of the form, and it collapses four of the six
emitted seeds: `[1,1]→[1,0]`, `[-1,-1]→[-1,0]`, `[1,0]→[2,-1]`, `[-1,0]→[-2,1]`.
`−4x² − 4xy + 2y² − 2 = 0` emitted 4 classes where 2 suffice (index 2, the same
way).

Measured over the 576-equation sweep grid: of the 48 non-primitive equations,
**24** admit a strictly smaller integral affine automorph and **4** demonstrably
emit orbit-duplicate classes.

### Why no test catches it

No solutions are lost — a subgroup over-classes, it never under-covers — so
`test_hyperbolic_sweep` (which asserts brute-force coverage) stays green. The
`legendre classes are pairwise orbit-distinct` check tests each class against its
*own* emitted `Pm`, which is precisely the too-large matrix, and all five of its
equations are primitive anyway.

This is the same blind spot item 7 records: **a count assertion cannot tell
correct from consistently wrong.**

### Fix direction

Base the ladder on `%pell_unit_4(D/cg²)` with the primitive form's matrix
parametrisation, keeping `%form_shift` on the original `a,b,c,d,e` (the shift
derivation `t = A⁻¹(M⁻ᵀ−I)L` genuinely needs the original `A`). Decide what the
emitted `automorph = [r,s]` should report: the true generator has `s = u'/cg`,
half-integral in the original coordinates, so it should report the primitive
form's `(r',s')` — the *matrix* stays integral either way.

Add a regression test asserting pairwise orbit-distinctness for a non-primitive
equation such as `[-2,-2,2,0,0,2]`. Until this lands, `alpertron-methods.md` §8's
"This is FIXED" and `_pell_fundamental`'s header are true only for primitive
forms.

*(Retrospect on the fix direction above: "asserting pairwise orbit-distinctness"
was the wrong test to reach for — it passes on the buggy code. See the RESOLVED
note at the top of this item. Since the fix landed,
`alpertron-methods.md` §8's "This is FIXED" and `_pell_fundamental`'s header hold
for non-primitive forms too.)*

## 9. Non-primitive forms with `automorph_power > 1` can lose a whole class

**Status: open. Verified, with four reproducers and a one-line experiment that
identifies the cause. Pre-existing — NOT introduced by item 8's fix, which in
fact cut the number of affected equations from 9 to 4.**

**Where:** `%form_norm1_seeds` (`diophantine_solver.mac:1196`), the
`%pqa_periods(…, D, 2)` scan depth, interacting with the lift gate in
`%solve_hyperbolic_legendre`.

**Issue.** For each class of the homogeneous form, `%form_norm1_seeds` returns
*whichever* representatives two PQa periods happen to reach. The lift gate then
keeps the ones satisfying `X ≡ α`, `Y ≡ β (mod sc)`. That is sound only when the
lift congruence is invariant along the class's automorph orbit — which holds
exactly when `automorph_power = 1`, because the ladder's power `k` is precisely
the least power whose affine shift is integral, i.e. the least power that
preserves the lifted lattice. When `k > 1` the class's orbit splits into `k`
sub-orbits and only some of them satisfy the congruence, so if the returned
representatives all land in the wrong sub-orbits the entire class is dropped.
No error is raised; the solver simply reports fewer classes, or `infinite_p =
false, solutions = []` for an equation that has infinitely many solutions.

### Reproducers

Over a 3,480-equation scan (`|a|,|c| ≤ 6`, `|b| ≤ 6`, `(d,e,f)` in
`{(2,−2,−4), (2,−2,−2), (1,1,0), (1,−2,−3), (0,0,−1)}`, box 120), exactly four
equations lose a brute-force point, all non-primitive and all with `k > 1`:

| equation | `cg` | `k` | classes | lost points |
|---|---|---|---|---|
| `[-6,-6,6,2,-2,-4]` | 6 | 4 | 1 (should be 2) | `[-19,12] [0,1] [16,26]` |
| `[-4,4,4,1,-2,-3]`  | 4 | 6 | 1 (should be 2) | `[-51,83] [1,1]` |
| `[-3,-6,6,1,1,0]`   | 3 | 6 | **0** — claims `infinite_p = false` | `[0,0]` |
| `[3,6,-6,1,1,0]`    | 3 | 6 | **0** — claims `infinite_p = false` | `[0,0]` |

The last two are the worst shape of this defect: a soluble equation reported
insoluble.

### Diagnosis, confirmed experimentally

Changing the single literal `2` to `8` in `%form_norm1_seeds`'s
`%pqa_periods(expansion[1], expansion[2], D, 2)` makes **all four** emit the
right class count and lose nothing. That is the proof that the defect is seed
*enumeration depth*, not the automorph, the content reduction, or the lift.

### Why the suite does not catch it

None of the four reproducers is in the 576-equation grid `test_hyperbolic_sweep`
sweeps at all. That grid holds `|a|,|c| ≤ 3` and `|b| ≤ 3`; the four reproducers
need `|a| = 6` (`[-6,-6,6,2,-2,-4]`), `|b| = 4` (`[-4,4,4,1,-2,-3]`), or
`|b| = 6` (both `[±3,±6,∓6,1,1,0]` cases) — each one is outside the grid on at
least one coefficient. So the sweep's greenness is not evidence about this
defect in either direction; the grid simply never generates these equations.

**The earlier claim in this section — that the grid "contains no non-primitive
equation reaching `k > 1`" — was checked directly and is false.** Of the grid's
48 non-primitive equations, **17 have `automorph_power > 1`**: six with
`cg = 3, k = 4` (`[-3,-3,3,1,1,0]`, `[-3,-3,3,-2,1,1]`, `[-3,3,3,1,1,0]`,
`[3,-3,-3,1,1,0]`, `[3,-3,-3,1,-2,-3]`, `[3,3,-3,1,1,0]`) and ten with
`cg = 2, k = 3` (the `[±2,±2,∓2,·,·,·]` rows across the `(d,e,f)` triples).
**All 17 pass** — the sweep loses no point and reports no error on any of them.
So "content > 1 AND `k > 1` AND `d` or `e ≠ 0`" is **not** the discriminating
condition for this defect: whether a class actually gets dropped depends on
which sub-orbit the `%pqa_periods` representatives land in relative to the
congruence-invariant subgroup, a property this analysis does not characterise.
The only thing established is the negative fact above — the four known
reproducers are simply absent from the grid, which is why the grid's
greenness says nothing either way about this defect.

### Fix direction

Deepening the PQa scan to 8 periods is a *symptom* fix with an unknown
sufficient depth — do not ship it as the answer. The structural fix is to make
the candidate set closed under the primitive form's automorph before the lift
gate runs: for each class representative, also push `M₀^j · rep` for
`j = 1 … k−1` (with `M₀` the fundamental matrix automorph and `k` the ladder
power), so every sub-orbit of the congruence-invariant subgroup gets a candidate.
That is `k−1` extra 2×2 multiplies per representative and bounded by
construction, unlike a period count.

**Tests added:** the four equations above are pinned as a characterization test,
`test_known_class_loss_item9` (`test_diophantine_solver.mac`) — it asserts the
*current, known-wrong* class count / `infinite_p` / lost-point values, with a
comment stating what the correct values must become once this item is fixed.
It exists so a change to the affected code path is noticed, not so the defect
looks fixed.

Widening `test_hyperbolic_sweep`'s grid to `|a|,|c| ≤ 4` was previously
recommended here, but that recommendation **omitted `|b|`**: two of the four
reproducers (`[-3,-6,6,1,1,0]` and `[3,6,-6,1,1,0]`) need `|b| = 6`, so they
stay outside *any* grid capped at `|a|,|b|,|c| ≤ 4` — widening does not catch
them regardless of how the cap is written. A grid widened to
`|a|,|b|,|c| ≤ 4` would catch exactly **one** of the four
(`[-4,4,4,1,-2,-3]`, whose `(d,e,f) = (1,-2,-3)` is already one of the sweep's
six triples), at the cost of a larger sweep on every future run. The four
literal reproducers pinned above cover all four for free, so that is the
better instrument for this specific defect; grid widening is not recommended
as a substitute.
