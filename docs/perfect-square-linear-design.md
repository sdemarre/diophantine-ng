# Design: perfect-square-discriminant hyperbolic with linear terms / `a=0`

Status: **IMPLEMENTED (2026-08-01).** Tracked in [`TODO.md`](TODO.md) item 2 —
the reference to "item 3" below was wrong throughout and is corrected here.
See that item for the measurements. Three things landed differently from what
is specified below, and the differences are deliberate:

1. **§1 and §2 are unified.** Both produce two integer linear forms and a
   constant with `L1·L2 = C` (`%factored_split`), so `%hyperbolic_factored` has
   one code path with the two shapes it always had, rather than two parallel
   constructions. §2 is still a genuinely separate *derivation* — the §1 split
   divides by `2a` — but it lands in the same shape.

2. **§2's `ρ = 0` case is a union of lines, not the parametric family below.**
   Clearing denominators gives `b²·eqn = (b·y+d)(b²x+bcy+be−cd) + ρ`, so
   `ρ = 0` means "left factor = 0 OR right factor = 0" — exactly item 20's
   shape, routed through `_solve_linear`. The `[x = −Q(t), y = t]` family in §2
   below would have been a second output shape for the same geometry, which the
   "Output shapes" section itself warns against.

3. **The forms are content-reduced** (each divided by the gcd of its
   coefficients, `C` by the product). Not in the design, but required: without
   it the general formula enumerates divisors of a constant `k²` times larger
   than the homogeneous code's, making it a `k`-fold *slowdown* on cases that
   already worked. It also yields a free insolubility test — a non-integer
   reduced `C` means no integer solutions.

Two corrections to the text below. The `C = 0` claim that each line can be
handed to `_solve_linear` is right, but **`_solve_linear`'s `[true, …]` flag
must be tested**: item 20's homogeneous lines pass through the origin so the
flag could not be false, whereas an affine line such as `2x+2y+1 = 0` has no
integer point, so a branch can drop out and the list can come back empty. And
the dispatcher change is larger than "route the parametric results": the shape
test itself moves from `f = 0` to `C = 0`, since `3x²+xy−x` has `f = 0` *and*
linear terms.

## Motivation

When the discriminant `Δ = b² − 4ac = k²` is a positive perfect square, the
conic `a·x² + b·xy + c·y² + d·x + e·y + f = 0` degenerates: its quadratic part
factors into two integer linear forms. `%hyperbolic_factored`
(`diophantine_solver.mac:935`) exploits this but only for the **homogeneous**
sub-case `d = e = 0` (and `a ≠ 0`); it errors otherwise:

```
diophantine_solver.mac:939-944
  if d # 0 or e # 0 then error("perfect-square hyperbolic with linear terms not yet supported"),
  if a = 0        then error("perfect-square hyperbolic with a=0 not yet supported"),
```

This note specifies both missing cases. Both stay finite-or-parametric — no Pell
machinery is needed.

## §1. General case `a ≠ 0`, arbitrary `d, e, f` — Simon's Favorite Factoring Trick

Let `k = √Δ` (integer, `k > 0`). Complete the square in `x` by working with
`X = 2a·x + b·y + d`. Multiplying the equation by `4a` and substituting gives

```
X² = Δ·y² + (2bd − 4ae)·y + (d² − 4af)
   = k²·y² + g·y + h,     with  g = 2bd − 4ae,  h = d² − 4af.
```

Since `Δ = k²`, move the `k²y²` across as a difference of squares. With

```
U = X − k·y = 2a·x + (b − k)·y + d
W = X + k·y = 2a·x + (b + k)·y + d
```

we get `U·W = X² − k²y² = g·y + h`. Eliminating `y = (W − U)/(2k)` and clearing
denominators yields a clean product (derivation in the appendix):

```
(2k·U − g)·(2k·W + g) = 4k²·h − g²
```

Define the integer linear forms and constant

```
L1 = 2k·U − g = 2k·(2a·x + (b−k)·y + d) − g
L2 = 2k·W + g = 2k·(2a·x + (b+k)·y + d) + g
C  = 4k²·h − g² = 4k²·(d² − 4af) − (2bd − 4ae)²
```

so that **`L1 · L2 = C`**.

**Solve:**

- **`C ≠ 0` (finite):** enumerate divisor factorizations `C = D1 · D2` (reuse
  `_all_divisors(C)`), solve the 2×2 linear system `L1 = D1`, `L2 = D2` for
  `(x, y)` (via `linsolve`), and keep the integer solutions. This is the exact
  pattern the homogeneous code already uses, generalized.
- **`C = 0` (degenerate — a pair of lines):** every solution lies on `L1 = 0` or
  `L2 = 0`. Each is a single linear Diophantine equation in `x, y`; solve each
  with the existing `_solve_linear` machinery to get a parametric family (or
  none). Union the families. This is the infinite/parametric sub-case and must
  return the parametric shape, not a finite list.

**Consistency check (reduces to current code):** with `d = e = 0`, `g = 0` and
`h = −4af`, so `L1 = 2k·(2ax+(b−k)y)`, `L2 = 2k·(2ax+(b+k)y)`, and
`C = 4k²·(−4af) = 16k²·a·n` (where `n = −f`). Dividing `L1·L2 = C` by `4k²`
recovers `(2ax+(b−k)y)(2ax+(b+k)y) = 4a·n` — exactly
`%hyperbolic_factored`'s current relation.

## §2. Case `a = 0` (with `Δ = b² > 0`, so `b ≠ 0`, `c ≠ 0`)

(`a = c = 0` is classified `xy-only` and handled by `_solve_xy_only`; here
`c ≠ 0`.) With `a = 0` the equation is **linear in `x`**:

```
(b·y + d)·x + (c·y² + e·y + f) = 0.
```

Polynomial-divide the `y`-quadratic by the linear factor `b·y + d`:

```
c·y² + e·y + f = (b·y + d)·Q(y) + ρ,     ρ = constant (the remainder).
```

Then `(b·y + d)·(x + Q(y)) = −ρ`.

- **`ρ ≠ 0` (finite):** `b·y + d` must be a divisor of `−ρ`. For each divisor
  `δ | ρ`, solve `b·y + d = δ` for integer `y` (needs `b | (δ − d)`), then
  `x = −Q(y)`. Finite set.
- **`ρ = 0` (parametric):** `b·y + d` divides `c·y² + e·y + f` exactly, so
  `x = −Q(y)` for every `y` with `b·y + d ≠ 0`. Emit the parametric family
  `[x = −Q(t), y = t]` (excluding any `t` that zeros `b·y + d`, which would
  require the constant to also vanish — check and handle the isolated `y`).

Because the split `(2a·x + …)` divides by `2a`, the `§1` construction genuinely
cannot be reused for `a = 0`; this direct linear-in-`x` reduction replaces it.

## Output shapes

- Finite branches → list of integer points `[[x=…, y=…], …]` (same as today).
- `C = 0` / `ρ = 0` branches → **parametric family** in a free parameter, routed
  through the same clean-output parametric shape `solution_set` already produces
  for linear/parabolic families. Make sure the detailed struct marks these
  `infinite_p = true` with the parametric `solution_form`, so `solution_set`
  and `print_solutions` render them as families, not points.

  **This path now exists** — TODO item 20 built it for the homogeneous `f = 0`
  case, which is the same union-of-lines shape one degenerate step earlier.
  Reuse it rather than inventing a second one: `%hyperbolic_factored` returns a
  list of `_solve_linear` branch tags when `n = 0`, `%solve_hyperbolic` files
  that list under `'solution_form`, `%solve_diophantine_full`'s hyperbolic arm
  routes on the presence of that key, `%answer_infinite_p`'s hyperbolic row
  already answers `true` for it, and `solution_set`/`print_solutions` render it
  via `%lines_solution_set`. Note `infinite_p` is DERIVED — the branch must not
  write it (HOUSE RULE, `diophantine_solver.mac` header); what a new branch
  owes is a row in `%answer_infinite_p`, not a literal.

  One trap item 20 hit: hand a line to `_solve_linear` rather than
  parametrising it in place. A degenerate line lands on a coordinate axis and
  comes back as `fixed_v1`/`fixed_v2`, not `parametric`, so the branch list is
  mixed.

## Testing

- **Homogeneous regression:** existing `%hyperbolic_factored` cases stay green
  (the generalized formula must reproduce them).
- **Linear-term finite:** e.g. `x² − y² + 2x − 4y − 4 = 0` — verify against a
  brute-force scan over a bounded box.
- **Degenerate `C = 0`:** a perfect-square form that factors into two lines with
  a consistent constant (e.g. `(x − y)(x − y − 1)` shifted) — assert a
  parametric family, cross-checked by sampling the parameter.
- **`a = 0` finite and parametric:** e.g. `xy + y² − 2 = 0` (finite) and a case
  with exact division (`ρ = 0`, parametric).
- Oracle for finite cases: bounded brute-force enumeration.

## Appendix — the SFFT identity

From `U·W = g·y + h` and `y = (W − U)/(2k)`:

```
2k·U·W = g·(W − U) + 2k·h
2k·U·W − g·W + g·U − 2k·h = 0
(×2k)   4k²·U·W − 2k·g·W + 2k·g·U − 4k²·h = 0
```

and `(2k·U − g)(2k·W + g) = 4k²·U·W + 2k·g·U − 2k·g·W − g²`, so

```
(2k·U − g)(2k·W + g) = (4k²·U·W − 2k·g·W + 2k·g·U) − g² = 4k²·h − g².
```

## Integration

Replace the two guard `error(...)` calls in `%hyperbolic_factored` with the §1
(general `a ≠ 0`) and §2 (`a = 0`) logic; the homogeneous path becomes the
`d = e = 0` specialization of §1. Ensure the dispatcher
(`%solve_hyperbolic` / the perfect-square branch at `diophantine_solver.mac:1051`)
routes the parametric (`C = 0` / `ρ = 0`) results through the infinite-case
struct. Remove this file's TODO reference once landed.
