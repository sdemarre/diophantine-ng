# Deferred follow-ups

Open items intentionally deferred during earlier development. None affect the
documented spec cases; each is a robustness/performance/coverage gap for inputs
outside those cases. Preserved here after the per-plan SDD progress ledger
(`.superpowers/sdd/progress.md`) was retired.

## 1. `%sqrt_mod` is an O(n) residue scan (performance)

**Where:** `diophantine_solver.mac:753` (`%sqrt_mod(a, n)`), called from the LMM
representative search at `diophantine_solver.mac:855`.

**Issue:** `%sqrt_mod` finds all `z` in `[0, n-1]` with `z² ≡ a (mod n)` by
scanning every residue. The LMM step calls it with `n` up to `|M|` (a function
of the equation's coefficients), so large-coefficient hyperbolic inputs
(`|M| ~ 1e6` and up) take on the order of ~10 s. Small-coefficient inputs (all
the documented spec cases) are fast.

**Fix:** replace the scan with Tonelli–Shanks per prime power + Hensel lifting +
CRT recombination. This bounds the modular-square-root cost by the factorization
of `n` rather than its magnitude. Full design (contract, per-prime-power cases,
2-adic edges, CRT, testing plan): [`modular-sqrt-design.md`](modular-sqrt-design.md).

## 2. LMM extra-period branch is a stub (correctness for untested inputs)

**Where:** `diophantine_solver.mac:883` (`/* TODO extra-period branch */`),
inside the LMM class-representative enumeration (`diophantine_solver.mac:826`).

**Issue:** the branch that would handle solution classes discovered on an extra
period of the PQA/continued-fraction expansion is unimplemented. If ever
reached, it silently drops a solution class (incomplete class list rather than a
wrong point). It is not reachable for the tested spec cases (1, 2, 8, 10), but
there is no guard proving it is unreachable in general.

**Fix:** implement the extra-period class emission, or add an explicit
error/guard if a case falls into this branch so the gap is loud rather than
silent. Full design (doc §7 step 4, two-period PQa, triggering-case
construction, brute-force oracle):
[`lmm-extra-period-design.md`](lmm-extra-period-design.md).

## 3. Perfect-square-discriminant hyperbolic: linear terms and `a=0` unsupported

**Where:** `diophantine_solver.mac:935` (`%hyperbolic_factored`), guards at
lines 939–944.

**Issue:** the perfect-square-discriminant (linearly factorable) hyperbolic
handler only covers the homogeneous case `d = e = 0`. It raises
`"perfect-square hyperbolic with linear terms not yet supported"` when `d ≠ 0`
or `e ≠ 0`, and `"...with a=0 not yet supported"` when `a = 0`. These currently
error (loudly, by design) rather than solve.

**Fix:** extend the factorization to handle non-zero linear terms (complete the
square / shift variables before factoring) and the `a = 0` layout. Full design
(SFFT identity `(2kU−g)(2kW+g) = 4k²h−g²`, `C=0` degenerate lines, `a=0`
linear-in-`x` reduction): [`perfect-square-linear-design.md`](perfect-square-linear-design.md).

## 4. Single-variable Diophantine equations unsupported (missing feature)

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

## Related (already documented separately)

- **Bare-symbol `assoc`-key dynamic-scope hazard** in `%solve_hyperbolic` /
  `%solve_diophantine_full` — see
  [`bare-symbol-assoc-key-cleanup.md`](bare-symbol-assoc-key-cleanup.md). The
  newer Section L instantiation functions were checked against this pattern and
  are safe.
