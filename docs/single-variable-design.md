# Design: single-variable Diophantine equations (linear and quadratic)

Status: **IMPLEMENTED** (2026-08-01). Tracked as [`TODO.md`](TODO.md) item 3 —
read that entry for the three places the implementation departs from what is
written below, one of which (the parametric `0 = 0` case) turned out to be
unreachable by construction.

## Motivation

The solver assumes exactly two variables. `%auto_vars`
(`diophantine_solver.mac:152`) hard-errors otherwise:

```
if length(syms) # 2 then error("solve_diophantine: equation must have exactly 2 variables, found: ", syms)
```

So `solve_diophantine(2*x - 6)` and `solve_diophantine(x^2 - 5*x + 6)` both fail
today, even though these are perfectly good one-variable Diophantine problems
with clean answers (`x = 3`; `x ∈ {2, 3}`). This note adds support for the
single-variable **linear** (`d·x + f = 0`) and **quadratic**
(`a·x² + d·x + f = 0`) cases.

## Scope

- One variable, integer-coefficient polynomial of degree ≤ 2.
- Degree 0 (a bare constant, no variable) is out of scope — treat as malformed
  input, keep an error.
- Higher single-variable degrees (cubic+) are out of scope for now.

## Detection and dispatch

Relax `%auto_vars` to accept 1 **or** 2 variables (still error on 0 or ≥3), and
branch at the top of the public entry points before two-variable classification:

- `%solve_diophantine_full(eqn)`: if one variable → `%solve_single_var(eqn)`.
- `classify_form(eqn)`: if one variable → return `["linear-1var", 0]` or
  `["quadratic-1var", Δ]` (Δ = `d² − 4af`), without invoking `%classify_full`.

Add `%extract_coeffs_1var(eqn)` returning `[[a, d, f], v]` for
`a·v² + d·v + f` (via `ratcoeff(eqn, v^2)`, `ratcoeff(eqn, v)` minus nothing —
one variable, so no cross-term correction — and `subst(v = 0, eqn)`).

## Solver: `%solve_single_var`

Let the equation be `a·x² + d·x + f = 0`.

### Linear (`a = 0`)

- `d ≠ 0`: unique rational root `x = −f/d`. Integer iff `d | f`. Return
  `[[v = −f/d]]` if integral, else `[]`.
- `d = 0`, `f = 0`: the equation is `0 = 0` — **every** integer is a solution.
  Return the parametric family `[[v = t]]` (`t` a free parameter from
  `%param_sym('t)` — emitted parameters are allocated, never chosen by name;
  see TODO item 17 and the HOUSE RULE in `diophantine_solver.mac`'s header).
- `d = 0`, `f ≠ 0`: no solution → `[]`.

### Quadratic (`a ≠ 0`)

Compute `Δ = d² − 4·a·f`.

- `Δ < 0`: no real roots → `[]`.
- `Δ` not a perfect square (`not %is_perfect_square(Δ)`): irrational roots, no
  integer solution → `[]`.
- `Δ = k²`: candidate roots `x = (−d + k)/(2a)` and `x = (−d − k)/(2a)`. Each is
  a solution iff `2a` divides the numerator (`integerp`). Return the integer
  roots, **deduplicated** (they coincide when `k = 0`) and sorted ascending →
  0, 1, or 2 points.

Integer roots are guaranteed rational when `Δ` is a perfect square, but not
necessarily integral (e.g. `2x² − 1` has `Δ = 8`, not square → none; `4x² − 1`
has `Δ = 16 = 4²`, roots `±1/4` → none), so the `2a | numerator` test is
essential.

## Output shape

A single-variable point is a **one-element** association list `[v = r]`, and the
result is a list of them — the natural one-variable analogue of the two-variable
`[v1 = a, v2 = b]`:

```
solve_diophantine(x^2 - 5*x + 6)   =>  [[x = 2], [x = 3]]
solve_diophantine(2*x - 6)         =>  [[x = 3]]
solve_diophantine(x^2 + 1)         =>  []
solve_diophantine(0*x)             =>  [[x = t]]      /* all integers, parametric */
```

`solution_set`, `print_solutions`, and (where relevant) `diophantine_verbose`
tracing must accept the one-element point shape. `print_solutions` already
iterates `[v = …]` entries, so a one-element entry prints without special
casing; verify and add a test.

## Testing

Add a `test_single_variable()` function:

- Linear: `2x − 6` → `[[x=3]]`; `2x − 5` → `[]` (non-divisible); `0·x` (`d=f=0`)
  → parametric family (sample the parameter); `x + 0` with `f≠0` handled.
- Quadratic two roots: `x² − 5x + 6` → `[[x=2],[x=3]]`.
- Quadratic one root (double): `x² − 4x + 4` → `[[x=2]]`.
- Quadratic no integer roots: `x² + 1` (`Δ<0`) → `[]`; `x² − 2` (`Δ=8`
  non-square) → `[]`; `4x² − 1` (`Δ` square but roots non-integral) → `[]`.
- `classify_form` on one-variable inputs returns the `*-1var` tags.
- Regression: the full two-variable suite stays green (dispatch only adds a new
  branch; two-variable inputs are untouched).

Oracle for the finite cases: bounded brute-force over `x ∈ [−B, B]`.

## Integration

- `%auto_vars`: accept length 1 or 2; keep the error for 0 or ≥3, with an updated
  message ("1 or 2 variables").
- New helpers: `%extract_coeffs_1var`, `%solve_single_var`.
- Dispatch branches in `%solve_diophantine_full` and `classify_form`.
- Extend `solution_set` / `print_solutions` for the one-element point shape.
- Docs: add a "Single-variable equations" section to `README.md` and two rows to
  the API/behavior notes.

Once landed, remove this file's TODO reference.
