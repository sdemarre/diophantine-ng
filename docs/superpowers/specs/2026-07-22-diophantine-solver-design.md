---
name: diophantine-solver-design
description: Design for a Maxima library that solves binary quadratic Diophantine equations using algebraic methods
metadata:
  type: project
  status: approved
---

# Binary Quadratic Diophantine Solver — Design Specification

## Overview

A Maxima library (`diophantine_solver.mac`) that solves binary quadratic Diophantine equations of the general form:

```
ax² + bxy + cy² + dx + ey + f = 0
```

where `a, b, c, d, e, f ∈ ℤ` and solutions `(x, y) ∈ ℤ²` are sought.

**Design principles:**
- No brute-force bounded search — all methods are algebraic
- For finite solution sets (elliptic case): return ALL solutions
- For infinite solution sets (hyperbolic case): return recurrence relations with initial solutions that generate ALL solutions
- Local solubility tests prove impossibility when solutions don't exist

## Public API

### `solve_diophantine(eqn)`

Main entry point. Accepts a Maxima expression `eqn` (assumed equal to 0). Auto-detects the two variables. Returns an association list:

Maxima association list (documentation notation, `|` means one-of):
```
[
  equation = eqn,
  coefficients = [a, b, c, d, e, f],
  type = "hyperbolic" | "elliptic" | "parabolic" | "linear" | "xy-only",
  discriminant = D,
  soluble = true | false,
  obstruction = nil | [prime = p, reason = "..."],
  /* Elliptic (finite solutions): */
  solutions = [[x1,y1], [x2,y2], ...],
  solution_count = N,
  /* Hyperbolic (infinite solutions): */
  infinite_p = true | false,
  classes = [
    [seed = [x0,y0],
     recurrence_matrix = [[P,Q],[R,S]],
     shift = [K,L]],
    ...
  ],
  automorph = [r, s],              /* for hyperbolic: r²+b·r·s+a·c·s² = 1 */
  automorph_power = k,             /* for hyperbolic: which ladder rung gave it */
  method = "pell_cf" | "factorization" | "discriminant_bounds"
          | "linear_reduction" | "divisor_enumeration",
]
```

### `classify_form(eqn)`

Quick classification without solving. Returns `[type, discriminant]`.

### `test_solubility(eqn)`

Local solubility test only. Returns `true` (no obstruction found), or `[prime, reason]` (obstruction at that prime).

## Internal Architecture

### Section A: Utilities

| Function | Purpose |
|----------|---------|
| `%is_perfect_square(n)` | Check if `n` is a perfect square |
| `%extended_gcd(a, b)` | Return `[g, x, y]` such that `ax + by = g = gcd(a,b)` |
| `%legendre(a, p)` | Legendre symbol `(a/p)` for odd prime `p` |
| `%issquare_mod_n(a, n)` | Check if `a` is a quadratic residue mod `n` |

### Section B: Coefficient Extraction

`%extract_coeffs(eqn)` → `[a, b, c, d, e, f]`

Uses `ratcoeff(eqn, x^2)`, `ratcoeff(eqn, x*y)`, etc. Validates that the equation is indeed a binary quadratic (degree ≤ 2 in each variable). Variables are auto-detected from the free symbols of the equation.

### Section C: Classification

Compute `Δ = b² - 4ac`:
- `Δ > 0` → **hyperbolic** (indefinite form, possibly infinite solutions)
- `Δ = 0` → **parabolic** (degenerate, reduces to linear)
- `Δ < 0` → **elliptic** (definite form, finite solutions)

Special cases detected before discriminant:
- `a = c = 0, b ≠ 0` → **xy-only** form `b·xy + d·x + e·y + f = 0` (factors as `(b·x+e)(b·y+d) = b·f + d·e`)
- `a = b = c = 0` → **linear** form `d·x + e·y + f = 0`

### Section D: Local Solubility Tests

Check for modular obstructions at primes `p = 2, 3, 5, 7, 11, 13, 17, 19, 23, 29, 31`.

**For odd prime p:** Rewrite as quadratic in y: `(cy² + (bx+e)y + (ax²+dx+f)) = 0`. For each `x ∈ {0, ..., p-1}`, check if the discriminant is a quadratic residue mod p. If no residue found for any x, the equation has no solution mod p → no integer solutions exist.

**For p = 2:** Exhaustive check over `x, y ∈ {0, 1}`.

If any prime yields an obstruction, return immediately with proof.

### Section E: Hyperbolic Solver

Algorithm from [Alpertron](https://www.alpertron.com.ar/METHODS.HTM).

#### Homogeneous case: `ax² + bxy + cy² = n` (d = e = 0)

**Case E1: Δ = k² is a perfect square.**

Factor: `(2ax + (b-k)y)(2ax + (b+k)y) = 4an`. Find all divisors `d_i` of `4an`. For each, solve the resulting linear system for integer solutions.

**Case E2: Δ is not a perfect square (generalized Pell).**

1. Find `s ∈ [0, |n|-1]` such that `a·s² + b·s + c ≡ 0 (mod n)`. Each such `s` defines a class.
2. For each class, substitute `x = s·y - n·z` to reduce to a Pell-like equation in `(y, z)`:
   ```
   -(a·s²+b·s+c)/n · y² + (2a·s+b)·y·z - a·n·z² = 1
   ```
   This is a Pell-like equation in standard form after rescaling.
3. Solve using `%pell_fundamental(Δ)` (implemented via continued fractions of √Δ).
4. Generate recurrence from the automorph `[r, s_auto]` where `r² + b·r·s_auto + a·c·s_auto² = 1`:
   ```
   y_{k+1} = r·y_k - c·s_auto·z_k
   z_{k+1} = a·s_auto·y_k + (r + b·s_auto)·z_k
   ```
5. Recover original `x = s·y - n·z` from each `(y, z)`.

#### General case: `ax² + bxy + cy² + dx + ey + f = 0`

Transform variables: `x₁ = 2a·x + b·y + d`. Find automorph constants `r, s_a` satisfying `r² + b·r·s_a + a·c·s_a² = 1` (note: `s_a` is the automorph parameter, distinct from the class parameter `s` in the homogeneous case).

Define: `P = r, Q = -c·s_a, R = a·s_a, S = r + b·s_a`.

Compute shift constants:
```
denom = b² - 4ac    (= discriminant Δ)
K = (d·[b·Q - 2c·(1-S)] + e·[b·(1-P) - 2c·R]) / (-denom)
L = (d·[b·(1-S) - 2a·Q] + e·[b·R - 2a·(1-P)]) / (-denom)
```

If K, L are not integers, try `(-r, -s_a)` or the next automorph `(r₁, s₁)` where `r₁ = r² - a·c·s_a²` and `s₁ = 2·r·s_a + b·s_a²`.

General recurrence for `(x₁, y)`:
```
x₁_{k+1} = P·x₁_k + Q·y_k + K
y_{k+1}   = R·x₁_k + S·y_k + L
```

Recover original `x = (x₁ - b·y - d) / (2a)` from each `(x₁, y)`.

#### Pell Solver Implementation

Maxima provides `cf()` for continued fractions but no Pell solver. Implemented from scratch:

**`%pell_fundamental(D)`** — fundamental solution to `x² - Dy² = 1`:
1. `cf_list : cf(sqrt(D))` — continued fraction expansion
2. Generate convergents `(p_k, q_k)` from the expansion
3. Test `p_k² - D·q_k² = 1` for each convergent
4. Return first `[p_k, q_k]` that satisfies the equation (Lagrange's theorem guarantees this)

**`%pell_classes(D, N)`** — find all solution classes for `x² - Dy² = N`:
1. Reduce `|N|` using Lagrange's recursive transformation: if `(x, y)` solves `x² - Dy² = N` and `(u, v)` solves `u² - Du² = N'`, then `(xu + Dvy, xv + yu)` solves `x² - Dy² = N·N'`. Use this to reduce `|N|` until `|N| < √D`.
2. When `|N| < √D`, any rational solution `(x, y)` has `|x/y|` as a convergent of √D (Lagrange's theorem).
3. Generate convergents from `cf(sqrt(D))` and test each `(p_k, q_k)`: if `p_k² - D·q_k² = N`, then `(p_k, q_k)` is a base solution.
4. Group into classes: `(x₁, y₁)` and `(x₂, y₂)` are equivalent iff `(x₁ + y₁√D) = (x₂ + y₂√D)·(u₁ + v₁√D)^k` for some integer `k`. To test: divide `(x₁ + y₁√D) / (x₂ + y₂√D)` and check if the result is a power of the fundamental unit.
5. Return one representative per class (the one with smallest non-negative `y`).

### Section F: Elliptic Solver

For `Δ < 0` (definite form), solutions are finite. Algorithm from [Alpertron](https://www.alpertron.com.ar/METHODS.HTM):

Note: when Δ < 0, neither a nor c can be zero (if a = 0, then Δ = b² ≥ 0; similarly if c = 0). Thus both a ≠ 0 and c ≠ 0, so the equation is genuinely quadratic in both x and y.

Rewrite as quadratic in y:
```
c·y² + (b·x + e)·y + (a·x² + d·x + f) = 0
```

For integer y, the discriminant must be a non-negative perfect square:
```
(b·x + e)² - 4c·(a·x² + d·x + f) ≥ 0
```

This simplifies to the inequality:
```
(b² - 4ac)·x² + 2(be - 2cd)·x + (e² - 4cf) ≥ 0
```

Since `b² - 4ac < 0` (definite case), the left side is a downward-opening parabola. Find its roots `r₁, r₂` using the quadratic formula (exact rational arithmetic). For each integer `x ∈ [⌈r₁⌉, ⌊r₂⌋]`, substitute into the quadratic formula for y:
```
y = (-(b·x + e) ± √Δ_y) / (2c)
```
and check if both the discriminant Δ_y is a perfect square and the resulting y values are integers.

This is **algebraic bounded search** — the bounds are exact, derived from the equation's own coefficients. No arbitrary range parameter.

### Section G: Parabolic Solver

For `Δ = 0`:

1. Compute `g = gcd(a, c)`, then `a' = a/g`, `b' = b/g`, `c' = c/g`
2. Since `(b')² = 4a'c'`, both `a'` and `c'` are perfect squares. Let `a' = α²` and `c' = γ²`.
3. The form factors: `g(αx ± γy)² + dx + ey + f = 0`
4. Substitution `u = 2αx + b'y` (equivalently `u = αx + γy`) eliminates the quadratic in one direction
5. The resulting equation is either:
   - Linear in `(u, y)`: solve via extended Euclidean algorithm
   - Quadratic in `u` with y as a parameter: solve for u, then back-substitute for x
6. Return all integer solutions with verification

### Section H: XY-Only Solver

For `b·xy + d·x + e·y + f = 0` (a = c = 0, b ≠ 0):

Factor as `(b·x + e)(b·y + d) = b·f + d·e`.

Let `M = b·f + d·e`. Find all divisors `δ_i` of M. Solutions:
```
x = (δ_i - e) / b
y = (M/δ_i - d) / b
```
Only accept pairs where both x and y are integers.

### Section I: Linear Solver

For `d·x + e·y + f = 0`:

1. Compute `g = gcd(d, e)`
2. If `g ∤ f`, no solutions
3. Otherwise, use `%extended_gcd(d, e)` to find `u', v'` with `d·u' + e·v' = g`
4. General solution: `x = (e/g)·t - (f/g)·u'`, `y = -(d/g)·t + (f/g)·v'`
5. Return as parametric form `[x(t), y(t)]`

## Verification

After solving, every candidate solution is verified by substitution:
```maxima
is(subst([x = x0, y = y0], eqn) = 0)
```

For recurrence relations, the first few generated solutions are checked to ensure the recurrence is correct.

## Testing Strategy

Test equations covering every case:

| # | Equation | Expected | Case |
|---|----------|----------|------|
| 1 | `x² - 2y² - 1` | Infinite Pell | Hyperbolic (classic Pell) |
| 2 | `x² - 3y² - 1` | Infinite | Hyperbolic |
| 3 | `x² + y² - 25` | (±3,±4), (±4,±3), (±5,0), (0,±5) | Elliptic |
| 4 | `x² - 4xy + 4y² - 9` | Infinite (parabolic) | Parabolic |
| 5 | `5xy + 3x + 7y + 1` | Finite (divisor enumeration) | XY-only |
| 6 | `6x + 9y + 3` | Infinite parametric | Linear |
| 7 | `3x² - 17y² - 19` | No solutions (obstruction mod 3) | Local obstruction |
| 8 | `x² - 5y² - 4` | Multiple classes | Hyperbolic (multi-class) |
| 9 | `2x² + 3xy + 5y² - 7` | Finite | Elliptic with cross term |
| 10 | `x² - 7y² + 3x - 2y - 5` | Infinite with shift | Hyperbolic with linear terms |

## File Location

`diophantine_solver.mac` in the project root, alongside existing files.

## Research Sources

- [Alpertron — Methods for Solving Diophantine Equations](https://www.alpertron.com.ar/METHODS.HTM) — primary algorithm source; extracted verbatim into [`docs/alpertron-methods.md`](../../alpertron-methods.md)
- [Stanford — Binary Quadratic Forms](https://crypto.stanford.edu/pbc/notes/numbertheory/form.html) — classification, reduction theory, representation
- [Wikipedia — Pell's Equation](https://en.wikipedia.org/wiki/Pell%27s_equation) — generalized Pell algorithm, Lagrange bounds
- [Wikipedia — Chakravala Method](https://en.wikipedia.org/wiki/Chakravala_method) — alternative fundamental unit computation
- Maxima built-in: `cf()`, `cfexpand()`, `cflength` for continued fractions

## What Is NOT In Scope

- More than 2 variables (ternary or higher quadratic forms)
- Equations of degree > 2
- Computing the class number of a quadratic field
- Symbolic parametric families beyond the recurrence relations produced
- Non-integer coefficient equations