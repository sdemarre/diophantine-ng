# Design: Clean Solution Output + Verbosity Control

> **Created:** 2026-07-24
> **Status:** Draft for review
> **Depends on:** existing `solve_diophantine` / `classify_form` / `test_solubility`
> (Sections A–K, 212/212 tests) on `master`.

## Motivation

Today `solve_diophantine(eqn)`:
1. **Always prints** a verbose step-by-step trace.
2. Returns a large internal association-list struct (`type`, `discriminant`,
   `coefficients`, `solution_data`, `method`, …) that a caller must destructure
   with `assoc` and understand the per-branch shapes to use.

We want the **default** result to be a clean, directly usable description of the
solution set, with the detailed struct available on demand, and printing off
unless explicitly enabled.

## Goals

- Silent by default; verbose only when a global flag is set.
- Default return value = a clean, self-describing representation of the
  solution set (points / parametric families / recurrence).
- The full internal struct still available via an argument.
- A **public** function that converts the internal struct into the clean form,
  so a caller who already has a detailed result can format it.

## Non-goals

- No change to the solving mathematics (classification, Pell/LMM, elliptic
  bounds, etc.).
- The documented deferred follow-ups (LMM extra-period branch, `u²` shift
  fallback beyond what the code already does, `%sqrt_mod` perf, perfect-square
  Δ with linear terms) stay deferred.

## Decision 1 — Verbosity: global flag

Add a global `diophantine_verbose`, default `false`. Every `print(...)` inside
`solve_diophantine` (and the other public entry points) is gated:

```maxima
diophantine_verbose : false $          /* declared once, top of file */
if diophantine_verbose then print(...) /* every trace line */
```

Users opt in with `diophantine_verbose : true`. `print_solutions(...)` is an
explicit pretty-printer and is **not** gated (calling it always prints).

## Decision 2 — `details` argument + default clean output

`solve_diophantine` gains an optional second argument:

- `solve_diophantine(eqn)` → **clean** output (the new default).
- `solve_diophantine(eqn, true)` → the full internal struct (today's return).

Mechanism: the existing body is renamed to an internal
`%solve_diophantine_full(eqn)` returning the detailed struct. The public
wrapper is:

```maxima
solve_diophantine(eqn, [opt]) := block([full, details],
  details : (length(opt) >= 1 and opt[1] = true),
  full : %solve_diophantine_full(eqn),
  if details then full else solution_set(full)
)$
```

`eqn` normalization (`A = B → A − B`) stays in `%solve_diophantine_full`, so
both paths accept equation form.

*(Open sub-choice, see below: accept positional `true` only, or also
`details=true` keyword style.)*

## Decision 3 — Public transformer `solution_set(result)`

`solution_set(full_result)` takes the detailed struct and returns the clean
form. It is the same function the wrapper calls, exposed publicly. This
satisfies "a user-visible function that transforms the complex output into a
set of expressions."

## The clean output format

`solution_set` returns exactly one of these shapes. A caller distinguishes them
by inspection (empty list / list of `[x=…,y=…]` pairs / a `recurrence=`-tagged
list).

Let the detected variables be `v1, v2` (e.g. `x, y`).

### (a) No solutions → `[]`

Obstruction, or any solver that finds nothing.

### (b) Finite set → list of point equations

```
[ [x = a1, y = b1], [x = a2, y = b2], ... ]
```

Right-hand sides are integer constants. Covers elliptic, xy-only, and
perfect-square-Δ hyperbolic. All solutions are listed (spec requirement).

### (c) Infinite parametric family → list of parametric equations

Closed-form families in **free integer parameters**. Same list-of-`[x=…,y=…]`
shape as (b), but the right-hand sides contain the parameter symbol(s), which is
how a caller tells a family from a point.

- **Linear**, one free parameter `t`:
  ```
  [ [x = x0 + dx*t, y = y0 + dy*t] ]
  ```
- **Parabolic**, quadratic in `t` (one entry per branch; there can be several):
  ```
  [ [x = cx0 + cx1*t + cx2*t^2, y = cy0 + cy1*t + cy2*t^2], ... ]
  ```
- **Whole line** (one variable fixed, other free), free `t`:
  `[ [x = val, y = t] ]` or `[ [x = t, y = val] ]`.
- **Whole plane** (all pairs), two free parameters `t, s`:
  `[ [x = t, y = s] ]`.

Parameter symbols: `t` (and `s` for the second). If a detected variable is
named `t` or `s`, fall back to `t1`/`t2` (or a `gensym`) so the parameter never
collides with a solution variable.

### (d) Infinite recurrence family (genuine hyperbolic) → shared recurrence + seeds

Per the seeds/recurrence analysis (`docs/pell-algorithms-jetir2202033.md` §5.1,
§7; `docs/alpertron-methods.md` §6.2, §6.4; empirically confirmed): **one**
recurrence, shared across all classes; multiplicity lives in the seeds.

```
[ recurrence = [ x[n+1] = P*x[n] + Q*y[n] + K,
                 y[n+1] = R*x[n] + S*y[n] + L ],
  seeds = [ [x = a1, y = b1], [x = a2, y = b2], ... ] ]
```

- Index symbol `n`; subscripted terms use the real variable names (`x[n]`,
  `y[n]`).
- `n ∈ ℤ`: each seed is iterated **forward and backward** to enumerate its
  class. (Open sub-choice: state `n ∈ ℤ` only, vs. also emit the explicit
  inverse recurrence.)
- Homogeneous case has `K = L = 0`; the terms are omitted or shown as `+ 0`
  (implementation detail — prefer omitting zero shift for readability).

**Worked example** (`−3x² + xy + y² + 2x − y + 1 = 0`, our anchor case):

```
[ recurrence = [ x[n+1] =   608761*x[n] -  467280*y[n] -  90360,
                 y[n+1] = -1401840*x[n] + 1076041*y[n] + 208080 ],
  seeds = [ [x=1,y=0], [x=-3,y=-4], [x=-3,y=8],
            [x=37,y=-84], [x=-399,y=920], [x=4357,y=-10032] ] ]
```

## Architecture / units

- `%normalize_eqn` — unchanged.
- `%solve_diophantine_full(eqn)` — the current `solve_diophantine` body
  (detailed struct), with every print gated by `diophantine_verbose`.
- `solution_set(result)` — pure transformer: detailed struct → clean form.
  One clear responsibility, independently testable. Internally it dispatches on
  `assoc(type, result)` / `assoc(infinite_p, result)` and the branch payloads
  (`solutions`, `solution_form`, `solution_data`).
- `solve_diophantine(eqn, [opt])` — thin wrapper (Decision 2).
- `print_solutions(result)` — updated to accept either the clean output or the
  detailed struct, so it keeps working. Still always prints.

## Impact on existing tests

The current `test_solve_diophantine` and `test_full_integration` call
`solve_diophantine(eqn)` and assert on struct fields (`assoc(type, …)`,
`assoc(solution_count, …)`, …). Under the new default those must either:
- switch to `solve_diophantine(eqn, true)` for struct-level assertions, **or**
- assert against the new clean output.

Plan: keep the struct-level integration checks but call them with
`details=true`; add new checks asserting the **clean** output shapes.

## New / notable test cases

1. **Verbosity:** with `diophantine_verbose:false` the solver produces no
   printed trace; with `true` it does. (Assert via output capture or a guard;
   at minimum assert the return value is unaffected by the flag.)
2. **Clean shapes:**
   - empty: `solution_set` of `3x²−17y²−19` (obstruction) → `[]`.
   - finite: `x²+y²−25` → 12 `[x=…,y=…]` pairs; each satisfies the equation.
   - parametric linear: `6x+9y+3` → one `[x=…*t…, y=…*t…]`; sampling integer
     `t` yields valid solutions.
   - recurrence: `x²−2y²−1` → `recurrence=`+`seeds=`; iterating gives valid
     solutions.
3. **Anchor case `−3x² + xy + y² + 2x − y + 1 = 0`** (the "interesting" one):
   - `details=true`: exactly **6** classes, **one** distinct
     `recurrence_matrix` `[[608761,-467280],[-1401840,1076041]]` and **one**
     distinct `shift` `[-90360,208080]` across all classes (regression guard for
     the "single shared recurrence" property).
   - clean output: `recurrence=` + 6 `seeds=`; the 6 seeds match the list above.
   - correctness: every seed and each seed's forward image satisfy
     `F(x,y)=0`.
4. `details=true` returns the same struct as today for a couple of cases
   (back-compat of the detailed path).

## Open sub-choices for review

1. **Backward direction (d):** just document `n ∈ ℤ`, or also include the
   explicit inverse recurrence in the output? *(Recommend: document `n ∈ ℤ`,
   forward form only — YAGNI; the inverse is one matrix inversion.)*
2. **`details` argument form:** positional boolean `solve_diophantine(eqn,true)`
   only, or also accept `details=true` keyword-style? *(Recommend: positional
   boolean; simplest.)*
3. **Zero shift in (d):** omit `+K/+L` when `K=L=0`, or always show them?
   *(Recommend: omit for readability.)*
4. **Function name:** `solution_set` vs. an alternative (`format_solutions`,
   `describe_solutions`). *(Recommend: `solution_set`.)*
