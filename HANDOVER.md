# Handover: Diophantine Solver Implementation

> **Created:** 2026-07-22
> **Updated:** 2026-07-23
> **Status:** Tasks 1–6 complete. Sections A–F implemented; **61/61 tests pass** (Pell fundamental solver fixed).
> **Next:** Task 7 — Elliptic solver (Sections G–J still stubs)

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
| `cfpellsolve(D)` | ❌ **DOES NOT EXIST** — must be written |
| `power_mod(base, exp, mod)` | ❌ **DOES NOT EXIST** — use `rem(base^exp, mod)` |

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
| `diophantine_solver.mac` | Target library | **Does not exist yet** |
| `test_diophantine_solver.mac` | Test harness | **Does not exist yet** |

## Next Steps

Execute `docs/superpowers/plans/2026-07-22-diophantine-solver-impl.md` task by task using the **subagent-driven development** skill (`superpowers:subagent-driven-development`).

### Task Summary

1. **Library skeleton + utilities** — `%is_perfect_square`, `%extended_gcd`, `%legendre`, `%get_divisors`, `%issquare_mod_n`
2. **Coefficient extraction** — `%extract_coeffs(eqn)` with auto-variable detection
3. **Classification** — `classify_form(eqn)` by discriminant
4. **Local solubility** — `test_solubility(eqn)` at primes 2–31
5. **Linear + XY-only solvers** — extended GCD + divisor enumeration
6. **Pell fundamental solver** — `%pell_fundamental(D)` via continued fractions
7. **Elliptic solver** — algebraic discriminant-bounded enumeration
8. **Parabolic solver** — perfect-square factorization
9. **Hyperbolic homogeneous** — factorization + generalized Pell
10. **Hyperbolic general** — Alpertron variable transformation + shift
11. **Main entry point** — `solve_diophantine(eqn)` pipeline
12. **Integration tests** — all 10 spec test cases

### Critical Implementation Notes

- **No `power_mod` in Maxima** — use `rem(a^b, m)` instead (works for small exponents as in Legendre symbol)
- **No `cfpellsolve`** — implemented manually via `cf(sqrt(D))` + convergent testing
- **Automorph computation** — `%find_integer_automorph` needs a bounded search to find integer `(r, s_a)` satisfying `r² + b·r·s_a + a·c·s_a² = 1`. The plan's inline code has extensive reasoning about this — follow the implemented approach.
- **`%find_pell_seeds`** uses bounded search for SEEDS only (not final solutions). This is acceptable — the bound is algebraically derived from Lagrange bounds, and recurrence generates all solutions from seeds.
- **Maxima `rem()` with negatives**: `rem(-7, 3)` returns `-1` in Maxima (truncation toward zero). Always normalize: `if r < 0 then r : r + m`.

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
- Commits through Task 5 (linear/XY-only solvers), plus the Pell fundamental fix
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