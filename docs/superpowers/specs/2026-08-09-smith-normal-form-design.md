# `smith_normal_form` — design

**Date:** 2026-08-09
**Status:** design approved, not yet implemented

## Problem

The Smith normal form of an integer matrix `A` is a factorisation

```
A = U . S . V
```

where `U` and `V` are unimodular integer matrices (`det = ±1`, so their
inverses are again integer matrices) and `S` is a rectangular diagonal matrix

```
S = diag(d1, d2, ..., dr, 0, ..., 0),   d1 | d2 | ... | dr,   di > 0
```

The `di` are the *elementary divisors* of `A`. `r` is the rank. With the sign
and divisibility conditions above, `S` is **unique** for a given `A` — `U` and
`V` are not.

This library has no Smith normal form. `_solve_linear` handles a single linear
equation in two unknowns by extended GCD; there is nothing for systems, nothing
for lattice index computations, and nothing that exposes elementary divisors.

An existing implementation lives outside this repo at
`../maxima-smith-normal-form/smith_normal_form.mac`. It is the starting point
for the algorithm and the test corpus, but it is not fit to import — see
below.

## Defects in the reference implementation

All six were confirmed by running it, not by reading it.

1. **Tall matrices crash.** `smith_normal_form(matrix([1,2],[3,4],[5,6]))`
   aborts with `inpart: invalid index 3 of list or matrix`. Any matrix with
   more rows than columns fails. The file's own header lists this as a TODO.

2. **The diagonal is not canonical.** `matrix([1,2,3],[4,5,6],[7,8,9])`
   returns `S = diag(1, -3, 0)`. Negative elementary divisors mean `S` is no
   longer unique, so no caller can compare against an expected form and no
   test can assert one.

3. **A global leaks.** `j` is assigned inside `smith_normal_form` but never
   declared in the enclosing `block`'s local list. After one call the global
   `j` holds `3`. Maxima locals are dynamically scoped, so this silently
   clobbers a caller's binding.

4. **Failure paths return plausible-looking wrong answers.**
   `find_nonzero_column` returns `num_cols` and `find_nonzero_element` returns
   `num_rows` when there is nothing to find, rather than signalling. The
   caller cannot distinguish "found it at the last index" from "not there".
   This is the direct cause of defect 1 and a latent source of silent
   wrongness elsewhere.

5. **No input validation.** Non-matrix input, empty input, and non-integer
   entries are all accepted and produce nonsense or an obscure error from deep
   inside `remainder`.

6. **The tests are too weak to catch any of this.** `rtest_smith.mac` asserts
   only `zeromatrixp(U.S.V' - A)` on three matrices. It never checks that `S`
   is diagonal, that the diagonal is non-negative, that the divisibility chain
   holds, or that `U` and `V` are unimodular. Defect 2 lives in the same
   repository as a passing test suite.

A seventh point is not a defect but a trap: the reference returns `V` such
that `A = U . S . transpose(V)`. The new module uses the standard convention.

## Public API

```maxima
smith_normal_form(A)    /* -> [U, S, V]  with  A = U . S . V */
smith_normal_form_S(A)  /* -> S          only                */
elementary_divisors(A)  /* -> [d1, ..., dr]  nonzero divisors, non-decreasing */
```

`smith_normal_form(A)`'s return shape is superseded by
`docs/superpowers/specs/2026-08-10-snf-transform-determinants-design.md`: it
now returns `[U, S, V, det U, det V]`, not `[U, S, V]`. Nothing else on this
page changes — `smith_normal_form_S` and `elementary_divisors` are exactly as
specified here.

`A` is an integer matrix of any shape — square, wide, tall, rank-deficient,
1×1, all-zero. Entries must be Maxima integers.

`smith_normal_form_S` skips the accumulation of `U` and `V` entirely. On large
matrices the transform bookkeeping dominates the run, and callers that only
want the divisors should not pay for it. `elementary_divisors` is
`smith_normal_form_S` with the zeros dropped.

Guarantees on the returned triple:

- `A = U . S . V` exactly (integer arithmetic, no `ratsimp` needed).
- `U` is `m×m`, `V` is `n×n`, `S` is `m×n`, all integer.
- `det U = ±1` and `det V = ±1`.
- `S[i,j] = 0` for `i # j`.
- `S[i,i] >= 0`, and the nonzero diagonal entries come first.
- `S[i,i]` divides `S[i+1,i+1]` for every `i` in range.

### Errors

Invalid input raises a Maxima `error()` naming the problem; callers use
`errcatch`. This matches `%form_unimodular_sub` and the rest of the repo.

- not a matrix
- zero rows or zero columns
- any entry not an integer — the message names the offending position and
  value, since a single symbol buried in a large matrix is otherwise painful
  to locate.

Rejecting non-integer entries is deliberate. Smith normal form over a general
ring is a different algorithm with different termination behaviour; silently
accepting rationals or symbols would produce a result that is not a Smith
normal form of anything.

## Algorithm

### Representation and the invariant

The working matrix `M` starts as `copymatrix(A)` — the input is never mutated.
`U` starts as `ident(m)`, `V` as `ident(n)`. The invariant

```
U . M . V = A
```

holds at every step. When `M` reaches Smith normal form it *is* `S`, and the
invariant is the required factorisation.

Three elementary operations act on `M`, each paired with the update to `U` or
`V` that preserves the invariant. Applying a row operation `E` on the left
means `M := E.M` and `U := U.E^-1`; a column operation `F` on the right means
`M := M.F` and `V := F^-1.V`. Working the inverses out once:

| operation on `M` | compensating update |
|---|---|
| swap rows `i`, `k` | swap columns `i`, `k` of `U` |
| row `i` −= `q` · row `k` | column `k` of `U` += `q` · column `i` of `U` |
| negate row `i` | negate column `i` of `U` |
| swap columns `j`, `l` | swap rows `j`, `l` of `V` |
| column `j` −= `q` · column `l` | row `l` of `V` += `q` · row `j` of `V` |

Every operation in the algorithm is one of these five. There are no
hand-derived 2×2 transformation matrices to get wrong, which is the structural
difference from the reference implementation.

This is why the algorithm below uses no `gcdex` anywhere: the reference clears
an entire column in one shot using `gcdex`-built 2×2 matrices and their
hand-computed inverses, and that is where its sign defect and its
`transpose(V)` convention come from. Repeated remainder reduction needs more
rounds but only elementary operations. On the matrix sizes this library will
see, the round count does not matter.

### Phase 1 — diagonalise

For `t` from 1 to `min(m,n)`, repeat the following **pass** until it makes no
change:

1. Find the position `(p,q)` of a **minimum-magnitude nonzero** entry in the
   active submatrix `M[t..m, t..n]`. If the submatrix is entirely zero, this
   step and every later one is done: `M` is already diagonal from `t` on and
   the rank is `t-1`.
2. Swap it to the pivot position: swap rows `t`,`p` and columns `t`,`q`.
3. For each `i > t` with `M[i,t] # 0`: `row i -= quotient(M[i,t], M[t,t]) *
   row t`. Then for each `j > t` with `M[t,j] # 0`: `col j -=
   quotient(M[t,j], M[t,t]) * col t`.
4. If any of those left a nonzero remainder behind, run another pass.

Termination: truncated division leaves `|remainder| < |pivot|`, so a surviving
remainder means the next pass's minimum-magnitude pivot is strictly smaller
than this pass's. `|M[t,t]|` is a positive integer, so this can happen only
finitely often.

**Re-selecting the pivot on every pass is load-bearing, not an optimisation.**
The obvious alternative — pick the pivot once per `t`, then swap a surviving
remainder into the pivot position mid-sweep — is correct but numerically
catastrophic. Measured: on the random 4×5 integer matrix

```maxima
matrix([-343,-105,366,-236,217], [-120,31,-309,-137,361],
       [-156,355,-45,104,-131],  [59,138,-112,251,-65])
```

it drives intermediate entries past two thousand decimal digits and does not
finish in ten minutes. The multiplier `quotient(M[i,t], M[t,t])` is huge
whenever the pivot has been ground small while the rest of the row has not, and
mid-sweep swaps then feed those inflated rows back in as pivots. Re-selecting
the global minimum each pass keeps the multipliers proportionate. This matrix
belongs in the test suite as a regression.

A third variant — clearing each entry by a full two-row Euclidean exchange
rather than a single remainder step — was also measured, and is worse still: it
failed to complete the same random corpus at all.

After phase 1, `M` is diagonal with all nonzero entries in positions
`1..r`, but the signs are arbitrary and the divisibility chain need not hold.

### Phase 2 — divisibility chain

For `i` from 1 to `r-1`, for `j` from `i+1` to `r`, if `M[i,i]` does not
divide `M[j,j]`, replace the pair `(a, b) = (M[i,i], M[j,j])` by
`(gcd(a,b), lcm(a,b))`:

1. `row i += row j`. The 2×2 sub-block on rows `{i,j}` × columns `{i,j}`
   becomes `[[a, b], [0, b]]`, and — because `M` was diagonal — those four
   entries are the *only* nonzero entries anywhere in those two rows and two
   columns. Full-row and full-column operations on `i` and `j` therefore stay
   confined to the block.
2. Euclidean reduction between columns `i` and `j`, driven by row `i`:
   repeatedly subtract a multiple of one column from the other and swap, until
   row `i` reads `(g, 0)` with `g = ±gcd(a,b)`. This is the same
   remainder-and-swap loop as phase 1, restricted to two indices, and uses
   only the elementary operations from the table.
3. `row j -= (M[j,i]/g) · row i`, clearing the last off-diagonal entry.

The division in step 3 is exact. Writing the column ops of step 2 as a
unimodular `C`, row `j` of the block is `(0,b)·C = b·(row 2 of C)`, so every
entry of it is a multiple of `b`; and `g` divides `b`, hence `g` divides
`M[j,i]`. The block is left as `diag(g, ±a·b/g)` — `gcd` and `lcm` up to sign,
which phase 3 then fixes.

Running `j` over *all* later indices for each `i`, rather than only adjacent
pairs, means that after the `i`-th outer iteration `M[i,i]` divides every
later diagonal entry. One pass suffices; no convergence loop is needed.

### Phase 3 — signs

For each `i` with `M[i,i] < 0`: negate row `i` of `M` and column `i` of `U`.
`V` is untouched. `U` remains unimodular because negating a column flips only
the sign of the determinant.

Sign fixing comes last, after the chain, because phase 2's Euclidean step
leaves its pair correct only up to sign and would otherwise reintroduce
negatives that phase 3 had already removed.

### Coefficient growth

Entries grow. This is inherent to Smith normal form, not an artefact of the
choices above: `S[i,i]` is a ratio of gcd's of `i×i` minors, so on an 8×8
matrix of 7-digit integers a 49-digit elementary divisor is the *right answer*,
not a blowup. Measured over random matrices with the algorithm above:

| shape | entries bounded by | max digits in `S` | max digits in `U`,`V` |
|---|---|---|---|
| 4×5 | 400 | 3 | 29 |
| 6×6 | 400 | 17 | 78 |
| 6×6 | 10⁶ | 37 | 311 |
| 8×8 | 10⁶ | 49 | 582 |

`U` and `V` grow considerably faster than `S`, which is the ordinary
transform blowup and would need lattice reduction to control. It is also a
second, quantitative reason for `smith_normal_form_S` and
`elementary_divisors`: they never form `U` or `V` and so never pay for it.

Controlling `U`/`V` growth is explicitly out of scope. Callers working at a
scale where it hurts should be using `smith_normal_form_S`.

## Testing

`test_smith_normal_form.mac`, using the `check` / `check_bool` harness already
used by `test_linear_diophantine_conditions.mac`, and ending with the
`Results: <n> passed, <m> failed` line the repo's convention expects.

### The validator

`%snf_check(name, A)` is the centrepiece. It calls `smith_normal_form(A)` and
asserts every guarantee in the API contract:

1. `U . S . V - A` is the zero matrix
2. dimensions: `U` is `m×m`, `S` is `m×n`, `V` is `n×n`
3. `S` is diagonal
4. every diagonal entry is `>= 0`
5. nonzero diagonal entries precede all zero ones
6. `S[i,i]` divides `S[i+1,i+1]`
7. `det U` is `1` or `-1`; likewise `det V`
8. all entries of `U`, `S`, `V` are integers

Each of the eight is a separate assertion so a failure names the property that
broke, not just "the matrix is wrong". Every matrix test case goes through
this. Defect 2 in the reference exists because its tests checked only
property 1.

### Cases

**Corpus from the reference** — the three matrices in `rtest_smith.mac`,
including the 5×7 wide one and the two 4×4 integer-heavy ones.

**Exact-`S` assertions.** Because the contract makes `S` unique, tests assert
the expected matrix outright rather than only re-multiplying:
`matrix([2,0],[0,3])` → `diag(1,6)`; `matrix([1,2],[2,4])` → `diag(1,0)`;
`matrix([1,2,3],[4,5,6],[7,8,9])` → `diag(1,3,0)` — the reference returns
`diag(1,-3,0)` here.

**Regressions, one per confirmed defect.**

- tall: `matrix([1,2],[3,4],[5,6])` and `matrix([1,2],[2,4],[3,6])` — the
  reference aborts on both
- sign: the `diag(1,3,0)` case above
- global leak: bind `j`, `i`, `t`, `g` to a sentinel, call, assert unchanged
- validation: `errcatch` returns `[]` for a non-matrix, for non-integer
  entries, and for a symbolic entry

**Shape and degeneracy coverage.** 1×1 (`[5]`, `[0]`, `[-2]`), all-zero of
several shapes, wide, tall, rank-deficient with an interior zero column,
matrices whose first column is entirely zero, and a matrix with a zero row.

**Structural properties.**

- `smith_normal_form_S(A)` equals the `S` from `smith_normal_form(A)` on every
  corpus matrix — the fast path must not diverge from the full one
- `elementary_divisors(A)` equals the nonzero diagonal of that `S`
- the input matrix is not mutated by any of the three entry points
- rank agreement: the count of nonzero divisors equals `rank(A)`
- for square `A`, `abs(det A)` equals the product of the elementary divisors
  when `A` is nonsingular
- `S(transpose(A))` equals `transpose(S(A))` — a cheap independent check that
  catches row/column asymmetry bugs

**Scale and pathology.** The 4×5 matrix quoted under phase 1, as a direct
regression against the pivot-selection defect — under the wrong strategy it
does not terminate. Plus a 2×2 with 9- and 10-digit entries, asserting the
result is still exact.

**Randomised property sweep.** Several hundred random matrices — shapes 1×1 to
6×6, entry bounds from ±1 to ±400, plus deliberately rank-deficient families
(outer products, duplicated rows) and scaled families (`s·B` for
`s ∈ {2,6,12,30,210}`, which is what exercises phase 2) — each run through the
same eight-property validator. Random input is what caught the pivot defect;
fixed cases alone did not.

## Out of scope

- The reference's `linear_diophantine_system.mac` solver. It has its own
  defects — a rational-solution case that returns `[]` rather than reporting
  no integer solution, and an unhandled "more equations than unknowns" case
  its author documented but never fixed. It belongs in a later module built
  on this one.
- Smith normal form over rings other than `Z`.
- Hermite normal form.
