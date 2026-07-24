# Handover: Diophantine Solver Implementation

> **Created:** 2026-07-22
> **Updated:** 2026-07-24
> **Status:** **COMPLETE — all 12 tasks done, Sections A–J; 201/201 tests pass.** Section J (Task 11 `solve_diophantine(eqn)` main-entry dispatcher + Task 12 full integration over all 10 spec cases + `print_solutions`) done; final whole-branch review clean (ready-to-merge, all Minor findings fixed). The library is feature-complete: `solve_diophantine(eqn)` classifies, runs the local-solubility test, dispatches to the case solver (linear / xy-only / elliptic / parabolic / hyperbolic), and returns a structured `key = value` result (finite cases list ALL solutions; infinite cases return seeds + recurrence via `solution_data`).
> **Next:** Nothing required — feature-complete. Optional work is the **Deferred follow-ups** below.
>
> **Deferred follow-ups** (documented in `docs/superpowers/plans/2026-07-23-hyperbolic-solver-impl.md` "Deferred (Future Work)"): LMM extra-period branch (silently drops a class if hit — unreachable for spec cases); `%hyperbolic_factored` errors on perfect-square Δ with linear terms and on `a=0`; `%sqrt_mod` is an O(n) residue scan so large-coefficient inputs (|M|~1e6+) are slow (spec cases fast) — fix via Tonelli–Shanks + Hensel + CRT.

---

## Purpose

Build a Maxima library (`diophantine_solver.mac`) that solves binary quadratic Diophantine equations:

```
ax² + bxy + cy² + dx + ey + f = 0
```

**Key user requirements (verbatim):**
- Never use bounds — always use algebraic methods
- For finite solution sets (elliptic): return ALL solutions
- For infinite solution sets (hyperbolic): return recurrence relations with initial solutions
- Main entry: `solve_diophantine(eqn)` — a `.mac` file, interactive loadable library

## Findings

### Existing Codebase (30+ files, NOT to be modified)

The project root contains scattered experimental `.mac` and `.wxm` files with:
- Syntax errors, incomplete implementations, stub functions
- Heavy reliance on brute-force bounded search (user rejected this)
- References to `cfpellsolve()` which **does not exist** in Maxima
- Some correct coefficient extraction, but broken linear term handling
- A workflow doc (`QUADRATIC_DIOPHANTINE_WORKFLOW.md`) and solver description (`MATH_BASED_SOLVER.txt`)

### Maxima Capabilities (verified, Maxima 5.49 on SBCL 2.6.1)

| Available | Status |
|-----------|--------|
| `cf(sqrt(D))` | ✅ Continued fraction expansion of √D |
| `cflength` | ✅ Controls CF term count |
| `cfexpand(cf_list)` | ✅ Expand CF to rational |
| `ratcoeff(expr, var)` | ✅ Extract coefficient of `var` |
| `gcd(a, b)` | ✅ Built-in GCD |
| `ifactors(n)` | ✅ Prime factorization |
| `sqrt(n)` | ✅ Exact for perfect squares |
| `integerp(expr)` | ✅ Integer check |
| `cfpellsolve(D)` | ❌ **DOES NOT EXIST** — written manually (Pell state machine) |
| `power_mod(base, exp, mod)` | ✅ **EXISTS** — used by `%legendre`, verified on 5.49 |
| `mod(a, n)` | ✅ Integer modulo — the library's remainder primitive |
| `rem(a, n)` | ❌ **ERRORS** — `rem` is not integer remainder in this Maxima; use `mod` |

### CF Convergent Behavior (verified)

`cf(sqrt(2))` with `cflength:10` returns `[1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2]`. Convergents are generated manually:
```
p_k = a_k * p_{k-1} + p_{k-2}
q_k = a_k * q_{k-1} + q_{k-2}
```
Testing `p_k² - D·q_k² = 1` at each convergent reliably finds the fundamental Pell solution (verified D=2,3,5,6,7,13,61).

### Coefficient Extraction (verified)

`ratcoeff(eqn, x)` returns `b*y + d` when `eqn = ax²+bxy+cy²+dx+ey+f`. So linear coefficients require:
```maxima
d : ratsimp(ratcoeff(eqn, x) - b * y)
e : ratsimp(ratcoeff(eqn, y) - b * x)
f : ratsimp(subst([x=0, y=0], eqn))
```

### Algorithm Sources (researched and consolidated)

- **[Alpertron](https://www.alpertron.com.ar/METHODS.HTM)** — primary source, complete algorithms for all cases including hyperbolic general solver recurrences (extracted into `docs/alpertron-methods.md`)
- **[Stanford](https://crypto.stanford.edu/pbc/notes/numbertheory/form.html)** — classification, reduction theory, representation
- **[Wikipedia — Pell's Equation](https://en.wikipedia.org/wiki/Pell%27s_equation)** — generalized Pell, Lagrange bounds, class grouping
- **[Wikipedia — Chakravala Method](https://en.wikipedia.org/wiki/Chakravala_method)** — alternative fundamental unit computation

## Files to Know

| File | Purpose | State |
|------|---------|-------|
| `docs/superpowers/specs/2026-07-22-diophantine-solver-design.md` | Design spec | **Complete, approved** |
| `docs/superpowers/plans/2026-07-22-diophantine-solver-impl.md` | 12-task impl plan | **Complete, ready to execute** |
| `diophantine_solver.mac` | Target library | **Sections A–H implemented** (I, J are stubs) |
| `test_diophantine_solver.mac` | Test harness | **101/101 passing** (Sections G, H stubs replaced) |
| `docs/superpowers/plans/2026-07-23-hyperbolic-solver-impl.md` | 8-task hyperbolic (PQa/LMM) plan | **Ready to execute** |
| `docs/alpertron-methods.md` | Alpertron methods reference | Complete |
| `docs/pell-algorithms-jetir2202033.md` | PQa/LMM Pell theory reference | Complete |

## Next Steps

Execute `docs/superpowers/plans/2026-07-22-diophantine-solver-impl.md` task by task using the **subagent-driven development** skill (`superpowers:subagent-driven-development`).

### Task Summary

1. **Library skeleton + utilities** — `%is_perfect_square`, `%extended_gcd`, `%legendre`, `%get_divisors`, `%issquare_mod_n`
2. **Coefficient extraction** — `%extract_coeffs(eqn)` with auto-variable detection
3. **Classification** — `classify_form(eqn)` by discriminant
4. **Local solubility** — `test_solubility(eqn)` at primes 2–31
5. **Linear + XY-only solvers** — extended GCD + divisor enumeration
6. ✅ **Pell fundamental solver** — `_pell_fundamental(D)`, period-detecting CF state machine
7. ✅ **Elliptic solver** — `%solve_elliptic`, exact discriminant bounds, returns ALL solutions
8. ✅ **Parabolic solver** — `%solve_parabolic`, perfect-square substitution, structured parametric output
9. **Hyperbolic** — SUPERSEDED by the standalone 8-task plan `docs/superpowers/plans/2026-07-23-hyperbolic-solver-impl.md` (PQa/LMM reduction to standard Pell; the original Tasks 9–10 grid-search sketch is retired). Do this next, in a separate session.
11. **Main entry point** — `solve_diophantine(eqn)` pipeline (after hyperbolic)
12. **Integration tests** — all 10 spec test cases

### Critical Implementation Notes

- **`power_mod` EXISTS** in Maxima 5.49 — `%legendre` uses it directly (the earlier "does not exist" note was wrong).
- **Use `mod(a, n)`, never `rem(a, n)`** — `rem` errors in this Maxima (not integer remainder). The entire library uses `mod`. `mod(a,n) = 0` is a sign-safe divisibility test.
- **No `cfpellsolve`** — implemented manually as a period-detecting CF state machine (`_pell_fundamental`).
- **No bounded search anywhere** — this replaces the original plan's seed-grid sketch. `docs/alpertron-methods.md` §8 corrects the record: Alpertron uses NO brute-force seed search (the elliptic bound is the exact ellipse extent). The new hyperbolic plan reduces to a standard Pell `U²−D·V²=M` solved by PQa (self-terminating on the CF period) + LMM class enumeration — all finite, no scan of the solution set. Any earlier "bounded search for seeds is acceptable" note is retired.

### 10 Spec Test Cases

| # | Equation | Expected Case |
|---|----------|---------------|
| 1 | `x² - 2y² - 1` | Hyperbolic (classic Pell) |
| 2 | `x² - 3y² - 1` | Hyperbolic |
| 3 | `x² + y² - 25` | Elliptic (12 solutions) |
| 4 | `x² - 4xy + 4y² - 9` | Parabolic |
| 5 | `5xy + 3x + 7y + 1` | XY-only |
| 6 | `6x + 9y + 3` | Linear |
| 7 | `3x² - 17y² - 19` | No solutions (obstruction mod 3) |
| 8 | `x² - 5y² - 4` | Hyperbolic (multi-class) |
| 9 | `2x² + 3xy + 5y² - 7` | Elliptic with cross term |
| 10 | `x² - 7y² + 3x - 2y - 5` | Hyperbolic with linear terms |

## Git State

- Repository initialized at `/home/serge/src/diophantine/.git`
- Branch: `worktree-diophantine-solver` (worktree at `.claude/worktrees/diophantine-solver`)
- Commits through Task 8: Pell fix + rewrite, elliptic solver (`ec944e5`), parabolic solver (`2967b05`, `7475fcc`)
- Progress ledger at `.superpowers/sdd/progress.md` (Tasks 1–8 marked complete)
- One minor open item for final review: `%parabolic_from_linear` `fixed_v1`/`fixed_v2` arms untested (unreachable for the a=b=c=0 layout)
- All existing `.mac`/`.wxm` files committed

### Pell solver fix + rewrite (2026-07-23)

First fixed a control-flow bug: `_pell_fundamental` never returned because
Maxima's `return()` inside a `for … do` loop exits only the loop (and inside a
`block(...)` loop body, only that inner block), never the enclosing function —
so the found convergent was discarded and the function fell through to
`error(...)`.

Then **rewrote** `_pell_fundamental` around the period-detecting complete-quotient
state machine of √D (integer-only, no float `sqrt`, no `cf()`/`cflength`). It
self-terminates: it returns the first convergent with hₖ² - D·kₖ² = 1, guaranteed
within two CF periods, using Qₖ = 1 (period close) as a finite termination guard.
This removes the previous fixed 200/1000 term budget entirely. See
`docs/pell-algorithms-jetir2202033.md` for the underlying theory and the roadmap
for the generalized case `x² - d·y² = N` (PQa + LMM). All 61 tests pass.

> Note: HANDOVER's earlier claim that `power_mod` is absent from Maxima is
> stale — `%legendre` uses it and its tests pass on Maxima 5.49.