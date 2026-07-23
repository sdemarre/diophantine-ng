# Pell & Generalized Pell — Algorithms and Termination Criteria

> **Source:** Bal Bahadur Tamang, *"General Criterion for Solvability of the
> Generalized Pell's Equation"*, JETIR, Feb 2022, Vol 9 Issue 2, pp. a266–a276
> (ISSN 2349-5162). Paper ID `JETIR2202033`.
> Dept. of Mathematics, Mahendra Ratna Multiple Campus, Tribhuvan University, Nepal.
>
> **Why this doc exists:** our `_pell_fundamental` currently scans a *fixed*
> number of continued-fraction terms (200, then 1000) and errors if the
> solution is deeper. This paper gives the algebra for a **self-terminating**
> scan — expand the continued fraction of √d and stop when the period closes —
> which removes the magic numbers entirely. It also gives the machinery
> (**PQa** + **LMM**) we'll need for the generalized case `x² − d·y² = N`
> that the hyperbolic solver (Tasks 9–10) must handle.

---

## 1. Problem statements

Let `d` be a positive integer that is **not** a perfect square (so √d is irrational).

- **Generalized Pell:** `x² − d·y² = N`  for a nonzero integer `N`  — equation (2).
  Has either **no** solutions or **infinitely many** integral solutions.
- **Classical Pell:** `x² − d·y² = 1`  — equation (3). Always has infinitely many
  solutions (Lagrange). Special "negative Pell": `x² − d·y² = −1` (may or may not
  be solvable — see §5).

**Contrast (why quadratic is special):** for an irreducible form of degree `n ≥ 3`,
`F(x,y) = N` has only finitely many solutions (Thue 1909). The degree-2 case is the
exception — infinitely many, generated from one fundamental solution.

---

## 2. Definitions

- **Positive solution:** `(x, y)` with `x, y ∈ ℤ`.
- **Primitive solution:** a solution with `gcd(x, y) = 1`.
- **Fundamental solution (of a class):** the solution `x + y√d` with the **minimal
  non-negative `y`** among all solutions in its class; if two share that minimal
  `y`, the one with `x > 0` is fundamental (Nagell 1951).
- **Minimal positive solution of `x² − d·y² = 1`:** the least positive `(x₁, y₁)`,
  i.e. `x₁ < u` and `y₁ < v` for every other positive solution `(u, v)`. This is the
  fundamental unit; all solutions of (3) are generated from it.

---

## 3. Continued fractions of √d

Simple continued fraction: `ξ = [a₀; a₁, a₂, …]`, with `a₀ = ⌊ξ⌋` and each partial
quotient `aᵢ ∈ ℕ` for `i ≥ 1`. A real number is rational ⇔ its CF is finite.

**Convergents** `Aₙ / Bₙ` satisfy the recurrences:

```
Aₖ = aₖ·Aₖ₋₁ + Aₖ₋₂ ,   A₋₂ = 0, A₋₁ = 1
Bₖ = aₖ·Bₖ₋₁ + Bₖ₋₂ ,   B₋₂ = 1, B₋₁ = 0
```

with the cross-relation  `Aₙ·Bₙ₋₁ − Aₙ₋₁·Bₙ = (−1)ⁿ⁻¹`.

### 3.1 Periodicity (the key structural fact)

For `d > 0` non-square there is a period length `r` such that

```
√d = [a₀; a₁, a₂, …, a_r, 2a₀]     (the bar denotes the repeating block)
```

and the repeating block is **palindromic**:  `a_{n+1−j} = a_j` for `j = 1,…,n`,
i.e. `√d = [a₀; a₁, a₂, …, a₂, a₁, 2a₀]` (Olds 1963).

**Period-closing marker:** inside the expansion of √d the period ends exactly at the
partial quotient equal to `2a₀`. Equivalently, using the complete-quotient state
below, the period closes when `Qₖ = 1` again (for `k ≥ 1`) or when the pair
`(Pₖ, Qₖ)` first repeats `(P₁, Q₁)`. **This is the natural stopping condition that
replaces a fixed term budget.**

### 3.2 Complete quotients (the state machine to iterate)

`ξ₀ = √d` expands via, with `P₀ = 0`, `Q₀ = 1`, and for `k ≥ 0`:

```
aₖ   = ⌊ (Pₖ + √d) / Qₖ ⌋
Pₖ₊₁ = aₖ·Qₖ − Pₖ
Qₖ₊₁ = (d − Pₖ₊₁²) / Qₖ           (always an exact integer)
```

(The identity `d = Pₖ₊₁² + Qₖ·Qₖ₊₁` holds.) All `Pₖ, Qₖ` are integers and stay
bounded (`0 < Qₖ`, `|Pₖ| < √d` in the periodic regime), so this iteration is cheap
and never needs bignum CF-term budgeting.

---

## 4. Solving `x² − d·y² = 1` and `= −1` via the CF of √d

**Convergent test (Kumundury & Romero 1998):** `hₙ² − d·kₙ² = (−1)ⁿ⁻¹·q_{n+1}`,
where `hₙ/kₙ` are the convergents of √d. So each convergent gives the value of the
form directly; scan convergents and read off which one hits `±1`.

**Period-indexed solutions (Olds 1963 / Kumundury & Romero 1998).** Let `r` be the
period length of √d. All positive solutions of `x² − d·y² = ±1` are among the
convergents `xₙ = hₙ`, `yₙ = kₙ`, and specifically at indices `n·r − 1`:

- **`r` even:** `x² − d·y² = −1` has **no solution**; every positive solution of
  `x² − d·y² = 1` is `x = h_{n·r−1}, y = k_{n·r−1}` for `n = 1, 2, 3, …`.
  → The **fundamental** solution of `= 1` is the convergent at index `r − 1`.
- **`r` odd:** `x = h_{n·r−1}, y = k_{n·r−1}` gives
  - all positive solutions of `x² − d·y² = −1` for `n = 1, 3, 5, …` (odd n), and
  - all positive solutions of `x² − d·y² = 1`  for `n = 2, 4, 6, …` (even n).
  → The fundamental solution of `= 1` is the convergent at index `2r − 1`;
    the fundamental solution of `= −1` is at index `r − 1`.

**Practical termination for our solver:** iterate the complete-quotient state machine
(§3.2), building convergents alongside; the fundamental Pell solution is the *first*
convergent with `hₖ² − d·kₖ² = 1`. It is guaranteed to appear at or before index
`2r − 1`, and the period `r` reveals itself when the state repeats — so you can stop
without any preset term count. This is exactly the fixed-bound replacement we want.

### 4.1 Generating all solutions from the fundamental one

If `(x₁, y₁)` is the fundamental solution of `x² − d·y² = 1`, the `n`-th positive
solution `(xₙ, yₙ)` is:

```
xₙ + yₙ·√d = (x₁ + y₁·√d)ⁿ ,   n = 1, 2, 3, …
```

Expand by the binomial theorem and equate rational / irrational parts. Equivalent
linear recurrence (no bignum powers needed):

```
xₙ = x₁·xₙ₋₁ + d·y₁·yₙ₋₁
yₙ = x₁·yₙ₋₁ + y₁·xₙ₋₁
```

---

## 5. Composition: from one `N`-solution to infinitely many

**Theorem (Niven et al. 1991).** If `x² − d·y² = N` has one integral solution, it has
infinitely many. Multiply a solution of (2) by any solution of (3):

if `(g,h)` solves `x²−d·y² = N` and `(e,f)` solves `x²−d·y² = 1`, then

```
x + y√d = (g + h√d)(e + f√d)
```

solves `x² − d·y² = N`, since `(g² − d·h²)(e² − d·f²) = N·1 = N`.

**Brahmagupta composition identity** (used repeatedly above):

```
(p² − d·q²)(r² − d·s²) = (p·r ± d·q·s)² − d·(p·s ± q·r)²
```

So from a base solution `(p, q)` of `x² − d·y² = N` and a unit `(r, s)` of
`x² − d·y² = 1`, `(x, y) = (p·r ± d·q·s, p·s ± q·r)` is another solution of `= N`.

### 5.1 All solutions of `= N` from a fundamental one + the unit (recurrence form)

**Theorem.** Let `(x, y)` solve `x² − d·y² = N` and `(x₁, y₁)` be the minimal
positive solution of `x² − d·y² = 1`. Define

```
Xᵢ = 2·x₁·Xᵢ₋₁ − Xᵢ₋₂
Yᵢ = 2·y₁·Yᵢ₋₁ − Yᵢ₋₂
```

with initial conditions

```
(X₀, Y₀) = (x, y)
(X₁, Y₁) = (x·x₁ + y·y₁·d ,  x·y₁ + y·x₁)
```

Then **all** solutions of `x² − d·y² = N` in the class of `(x, y)` are `(Xᵢ, Yᵢ)`,
`i ∈ ℤ`. (Note the `2·x₁` / `2·y₁` coefficient — the trace of the fundamental unit.)

This is the recurrence-relation output form our spec wants for infinite solution sets:
one seed per class + this recurrence generates the whole class.

---

## 6. PQa algorithm — the reusable CF engine

Purpose: compute the continued-fraction expansion of a quadratic irrational
`ξ₀ = (P₀ + √d) / Q₀` and, as a by-product, generate solutions of `x² − d·y² = N`.
This is the engine that both the standard CF method and LMM sit on top of.

**Preconditions:** `P₀, Q₀, d` integers, `Q₀ ≠ 0`, `d > 0` non-square, and
`P₀² ≡ d (mod Q₀)`.

**Iteration** (`i ≥ 0`):

```
aᵢ    = ⌊ (Pᵢ + √d) / Qᵢ ⌋
Pᵢ₊₁  = aᵢ·Qᵢ − Pᵢ            /* NOTE sign: this is aᵢ·Qᵢ − Pᵢ */
Qᵢ₊₁  = (d − Pᵢ₊₁²) / Qᵢ
```

**Auxiliary convergent-style recurrences** (`i ≥ 0`):

```
Gᵢ = aᵢ·Gᵢ₋₁ + Gᵢ₋₂ ,   G₋₂ = −P₀, G₋₁ = Q₀
Bᵢ = aᵢ·Bᵢ₋₁ + Bᵢ₋₂ ,   B₋₂ = 1,   B₋₁ = 0
```

**Fundamental relation produced by PQa:**

```
Gᵢ² − d·Bᵢ² = (−1)ⁱ⁺¹ · Qᵢ₊₁ · Q₀
```

If you set `Q₀ = |N|` and reach an index `i` with `(−1)ⁱ⁺¹·Qᵢ₊₁ = N/|N|`
(i.e. `Qᵢ₊₁ = 1` with the right sign), then

```
Gᵢ² − d·Bᵢ² = (N·|N|)/|N| = N
```

so `(Gᵢ, Bᵢ)` is a solution of the generalized Pell equation.

**Termination:** run until either some `i ≥ 1` has `Qᵢ = ±1`, **or** the sequence
`aᵢ` completes its first period (state `(Pᵢ, Qᵢ)` repeats). No fixed iteration budget.

> `a₀, a₁, a₂, …` is the CF expansion of `ξ₀ = (P₀+√d)/Q₀ = [a₀; a₁, a₂, …]`.
> For the plain Pell case take `P₀ = 0, Q₀ = 1`, recovering §3.2 with `ξ₀ = √d`.

---

## 7. LMM (Lagrange–Matthews–Mollin) technique — general `N`

Goal: find one primitive representative from **each** equivalence class of solutions
to `x² − d·y² = N` (`gcd(x,y) = 1`, `d > 0` non-square). Full solution set = these
seeds composed with the Pell unit (§5.1).

**Procedure:**

1. **List `f > 0` with `f² | N`.** For each such `f`, set `m = N / f²`.
2. **Find all `z`** with `−|m|/2 < z ≤ |m|/2` and `z² ≡ d (mod |m|)`.
   (If none, the class for this `f` is empty.)
3. For each such `z`, run **PQa** with `P₀ = z`, `Q₀ = |m|`, `d = d`.
   Continue until either an `i ≥ 1` with `Qᵢ = ±1`, or the end of the first period
   of `aᵢ` (no such `i` exists in that period).
4. **If an `i` with `Qᵢ = ±1` is found**, set `r = Gᵢ₋₁`, `s = Bᵢ₋₁`:
   - If `r² − d·s² = m`: add `x = f·r`, `y = f·s` to the solution list.
   - Else `r² − d·s² = −m`:
     - If `t² − d·u² = −1` **has** a solution `(t, u)` (minimal positive):
       add `x = f·(r·t + s·u·d)`, `y = f·(r·u + s·t)`.
     - If `t² − d·u² = −1` has **no** solution: instead run PQa for **one more
       period**, then take `r = G_{i−1}`, `s = B_{i−1}` at the next `Qᵢ = 1` and add
       `x = f·r`, `y = f·s`.
5. Solutions produced are **primitive** because `gcd(r, s) = 1`.

> LMM is "the main method for solving the generalized Pell equation." It is slightly
> more involved than the plain CF method for `= 1`, but it uniformly handles any `N`,
> including `|N| ≥ √d` where the naive convergent scan (which only captures
> `|N| < √d`, see §8) fails.

---

## 8. Where the plain convergent scan is valid

**Theorem (Niven et al. 1991).** If `0 < N < √d` and `(P, Q)` solves
`x² − d·y² = N`, then `P/Q` is a convergent of √d.

**Theorem (Kumundury & Romero 1998).** If `|N| < √d` and `(u, v)` is a positive
solution with `gcd(u,v)=1`, then `u/v` equals some convergent `hₙ/kₙ` of √d.

So: **for `|N| < √d`, scanning convergents of √d finds every primitive solution.**
For `|N| ≥ √d` the convergent scan is insufficient — use PQa/LMM (§6–7).
This bounds exactly when the cheap method our current code uses is even applicable.

---

## 9. Solvability criteria / bounds (context)

- **Necessary condition (Matthews 2000):** for `x² − d·y² = N` solvable with
  `gcd(x,y)=1`, the congruence `u² ≡ d (mod |N|)` must be solvable. (This is the
  local test our `test_solubility` already approximates prime-by-prime.)
- **Nagell (1951) fundamental-solution bounds** — for `(a,b)` fundamental of
  `a² − d·b² = N` and `(a₁,b₁)` least positive of `a²−d·b²=1`:

  ```
  N > 0:   0 ≤ b ≤ √( N·(a₁−1) / (2d) )
  N < 0:   √( |N|/d ) ≤ b ≤ √( |N|·(a₁+1) / (2d) )
  ```

- **Brute-force search bounds (Mollin 1998, LeVeque 1956)** — search `y` in:

  ```
  N > 0:   0        ≤ y ≤ √( N·(t−1) / (2d) )
  N < 0:   √(|N|/2) ≤ y ≤ √( |N|·(t+1) / (2d) )
  ```

  where `(t, u)` is the smallest solution of (2); accept `y` when `N + d·y²` is a
  perfect square, then `x = √(N + d·y²)`.

> ⚠️ **Project constraint:** the user explicitly rejects bounded brute-force search
> for *final solutions*. §9 bounds are recorded for completeness only. The algebraic,
> self-terminating route for us is: CF/PQa period detection (§3–4, §6) for seeds,
> then the recurrences of §4.1 / §5.1 to generate the infinite families.

---

## 10. Takeaways for `diophantine_solver.mac`

1. **Replace fixed `max_terms`.** Drive `_pell_fundamental` off the complete-quotient
   state machine (§3.2): iterate `(Pₖ, Qₖ, aₖ)` and build convergents `(hₖ, kₖ)`;
   return the first convergent with `hₖ² − d·kₖ² = 1`. Detect period closure
   (`Qₖ = 1` for `k ≥ 1`, or `aₖ = 2a₀`, or `(Pₖ,Qₖ)` repeat) as the guaranteed
   stopping point — no 200/1000 budget, no possibility of a false "not found."
2. **Negative Pell `= −1`** falls straight out of the same scan (§4): solvable iff the
   period `r` is odd, with the seed at convergent index `r − 1`.
3. **Generalized hyperbolic `x² − d·y² = N`** (Tasks 9–10): use PQa (§6) with
   `Q₀ = |N|` for `|N| < √d`, and full LMM (§7) for the general case; emit one seed
   per class plus the §5.1 recurrence.
4. **Local solubility** (`test_solubility`) is backed by Matthews' `u² ≡ d (mod |N|)`
   necessary condition (§9).
