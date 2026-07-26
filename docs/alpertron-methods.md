# Alpertron — Methods to Solve Quadratic Diophantine Equations

> **Source:** Dario Alejandro Alpern, *"Methods to solve quadratic Diophantine
> equations"*, https://www.alpertron.com.ar/METHODS.HTM (last modified 2016-05-02).
> Hyperbolic recurrence method credited to Iain Davidson.
>
> **Why this doc exists:** the design spec and original plan cite Alpertron as the
> "primary algorithm source" but never recorded *what* was taken from it — which is
> how the original plan drifted into a brute-force seed search while labeling it
> "Alpertron" (see the SUPERSEDED banner in `2026-07-22-diophantine-solver-impl.md`).
> This is the faithful extraction, with every formula transcribed from the page and
> Alpertron's own equation numbers `(n)` preserved. Section 13 reconciles it with
> our PQa/LMM plan (`docs/pell-algorithms-jetir2202033.md`).
>
> **Notation:** Alpertron uses uppercase `A,B,C,D,E,F` for `Ax²+Bxy+Cy²+Dx+Ey+F=0`.
> Our library uses lowercase `[a,b,c,d,e,f]` — they map 1:1. `Δ = B²−4AC`.

---

## 1. Classification by Δ = B² − 4AC

| Case | Condition | Figure | Solution set |
|------|-----------|--------|--------------|
| **Linear** | `A=B=C=0` | line | parametric family or none |
| **Simple hyperbolic** | `A=C=0, B≠0` | hyperbola / two axis-parallel lines | finite (divisor enumeration) |
| **Elliptic** | `Δ < 0` | ellipse | **finite** (bounded, exact) |
| **Parabolic** | `Δ = 0` | parabola / parallel lines | infinite or none |
| **Hyperbolic** | `Δ > 0`, not a square-form degenerate | hyperbola | infinite or none |

The names describe the real-solution figure in the xy-plane; the integer solutions are
isolated points on it.

---

## 2. Linear case: A = B = C = 0

Equation `Dx + Ey + F = 0`.

- `D=0, E=0`: solutions iff `F=0` (then all `(x,y)`).
- `D=0, E≠0`: `y = −F/E`, `x` any integer; solvable iff `E | F`.
- `D≠0, E=0`: `x = −F/D`, `y` any integer; solvable iff `D | F`.
- `D≠0, E≠0`: let `g = gcd(D,E)`. Solvable iff `g | F`. Divide by `g` → `dx + ey = −f`
  with `gcd(d,e)=1`. Extended Euclid gives `u',v'` with `d·u' + e·v' = ±1`. General
  solution (`t` any integer):

  ```
  x = e·t ± f·u'
  y = −d·t ± f·v'
  ```

**Example 1** — `10x + 84y + 16 = 0`: `g=2`, divide → `5x+42y+8=0`; Euclid gives
`17·5 + (−2)·42 = 1`; ×(−8): `(−136)·5 + 16·42 = −8`. Solution `x = −136 + 42t`,
`y = 16 − 5t`.

---

## 3. Simple hyperbolic case: A = C = 0, B ≠ 0

`Bxy + Dx + Ey + F = 0`. Multiply by `B` and complete the product:

```
(Bx + E)(By + D) = DE − BF
```

- **`DE − BF = 0`** (two axis-parallel lines): solutions at `x = −E/B` (if `B | E`,
  `y` any integer) or `y = −D/B` (if `B | D`, `x` any integer).
- **`DE − BF ≠ 0`** (hyperbola): for each divisor `dᵢ` of `DE − BF` (positive and
  negative):

  ```
  x = (dᵢ − E) / B
  y = ((DE − BF)/dᵢ − D) / B
  ```

  Keep only integer `(x,y)`.

**Example 2** — `2xy + 5x + 56y + 7 = 0`: `(2x+56)(2y+5) = 266`. Enumerate the 16
divisors `±{1,2,7,14,19,38,133,266}`; **8** give integer pairs, e.g. `d=2 → (−27,64)`,
`d=−2 → (−29,−69)`, `d=14 → (−21,7)`, `d=38 → (−9,1)`, `d=266 → (105,−2)`, …

---

## 4. Elliptic case: Δ < 0  (finite, exact bound)

The ellipse is closed, so solutions are finite. Solve the equation as a quadratic in `y`:

```
Cy² + (Bx + E)y + (Ax² + Dx + F) = 0
y = [ −(Bx + E) ± √( (Bx+E)² − 4C(Ax²+Dx+F) ) ] / (2C)      (*)
```

`y` is real only between the left/right extremes of the ellipse, where the radicand is
zero. Setting it to zero gives the **exact** x-range:

```
(B² − 4AC)x² + 2(BE − 2CD)x + (E² − 4CF) = 0
```

If its roots are not real → no solutions. Otherwise `x` ranges over the integers between
the two roots; substitute each into `(*)` and keep those giving integer `y`.

> **This is not a heuristic search box.** The bound is the true geometric extent of the
> ellipse — a finite, exact, algebraically-derived interval. It is the legitimate way to
> enumerate *all* solutions of a definite form and is what the design spec means by
> "algebraic discriminant-bounded enumeration." It is categorically different from the
> brute-force grid the original hyperbolic plan used for *seeds*.

**Example 3** — `42x² + 8xy + 15y² + 23x + 17y − 4915 = 0`: `Δ = 64 − 2520 = −2456`.
Bound eq `−2456x² − 1108x + 295189 = 0` → roots `−11.19…, 10.74…`, so check `x ∈ [−11,10]`.
Only `x = −11` gives integer `y = −1`. Single solution `(−11,−1)`.

---

## 5. Parabolic case: Δ = 0  (B² = 4AC)

Let `g = gcd(A,C)`, `a = A/g ≥ 0`, `c = C/g ≥ 0`. From `b² = 4ac` with `gcd(a,c)=1`,
both `a` and `c` are perfect squares. The quadratic part is a perfect square, so with
`u = √a·x + √c·y` (sign of the `√c` term chosen to match `B/A`), the equation collapses
to a form **linear in the leftover variable**:

```
g·u² + D'·u + (E' − D')·y + F = 0      ⇒   (D' − E')·y = g·u² + D'·u + F
```

(`D', E'` are the images of `D, E` under the `u`-substitution; take their exact form from
the source — HTML export mangles the `√a, √c` factors.)

- **`D' − E' = 0`** (two parallel lines): integer roots `u` of `g·u² + D'·u + F = 0`,
  then solve `√a·x + √c·y = u` by the linear method (§2).
- **`D' − E' ≠ 0`** (parabola): find each `uᵢ` in `0 ≤ u < |D'−E'|` with
  `(D'−E') | (g·uᵢ² + D'·uᵢ + F)`. Each gives a **quadratic-in-`t` parameterization**
  (`u = uᵢ + (D'−E')t`):

  ```
  x = g(E'−D')t² − (E' + 2g·uᵢ)t − (g·uᵢ² + E'·uᵢ + F)/(D'−E')
  y = g(D'−E')t² + (D' + 2g·uᵢ)t + (g·uᵢ² + D'·uᵢ + F)/(D'−E')
  ```

**Example 4** — `8x² − 24xy + 18y² + 5x + 7y + 16 = 0`: `Δ=0`; `g=2, a=4, c=9`,
`√a=2, √c=−3` (since `B/A<0`); `D'−E' = −29`; residues `u ∈ {2,4}` mod 29. For `u=2`:
`x = −174t² − 17t − 2`, `y = −116t² − 21t − 2`. For `u=4`: `x = −174t² − 41t − 4`,
`y = −116t² − 37t − 4`. (Note the parabolic family is quadratic in `t`, not a linear
recurrence — different output shape from the hyperbolic case.)

---

## 6. Hyperbolic case: Δ > 0

Four sub-parts: homogeneous solutions, homogeneous recurrence, general reduction,
general recurrence.

### 6.1 Homogeneous equation `Ax² + Bxy + Cy² + F = 0`

Multiply by `4A` and complete the square:

```
(2Ax + By)² − (B² − 4AC)y² = −4AF
(2Ax + (B+√Δ)y)(2Ax + (B−√Δ)y) = −4AF
```

**Sub-case Δ = k² (perfect square).** The two factors are linear over ℤ. For each divisor
`uᵢ` of `−4AF`:

```
2Ax + (B+k)y = uᵢ
2Ax + (B−k)y = −4AF / uᵢ
⇒  y = (uᵢ + 4AF/uᵢ) / (2k)
   x = (uᵢ − (B+k)y) / (2A)
```

Discard non-integer `(x,y)`.

**Sub-case Δ not a perfect square.** First factor out `gcd(A,B,C)` (if `F` isn't a
multiple of it, no solutions). Two regimes by size of `F`:

> This step was **omitted from the library** for the whole of the Legendre rewrite, and
> `−4x² − 4xy + 2y² − 2 = 0` (a solution is `(0,1)`) escaped the public entry point as a
> `%form_unimodular_sub` exhaustion error: with one prime dividing `A`, `B`, `C` and `F`
> alike, all three T-reduction rungs are unavailable and the search correctly finds no
> change of basis. `%solve_hyperbolic_legendre` now applies it — to the **homogenized**
> form `aX²+bXY+cY² = n`, not the affine equation, because homogenization has already
> absorbed `d,e,f` into `n` and so the reduction never has to ask whether `gcd(A,B,C)`
> divides `d` or `e`. The reduced form carries its own discriminant `Δ/g²` through the
> class-root and seed stages; the automorph, the affine shift and the lift divisor stay
> on the original coefficients.

- **`4F² < Δ`:** every solution is among the **convergents of the continued fraction of a
  root of `At² + Bt + C = 0`** (the form's own quadratic irrational `(−B±√Δ)/(2A)`). The
  CF is periodic; test each convergent `(pₙ, qₙ)` against the form. Solutions are infinite
  or none.

- **`4F² ≥ Δ`:** reduce via `gcd`. Put `G = gcd(x,y)`, `x=Gu, y=Gv`; then `G² | F` and
  `Au² + Buv + Cv² + F/G² = 0` `(1)`. Solve the primitive (`gcd(u,v)=1`) equation, then
  scale back. For the primitive equation set `x = sy − Fz` `(2)`; substituting gives

  ```
  −(As² + Bs + C)·y²/F + (2As + B)·y·z − A·F·z² = 1      (3)
  ```

  Determine each `s`, `0 ≤ s < |F|`, with `As² + Bs + C ≡ 0 (mod F)`. For each, expand the
  CF of the roots of `−(As²+Bs+C)t²/F + (2As+B)t − AF = 0`, read `(y,z)` from convergents,
  recover `x = sy − Fz`. If no convergent works, that `s` yields nothing.

  Congruence fallbacks (needed when the reduction above degenerates):
  - if `gcd(A,F) > 1` but `gcd(C,F) = 1`: use `y = sx − Fz` `(4)` and
    `−(Cs²+Bs+A)x²/F + (2Cs+B)xz − CFz² = 1` `(5)`, with `Cs²+Bs+A ≡ 0 (mod F)`.
  - if both `gcd(A,F) > 1` and `gcd(C,F) > 1`: apply a unimodular change of variables
    `x = iX+jY, y = mX+nY` with `in − jm = 1` `(6)`; new coefficients
    `a = Ai²+Bim+Cm²` `(9)`, `b = 2Aij+Bin+Bjm+2Cmn` `(10)`, `c = Aj²+Bjn+Cn²` `(11)`;
    choose `i,m` (coprime) so `a` is coprime to `F` via the pseudocode:
    ```
    for i = 0 to |F|-1:
      for m = 0 to i+1:
        if gcd(i,m)=1:
          k = A·i² + B·i·m + C·m²
          if gcd(k,F)=1: stop
    ```
    then get `j,n` from `(6)` by the linear method, solve in `(X,Y)`, map back with `(7)`.

  > ⚠️ **The two fallback conditions above read `gcd(A,B,F)` and `gcd(B,C,F)` in an
  > earlier revision of this file, and the library was built on it** — the shipped
  > `%solve_hyperbolic_legendre` gated its primary and dual T-reduction rungs on
  > `gcd(a,b,n')=1` / `gcd(b,c,n')=1` and silently lost whole solution classes.
  > The correct predicate is on the **leading coefficient alone**: `x = sy − Fz` can
  > represent a primitive `(x,y)` only when `gcd(y,F)=1`, and for primitive `(x,y)` a
  > prime dividing both `F` and `y` forces `p | Ax²`, hence `p | A`. `B` never enters.
  > Reproducer: `2x² + xy − 2y² + 4 = 0` has `gcd(A,B,F) = gcd(2,1,−4) = 1`, so the wrong
  > gate admits the primary rung, but `gcd(A,F) = 2` and that rung with `s=2` can only
  > emit `x = 2y + 4k` — every odd-`x` orbit is unreachable. It returned 2 of the 6
  > classes. Note the pseudocode for the third fallback already tests `gcd(k,F)=1` on the
  > new leading coefficient alone, i.e. it was always consistent with the corrected form.

**Parity of the period (crucial for completeness):** the form value alternates sign along
convergents, so entries repeat after an **even** number of convergents. Consider **one
period if the period length is even, two periods if it is odd** (homogeneous case).

### 6.2 Homogeneous recurrence (fundamental automorph)

If `(p,q)` solves `Ax²+Bxy+Cy² = M` and `(r,s)` solves the **automorph equation**

```
r² + B·r·s + A·C·s² = 1                                    (28)
```

then `Xₙ₊₁ = P·Xₙ + Q·Yₙ`, `Yₙ₊₁ = R·Xₙ + S·Yₙ` with

```
P = r          (24)
Q = −C·s       (25)
R = A·s        (26)
S = r + B·s    (27)
```

carries one solution to the next in the same class. `(r,s)` is found by the same CF
machinery — it is the fundamental solution of the automorph equation `(28)`.

### 6.3 General equation `Ax² + Bxy + Cy² + Dx + Ey + F = 0`

Multiply by `4A` and complete the square in `x`:

```
(2Ax + By + D)² + (4AC − B²)y² + (4AE − 2BD)y + (4AF − D²) = 0
```

Let `x₁ = 2Ax + By + D` and `g = gcd(4AC − B², 2AE − BD)`. Multiplying by `(4AC−B²)/g`
and completing the square in `y` gives a **two-variable Pell-type form**:

```
((4AC − B²)/g)·x₁² + g·y₁² + 4A(4ACF − AE² − B²F + BDE − CD²)/g = 0
```

where

```
y₁ = ((4AC − B²)/g)·y + (2AE − BD)/g
```

Since `4AC − B² = −Δ`, this is `(−Δ/g)·x₁² + g·y₁² = −(const)` — a generalized Pell
equation in `(x₁, y₁)`, solved by §6.1's machinery. Recover `x` from
`x = (x₁ − By − D)/(2A)` and `y` from `y₁`.

### 6.4 General recurrence (with shift)

Solutions follow `Xₙ₊₁ = P·Xₙ + Q·Yₙ + K`, `Yₙ₊₁ = R·Xₙ + S·Yₙ + L`, with `P,Q,R,S`
from `(24)–(27)` and shift constants (`(r,s)` the automorph of `(28)`):

```
K = [ D·(B·Q − 2C(1−S)) + E·(B(1−P) − 2C·R) ] / (4AC − B²)
L = [ D·(B(1−S) − 2A·Q) + E·(B·R − 2A(1−P)) ] / (4AC − B²)
```

which simplify (using `P = r`, `S = r + Bs`) to:

```
K = [ C·D·(P + S − 2) + E·(B − B·r − 2AC·s) ] / (4AC − B²)
L = [ D·(B − B·r − 2AC·s) + A·E·(P + S − 2) ] / (4AC − B²) + D·s
```

**Integrality of the shift is not guaranteed for the fundamental automorph.** Three
fallbacks, in order:

1. If `K,L` are non-integer, retry with `(−r, −s)` — also a solution of `(28)` (Example 6
   uses this).
2. If still non-integer, use the **second automorph** `(r₁, s₁)`:
   ```
   r₁ = r² − A·C·s²          s₁ = 2·r·s + B·s²
   P₁ = r₁                    Q₁ = −C·s₁
   R₁ = A·s₁                  S₁ = r₁ + B·s₁ = r² + 2Brs + (B²−AC)s²
   K₁ = −C·D·s² − E·r·s       L₁ = D·s·(r + B·s) − A·E·s²
   ```
   giving the full recurrence `(40)–(41)`:
   ```
   Xₙ₊₁ = (r²−ACs²)·Xₙ − C·s(2r+Bs)·Yₙ − C·D·s² − E·r·s
   Yₙ₊₁ = A·s(2r+Bs)·Xₙ + [r²+2Brs+(B²−AC)s²]·Yₙ + D·s(r+Bs) − A·E·s²
   ```
   (Example 7 uses this.) There is always a recurrence via some automorph power.

**Parity (general case):** compute **two full periods if the period length is even, four
if it is odd** (double the homogeneous requirement).

**Example 6** — `3x²+13xy+5y²+Dx+Ey+F=0`, automorph `r²+13rs+15s²=1` fundamental
`(r,s)=(−8351, 6525)`. `4AC−B² = −109`; the fundamental gives non-integer `K,L`, but
`(−r,−s)=(8351,−6525)` gives `P=8351, Q=32625, R=−19575, S=−76474`, `K=3125D−800E`,
`L=−7325D+1875E`. For `3x²+13xy+5y²−11x−7y−92=0` (so `D=−11, E=−7`): `K=−28775, L=67450`,
recurrence `Xₙ₊₁=8351Xₙ−32625Yₙ−28775`, `Yₙ₊₁=−19575Xₙ+76474Yₙ+67450`; from seed
`(2,3)` → `(85802, −201122)` → `(−5845101523, 13701097128)`.

**Example 7** — `3x²+14xy+6y²+Dx+Ey+F=0`, automorph `r²+14rs+18s²=1` fundamental
`(−391,273)`; both `(r,s)` and `(−r,−s)` give non-integer shift (`4AC−B²=−124`), so the
**second automorph** is required: `r₁=−1188641, s₁` via `(40)–(41)` gives
`P₁=−1188641, Q₁=−4979520, R₁=2489760, S₁=10430239`, `K₁=−106743D+447174E`,
`L₁=936663D−223587E`. For `3x²+14xy+6y²−17x−23y−505=0` (`D=−17,E=−23`):
`Xₙ₊₁=−1188641Xₙ−4979520Yₙ+5146869`, `Yₙ₊₁=2489760Xₙ+10430239Yₙ−10780770`; seed
`(4,7)` → `(−34464335, 72189943)` → `(−318505538201756, 667150425396007)`.

**Example 5** — `18x²+41xy+19y²−24=0` (homogeneous, `Δ=313` non-square): illustrates the
`x = sy − Fz` reduction with `s=19` (`18·19²+41·19+19 ≡ 0 mod 24`), the CF of the form
roots `(±√313−…)/…`, the sign-alternation over a period of 19, and the `f²|F` scaling
(`2²|24` → also solve `…−6=0` and scale by 2). Produces multiple fundamental solutions per
class, e.g. `(−7,11)`, `(13021954967961017, −7987322433784501)`, and their negations.

---

## 7. Modular / congruence backbone

The congruence `As² + Bs + C ≡ 0 (mod |F|)` (or its `y = sx − Fz` dual
`Cs² + Bs + A ≡ 0`) is the **necessary condition** that gates the whole hyperbolic
non-square branch: a primitive solution exists only for `s` satisfying it, and
`x = sy − Fz` (resp. `y = sx − Fz`) is the reduction those `s` drive. This is the same
role Matthews' `u² ≡ d (mod |N|)` plays in the JETIR/LMM route (doc §9 there).

---

## 8. Reconciliation with our PQa/LMM plan

Alpertron and the JETIR paper solve the **same** hyperbolic problem by two routes that
agree on the essentials and differ in one implementation choice:

| Aspect | Alpertron (this doc) | JETIR / our plan (`…-hyperbolic-solver-impl.md`) |
|--------|----------------------|--------------------------------------------------|
| Seeds | CF of the **form root** `At²+Bt+C=0`, `x=sy−Fz` reduction, convergents | **LMM** on `x²−D·y²=N` via **PQa** |
| Recurrence | automorph `(r,s)` of `r²+Brs+ACs²=1` → matrix `(24)–(27)` | fundamental unit of `x²−D·y²=1` → matrix `[[u₁,Dv₁],[v₁,u₁]]` |
| General case | reduce with `x₁=2Ax+By+D`; shift `K,L` in original coords `(6.4)` | reduce with `U=2Dy+…, V'=4ax+…`; recover via `linsolve` |
| Termination | CF period (even→1, odd→2 periods; general: 2/4) | CF period detection (self-terminating) |
| Bounded search? | **No** (elliptic bound is the exact ellipse extent) | **No** |

**Key correction to the record:** Alpertron uses **no brute-force search** for hyperbolic
seeds. Its only bounded loops are (a) the elliptic x-range, which is the *exact* finite
extent of a closed curve, and (b) the small `i,m` coprimality search in the degenerate
`gcd(A,B,F)>1 ∧ gcd(B,C,F)>1` fallback, bounded by `|F|`. The brute-force `[−bound,bound]²`
grid in the original plan's `%find_pell_seeds` was that plan's own shortcut, **not**
Alpertron's method.

**Two automorph conventions — do not confuse them:**
- Alpertron's form automorph solves `r² + B·r·s + A·C·s² = 1` `(28)`.
- Our plan's recurrence uses the Pell **unit** of `x² − D·y² = 1` (`D = Δ`).

`(28)` corresponds to `t² − Δ·u² = 4` scaled (`r=(t−Bu)/2, s=u`), and it is the correct
one. **They are not interchangeable, not even for `A=1, B=0`.** With `A=1, B=0` we have
`Δ = −4C`, so `C = −Δ/4` and `(28)` reads `r² − (Δ/4)·s² = 1` — the Pell unit of **`Δ/4`,
not of `Δ`**. The two agree as field elements only when the fundamental unit of `Δ/4` has
an *even* `√(Δ/4)` coefficient (`Δ/4 = 2`: `3+2√2 = 3+√8` ✓; `Δ/4 = 5`: `9+4√5 = 9+2√20`
✓) and disagree when it is odd, where the `x²−Δy²=1` unit is its **square** (`Δ/4 = 3`:
`2+√3` vs `7+4√3`; `Δ/4 = 7`: `8+3√7` vs `127+48√7`). For `Δ ≡ 5 (mod 8)` the gap is a
**cube**.

> ⚠️ **An earlier revision of this paragraph claimed `C = −D` and concluded `(28)` was
> "exactly the Pell unit" for `A=1, B=0`. That was wrong, and the library was built on
> it** — the pre-Legendre `%solve_hyperbolic` used `_pell_fundamental(D)` (`t²−Du²=1`)
> and therefore walked a proper subgroup of the automorphism group, emitting 2×, 3× or 6×
> more solution classes than exist. **This is FIXED**: `%solve_hyperbolic_legendre` takes
> its generator from `%pell_unit_4` (`t²−Δu²=4`) via `%form_automorph`, which implements
> `(28)` directly for general `A,B`, with the shift-integrality ladder. **And for
> non-primitive forms it is `t²−(Δ/cg²)u²=4`, `cg = gcd(A,B,C)`** — the same slip one
> level down, since scaling a form preserves its automorphism group but reparametrises it;
> anchoring on Δ reaches only the elements whose primitive `u` is divisible by `cg`
> (TODO item 8, now resolved). Measured overshoot
> tables, the affected spec cases, and the ladder are in
> [`hyperbolic-interesting-details.md`](hyperbolic-interesting-details.md) §3–§6, and read
> as history, not as a description of the shipped code.

A full `A,B≠0` implementation must use `(28)` directly. `%form_automorph` now does, so
the earlier restriction to an `A=1, B=0` anchor is lifted — cross-term forms are handled.

**Design option worth weighing:** Alpertron expands the CF of the **form's own root**
`(−B±√Δ)/(2A)` and reads convergents of the form directly — it never scales up to a
`U²−D·V'²=M` with the `4A·Δ` blow-up our reduction incurs. If the `linsolve`-based recovery
in our plan proves awkward for `A≠1` or `B≠0`, adopting Alpertron's direct-form-CF approach
(§6.1) is the cleaner generalization and keeps coefficients small.

**What Alpertron adds that our JETIR doc lacks:** the elliptic finite-bound method (§4),
the parabolic quadratic-in-`t` parameterization (§5), the perfect-square-Δ factorization
(§6.1), and the general shift constants `K,L` with the second-automorph fallback (§6.4).
These cover the still-unimplemented Sections G (elliptic) and H (parabolic) of the library.
