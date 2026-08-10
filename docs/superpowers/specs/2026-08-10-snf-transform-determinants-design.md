# `smith_normal_form` — returning `det U` and `det V` — design

**Date:** 2026-08-10
**Status:** design approved, not yet implemented
**Amends:** `2026-08-09-smith-normal-form-design.md`

## Problem

`smith_normal_form(A)` returns `[U, S, V]` with `A = U . S . V`. `U` and `V`
are unimodular by construction, so `det U` and `det V` are each `+1` or `-1`,
but the module never says which, and a caller who wants to know has only
`determinant(U)`.

`determinant` is unusable at the sizes this module is aimed at. The intended
application is 100x100 linear Diophantine systems. The cost is not the
determinant algorithm — it is the coefficient growth in `U` and `V` that the
module header already documents (582 digits against 49 on a random 8x8).
Measured here on random `n x n` inputs with entries in `[-1000, 1000]`,
`determinant(U)` and `determinant(V)` against an `O(n^3)` determinant modulo a
31-bit prime:

| n  | max digits in V | `determinant` | det mod p |
|----|-----------------|---------------|-----------|
| 8  | 113             | 0.00s         | 0.00s     |
| 12 | 279             | 0.059s        | 0.004s    |
| 14 | 443             | 0.97s         | 0.006s    |
| 16 | 727             | **15.2s**     | 0.009s    |

`n = 18` did not finish in fifteen minutes. Any exact determinant over `Z`
pays for 700-digit entries; the modular one does not, but it is a one-sided
check — `det = kp ± 1` passes it.

Neither is necessary. The sign is free.

## The observation

Every operation the module performs does one of three things to a
determinant:

| operation      | effect on `det` |
|----------------|-----------------|
| row/column swap | `x -1`         |
| row negation    | `x -1`         |
| add-multiple    | `x +1`         |

`U` starts as `ident(m)` with determinant 1 and `V` as `ident(n)` with
determinant 1. So

```
det U = (-1)^(effective row swaps + row negations)
det V = (-1)^(effective column swaps)
```

"Effective" matters: `%snf_row_swap` and `%snf_col_swap` already
`return('done)` when the two indices coincide, and such a call must not
count. Tracking this costs no arithmetic at all — one sign flip per
operation that already happened.

Verified before designing: an instrumented copy of the module agreed with
`determinant(U)` and `determinant(V)` on 200 random matrices of shapes up to
5x5, 200/200.

## Scope

Only the full factorisation. `smith_normal_form_S` tracks no transforms —
there is no `U` or `V` to have a determinant — and needs none.

## Return shape

```
smith_normal_form(A)   ->  [U, S, V, dU, dV]      dU, dV in {1,-1}
smith_normal_form_S(A) ->  S                       unchanged
elementary_divisors(A) ->  [d1,...,dr]             unchanged
```

`%snf_core` returns `[U, M, V, dU, dV]`, with `dU` and `dV` set to `false`
when `want_transforms` is false. `smith_normal_form_S` reaches `S` through
`second(...)`, which a longer list does not disturb.

### Why a flat 5-list, and what it breaks

Maxima's multiple assignment **errors** on a length mismatch — measured:
`[P,Q,R] : [1,2]` raises `assignment: lists must be the same length`. So any
change to the list length breaks a caller written as
`[U,S,V] : smith_normal_form(A)`, and a nested `[U,S,V,[dU,dV]]` would break
it no less than a flat one.

Nothing in the repository destructures. `test_smith_normal_form.mac` and the
`README.md` worked example both index — `r[1]`, `r[2]`, `r[3]`,
`second(...)` — so the example keeps working verbatim. The three-element
shape is *promised* in four places, all of which this change updates: the
module header, the `README.md` public-API block, the plan document, and the
`2026-08-09-smith-normal-form-design.md` public-API block (the whole-branch
review caught this last one, missed in the original count).

A second entry point returning the longer list was considered and rejected.
`smith_normal_form_S` exists to avoid a *cost* — the `U`/`V` coefficient
blowup. Sign tracking has no cost to avoid, so a second name would differ
only in what it reports, which is API weight for nothing.

## Mechanism

Two mutable sign boxes, each a one-element list. Maxima lists alias on
assignment — measured: `L : [1,2]$ K : L$ K[1] : 9$` leaves both `[9,2]` —
so a list mutates in place through a call exactly as `M`, `U` and `V`
already do in this module.

`%snf_core` creates `sU : [1]` and `sV : [1]` when `want_transforms`, and
`false` otherwise, alongside the existing `U`/`V` creation.

Only the three operations that can change a determinant take a box:

| operation           | signature                | flip                              |
|---------------------|--------------------------|-----------------------------------|
| `%snf_row_swap`     | `(M, U, sU, i, k)`       | `sU[1] : -sU[1]`, **after** the `i = k` early return |
| `%snf_row_negate`   | `(M, U, sU, i)`          | `sU[1] : -sU[1]`, unconditional   |
| `%snf_col_swap`     | `(M, V, sV, j, l)`       | `sV[1] : -sV[1]`, **after** the `j = l` early return |
| `%snf_row_addmul`   | unchanged                | none — add-multiple has det 1     |
| `%snf_col_addmul`   | unchanged                | none                              |

Leaving the two `addmul` operations alone is deliberate, not an oversight:
the signature then tells a reader which operations can move a determinant.

The guard is `listp(sU)`, never `sU # false`. This is the same reasoning the
module already documents for `matrixp(U)` — with `prederror : false` an
undecidable predicate makes `if` take *neither* branch.

### Why the flip goes inside the operation

The alternative is to flip at the call sites in `%snf_clear_cross`,
`%snf_fix_pair` and `%snf_normalise_signs`, leaving the five operations
untouched. It requires re-testing `i = k` and `j = l` outside the operations
that own those guards, and hand-derived duplication of exactly that kind is
what the module header blames for the sign defect in the implementation this
replaces. The operation that decides whether it acted is the only place that
can correctly decide whether the sign moved.

## Testing

The existing `member(determinant(U), [1,-1])` assertions **stay**. They cost
nothing at the sizes the suite uses — the whole suite runs in 0.79s on
matrices up to 6x6 — and they are the independent ground truth the new
tracking is checked against. A test that asked the module how many swaps it
made and believed the answer would prove nothing.

1. `dU = determinant(U)` and `dV = determinant(V)` across the existing corpus
   and the 330-matrix randomised sweep.
2. `%snf_faults` gains two faults, `"dU is det U"` and `"dV is det V"`, so
   the sweep covers them at one assertion per matrix, in keeping with its
   existing one-assertion-per-matrix design.
3. Shape: `smith_normal_form` returns a five-element list; `dU` and `dV` are
   members of `[1,-1]`; `smith_normal_form_S` still returns `S`.
4. The hygiene sentinel in `test_hygiene`, which names every local any block
   in the module declares, grows to cover `sU` and `sV`. Its whole purpose is
   to catch a future dropped declaration, so a new local that is not added to
   it is a hole in the test.
5. One large-`n` case — `n = 16`, where `determinant` took 15.2s and the
   factorisation itself did not — asserting that the signs come back at a size
   where the old check is unusable. Ground truth there is a determinant modulo
   a prime, computed by a helper **local to the test file**: it is a test
   oracle, not part of the module's contract. One-sidedness is acceptable for
   a corroborating check at a size the exact check cannot reach.

## Documentation

- Module header: the public API block, and a note on the sign-tracking
  invariant beside the elementary operations.
- `README.md`, the public-API block. The worked example below it indexes
  `r[1] . r[2] . r[3]` and needs no change.
- An amendment to `docs/superpowers/plans/2026-08-10-smith-normal-form.md`,
  whose task list and inlined source both carry the three-element shape.

## Out of scope

Returning the rank alongside the signs. `%snf_core` does compute `r` and
discard it, and `elementary_divisors` recovers it by rescanning the diagonal,
so there is a case to be made — but nothing asks for it today, and the flat
return shape can absorb it later at the same one-time cost as this change.
