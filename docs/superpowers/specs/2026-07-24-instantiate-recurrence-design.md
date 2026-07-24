# Design: instantiate functions for hyperbolic solutions

**Date:** 2026-07-24
**Status:** approved

## Goal

Add two public-facing functions to `diophantine_solver.mac` that turn an
infinite hyperbolic solution into concrete integer points over an index range
`i..j`:

- `diophantine_instantiate_recurrence(rec_sol, n, i, j)` — iterate the
  recurrence + seeds form.
- `diophantine_instantiate_closed_form(cf_sol, n, i, j)` — substitute into the
  explicit closed form.

These complement the existing hyperbolic API: `solve_diophantine` returns the
recurrence + seeds description, `diophantine_closed_form` turns that into
explicit `x(n), y(n)` per seed, and these two new functions materialise actual
numeric solutions from either representation.

## Signatures

```maxima
diophantine_instantiate_recurrence(rec_sol, n, i, j)
diophantine_instantiate_closed_form(cf_sol, n, i, j)
```

- `rec_sol` — the clean `solve_diophantine(eqn)` output for the infinite
  hyperbolic case: `[recurrence = [...], seeds = [...]]`.
- `cf_sol` — the `diophantine_closed_form(...)` output: a list of per-seed
  `[v1 = f(n), v2 = g(n)]`.
- `n` — the index symbol. For the recurrence version it is substituted into the
  recurrence equations (`subst(n = k, rec)`); for the closed-form version it is
  the symbol appearing in `f(n), g(n)` that gets a concrete value.
- `i, j` — inclusive start and end index.

## Output shape (both functions)

One nested sublist **per seed**, each sublist holding the points for indices
`i..j`, in order. Each point is an association `[v1 = a, v2 = b]` using the base
variable symbols (matching the existing clean `solve_diophantine` point form).

```
[ [[x = a_i, y = b_i], ... , [x = a_j, y = b_j]],   /* seed 1, indices i..j */
  [[x = ...,  y = ...],  ... ],                       /* seed 2 */
  ... ]
```

If `i > j`, each seed's sublist is `[]`.

This mirrors `diophantine_closed_form`'s per-seed structure so the two
representations line up index-for-index and seed-for-seed.

## `diophantine_instantiate_recurrence` — subst-driven iteration

The seed is the **index-0** solution. The core insight is to let Maxima's
substitution engine do all arithmetic, rather than extracting coefficients by
hand.

```
rec   : assoc(recurrence, rec_sol)     /* [x[n+1] = 12*y[n]+7*x[n], y[n+1] = 7*y[n]+4*x[n]] */
seeds : assoc(seeds, rec_sol)
v1 : op(lhs(rec[1])),  v2 : op(lhs(rec[2]))    /* base vars x, y */
```

For each seed:

1. **Lift the seed to index 0:** `seed0 : subst([v1 = v1[0], v2 = v2[0]], seed)`
   turns `[x = 2, y = 1]` into `[x[0] = 2, y[0] = 1]`. (`subst` rewrites the LHS
   symbol; the numeric RHS is unaffected.)
2. `cur : seed0`. If `0` is in `[i, j]`, collect the point
   `[v1 = rhs(cur[1]), v2 = rhs(cur[2])]`.
3. For `k : 0 thru j - 1`:
   - `rec_k : subst(n = k, rec)` → `[x[k+1] = 12*y[k]+7*x[k], ...]`
   - `cur : subst(cur, rec_k)` → Maxima evaluates to `[x[k+1] = 26, y[k+1] = 15]`
   - if `k+1` is in `[i, j]`, collect `[v1 = rhs(cur[1]), v2 = rhs(cur[2])]`.

Arithmetic is exact integer (integer recurrence coefficients, integer seeds), so
no simplification is required.

### Positive-only guard (this iteration)

Require `0 <= i` and `i <= j`. A negative `i` raises a clear error stating that
backward iteration is not yet supported. Backward iteration (inverting the
fundamental-unit matrix, `det = 1`) is a deferred extension.

## `diophantine_instantiate_closed_form` — substitute the index

`cf_sol` is the list of per-seed `[v1 = f(n), v2 = g(n)]`.

For each seed, for each `k : i thru j`:

```
[ v1 = ratsimp(subst(n = k, rhs(entry[1]))),
  v2 = ratsimp(subst(n = k, rhs(entry[2]))) ]
```

Collect into the seed's sublist; return one sublist per seed.

- `n` is the closed-form index symbol (`n` by default, as emitted by
  `diophantine_closed_form`).
- **Negative indices work for free** here: substituting a negative `k` walks the
  orbit backward. No positive-only guard on this function.
- **Simplification:** use `ratsimp` per the request. The closed forms contain
  `sqrt(D)` terms that must collapse to plain integers once `n` is concrete.
  Implementation must verify `ratsimp` actually achieves this; if radicals
  linger, fall back to `radcan` / `rootscontract` (the same tools
  `diophantine_closed_form` uses internally via `radcan`).

## Error handling

- `diophantine_instantiate_recurrence`: error if `rec_sol` lacks `recurrence` or
  `seeds` fields (not an infinite hyperbolic result); error on negative `i`.
- `diophantine_instantiate_closed_form`: error if `cf_sol` is not a non-empty
  list of `[v1 = ..., v2 = ...]` per-seed entries.

Both mirror the existing `diophantine_closed_form` error style.

## Testing

Add tests to `test_diophantine_solver.mac`, driven off `x^2 - 3*y^2 - 1`
(fundamental unit `7 + 4*sqrt(3)`, recurrence `x[n+1] = 7*x[n] + 12*y[n]`,
`y[n+1] = 4*x[n] + 7*y[n]`, seeds including `[x=1,y=0]` and `[x=2,y=1]`):

1. **Recurrence, seed `[1,0]`, `i=0..2`** → `[[x=1,y=0], [x=7,y=4], [x=97,y=56]]`.
   Verify each point satisfies `x^2 - 3*y^2 = 1`.
2. **Recurrence, seed `[2,1]`, `i=0..2`** → `[[x=2,y=1], [x=26,y=15], [x=362,y=209]]`.
3. **Recurrence, subrange `i=1..2`** excludes the seed (index 0).
4. **Recurrence, `i > j`** → empty sublists.
5. **Recurrence, negative `i`** → error raised.
6. **Closed form vs recurrence agree:** for the same seeds over `0..3`, the
   `ratsimp`'d closed-form points equal the recurrence points.
7. **Closed form, negative range** `i=-2..2` → points satisfy the equation; the
   `n<0` points are the backward orbit.
8. Every produced point satisfies `x^2 - 3*y^2 = 1`.

Exact expected values will be pinned from a verified Maxima run during
implementation.

## Documentation

Update the `README.md` "Examples" / hyperbolic section and the public-API table,
and update the API-summary comment block at the top of `diophantine_solver.mac`.
