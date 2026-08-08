# Hyperbolic solver — verified details about seeds, recurrences and orbits

Findings established while investigating why `y² − 13xy − 4y + 5x² − 4x − 15`
does not finish ([`TODO.md`](TODO.md) item 6). They turned out to reach further
than the performance complaint: the solver's *class count* is wrong (too large)
on some inputs, and the shipped enumerator cannot reach half of every orbit.

**Every numeric claim below was computed, not derived on paper.** Where a claim
is a prediction rather than a measurement it says so explicitly.

Reference equations used throughout:

| name | equation | `[a,b,c,d,e,f]` | `D = b²−4ac` |
|---|---|---|---|
| **anchor** | `−3x² + xy + y² + 2x − y + 1` | `[−3,1,1,2,−1,1]` | 13 |
| **149-case** | `5x² − 13xy + y² − 4x − 4y − 15` | `[5,−13,1,−4,−4,−15]` | 149 |

The 149-case is the one that does not finish; the anchor is the suite's
regression anchor (`test_diophantine_solver.mac`, `test_anchor_case`).

---

## 1. One seed per orbit is the right output shape

An orbit under the recurrence is **bi-infinite**, and every solution of a given
class lies on it. So the minimal description is one seed per orbit plus one
recurrence — everything else is generated.

Brute force over `|x| ≤ 200000` finds exactly **11** solutions of the anchor,
and all 11 are a single orbit, symmetric about `[1,0]`:

```
… [−47523,−61912] [4357,5676] [−399,−520] [37,48] [−3,−4] [1,0] [−3,8] [37,−84] [−399,920] [4357,−10032] [−47523,109436] …
```

The solver currently emits **6 classes** for this equation. Those six seeds are
six *consecutive points of that one orbit* (positions −1 … 4). It is not a
completeness bug — it is a minimality bug. See §4 for the cause.

## 2. "Two recurrences" in Alpertron's output is one recurrence and its inverse

[`alpertron-example-1.md`](alpertron-example-1.md) ends with two recurrences,
which reads like two independent families. It is not. For the 149-case:

```
A1 = [[−3844,  305],   s1 = [−1360, −540]      ("Recursive solutions:")
      [−1525,  121]]
A2 = [[  121, −305],   s2 = [ −140,−1760]      ("and also:")
      [ 1525,−3844]]
```

Verified: `A1 · A2 = I`, and `−A2⁻¹·s2 = [−1360, −540] = s1` exactly. So `A1` is
the **affine inverse** of `A2`. Alpertron prints it so the reader can walk
backward without inverting a matrix. **One recurrence per equation holds.**

Likewise its four printed points are 2 seeds plus one forward image each:
`f([9,3]) = [34,433]` and `f([34,13]) = [9,118]`. The genuine seeds are the two
summary lines, `(9,3)` and `(34,13)`. Brute force confirms: 8 solutions in
`|x| ≤ 300000`, falling into exactly those 2 orbits.

## 3. Two automorph conventions — ours is the wrong one for the general form

This is documented as a hazard in
[`alpertron-methods.md`](alpertron-methods.md) §8 ("Two automorph conventions —
do not confuse them"). The library fell into it.

- `_pell_fundamental(D)` (`diophantine_solver.mac:394`) solves **`t² − Du² = 1`**.
- The form automorph is the fundamental solution of
  **`r² + b·r·s + a·c·s² = 1`**, equivalently **`t² − Du² = 4`** via
  `r = (t − bu)/2`, `s = u`.

They coincide when `a=1, b=0` *and* `D`'s unit happens to be expressible with
integer coefficients over `√D`. Otherwise the `=1` unit is a **power** of the
true automorph, and the solver walks a proper subgroup — producing extra classes
and needlessly large numbers.

Measured, by minimal `u > 0`:

| `D` | `D mod 8` | `t²−Du²=1` | `t²−Du²=4` | `2×(=1)` | overshoot |
|---|---|---|---|---|---|
| 5 | 5 | `(9,4)` | `(3,1)` | `(18,8)` | **×3** |
| 8 | 0 | `(3,1)` | `(6,2)` | `(6,2)` | ×1 |
| 12 | 4 | `(7,2)` | `(4,1)` | `(14,4)` | **×2** |
| 13 | 5 | `(649,180)` | `(11,3)` | `(1298,360)` | **×3** |
| 17 | 1 | `(33,8)` | `(66,16)` | `(66,16)` | ×1 |
| 20 | 4 | `(9,2)` | `(18,4)` | `(18,4)` | ×1 |
| 21 | 5 | `(55,12)` | `(5,1)` | `(110,24)` | **×3** |
| 28 | 4 | `(127,24)` | `(16,3)` | `(254,48)` | **×2** |
| 29 | 5 | `(9801,1820)` | `(27,5)` | `(19602,3640)` | **×3** |
| 33 | 1 | `(23,4)` | `(46,8)` | `(46,8)` | ×1 |
| 41 | 1 | `(2049,320)` | `(4098,640)` | `(4098,640)` | ×1 |
| 149 | 5 | `(25801741449, 2113761020)` | `(3723,305)` | — | **×3** |

Exact power relations (verified by `ratsimp`):

```
((11   + 3  ·√13 )/2)³ = 649         + 180        ·√13
((3723 + 305·√149)/2)³ = 25801741449 + 2113761020·√149
```

**Mechanism.** The true automorph is the fundamental unit of the relevant order;
the `=1` unit is its first power with integer coefficients over `√D`.

- `D ≡ 5 (mod 8)` ⇒ overshoot **×3**. A half-integer unit `(t+u√D)/2` with `t,u`
  both odd exists (possible only when `D ≡ 5 mod 8`, since `t²−Du² ≡ 1−D ≡ 4
  mod 8` forces it), and cubing is the first power that clears the denominator —
  squaring does not: `((11+3√13)/2)² = (119+33√13)/2`, still halved.
- `D ≡ 0,4 (mod 8)` ⇒ `D = 4D'`, and `t²−Du²=4` reduces to `t²−D'u²=1`.
  Overshoot is **×2** when that unit's `√D'` coefficient is odd (`D'=3`: `2+√3`;
  `D'=7`: `8+3√7`), and **×1** when it is even (`D'=2`: `3+2√2 = 3+√8`;
  `D'=5`: `9+4√5 = 9+2√20`).

**There is no simple congruence test — it must be computed.** That is the
practical takeaway.

### Reaching the `=4` unit with existing machinery

No new continued-fraction code is needed. `%pqa(1, 2, D)` is legal for every odd
`D` (its precondition `P₀² ≡ D (mod Q₀)` is `1 ≡ D mod 2`), and its `[G_i, B_i]`
columns hit norm `±4`:

| `D` | `%pqa(1,2,D)` hits `(G,B,G²−DB²)` |
|---|---|
| 13 | `(3,1,−4)`, `(11,3,+4)` |
| 149 | `(61,5,−4)` only |

When the hit has norm **−4**, square it: `t' = (t² + Du²)/2`, `u' = t·u`.
Verified for `D=149`: `(61,5) → (3723, 305)`. For even `D`, use `2×` the
`t²−Du²=1` solution.

## 4. Why the anchor emits 6 classes — two independent multipliers

The emitted matrix for the anchor is
`[[608761, −467280], [−1401840, 1076041]]`, shift `[−90360, 208080]`.

With `Me = [[−4,3],[9,−7]]` (the true automorph, §5), verified exactly:

```
Me^^6 = [[608761, −467280], [−1401840, 1076041]]
trace(Me^^k), k=1..6 :  −11, 119, −1298, 14159, −154451, 1684802
trace(emitted)       :                                   1684802
```

So the solver walks **ε⁶**. One orbit split by index 6 = 6 classes. Two causes,
each independently fixable:

| factor | cause |
|---|---|
| **×3** | `_pell_fundamental(13) = (649,180) = ε³` — the `=1`/`=4` confusion of §3. |
| **×2** | `%hyp_recurrence` (`diophantine_solver.mac:1066`) has a k-loop, `while not %mat_all_integer(Ak) ... Ak : Aff^^k`, that **squares** the map when the affine shift is not integral. |

The squaring is the wrong first response. Alpertron's documented fallback ladder
([`alpertron-methods.md`](alpertron-methods.md) §6.4) is `(r,s)` → `(−r,−s)` →
second automorph. Negating is free and often sufficient:

| automorph | `(r,s)` | matrix | shift `[K,L]` |
|---|---|---|---|
| ε | `(4,3)` | `[[4,−3],[−9,7]]` | fractional |
| ε | `(−4,−3)` | `[[−4,3],[9,−7]]` | **`[1,−1]`** ✔ |
| ε³ | `(469,360)` | `[[469,−360],[−1080,829]]` | fractional |
| ε³ | `(−469,−360)` | `[[−469,360],[1080,−829]]` | **`[70,−160]`** ✔ |

Both ε and ε³ admit an integral shift *at the negated sign*. The current code
tries only one sign, so it squares — and from a base that was already ×3 too big.

**The correct rule is therefore not "use the fundamental automorph" but "use the
smallest power of the fundamental automorph whose §6.4 shift is integral,
trying both signs at each power."** §6 shows a case where that power really is
greater than 1.

## 5. The §6.4 shift formula reproduces Alpertron exactly

With `P=r`, `Q=−c·s`, `R=a·s`, `S=r+b·s`, `den = 4ac−b²`, `tr₂ = P+S−2`,
`w = b − b·r − 2ac·s`:

```
K = (c·d·tr₂ + e·w) / den
L = (d·w + a·e·tr₂) / den + d·s
```

For the 149-case all four sign combinations of `(r,s) = (±121,±305)` /
`(±3844,±305)` were evaluated. Exactly two are integral, and they are precisely
Alpertron's two published recurrences:

| `(r,s)` | matrix | `[K,L]` |
|---|---|---|
| `(121, 305)` | `[[121,−305],[1525,−3844]]` | `[−140,−1760]` — Alpertron "and also" |
| `(−3844,−305)` | `[[−3844,305],[−1525,121]]` | `[−1360,−540]` — Alpertron primary |
| `(−121,−305)` | — | `[20740/149, 262056/149]` ✗ |
| `(3844, 305)` | — | `[202520/149, 80276/149]` ✗ |

`r² + b·r·s + a·c·s² = 1` was checked for `(121,305)`. Note the two integral rows
are inverses of each other (§2), so this is one recurrence, found twice.

## 6. Which spec cases actually change — measured

Class counts by brute-force orbit counting (all solutions in the stated box,
grouped under the given affine map):

| case | equation | `D` | old | new | changes |
|---|---|---|---|---|---|
| 1 | `x²−2y²−1` | 8 | 2 | 2 | no |
| 2 | `x²−3y²−1` | 12 | 4 | **2** | **yes** |
| 8 | `x²−5y²−4` | 20 | 6 | 6 | no |
| 10 | `x²−7y²+3x−2y−5` | 28 | 2 | 2 | no |
| anchor | `−3x²+xy+y²+2x−y+1` | 13 | 6 | **1** | **yes** |
| 149-case | `5x²−13xy+y²−4x−4y−15` | 149 | — | 2 | new coverage |

Only **case 2 and the anchor** change. Two details worth keeping:

- **Case 10 is a false alarm, and instructive.** `D=28` has a ×2 overshoot per
  §3, so the automorph *ought* to shrink from `(127,24)` to `(r,s)=(8,3)`. But
  the §6.4 shift is `13.5` at `(8,3)` and `−16.5` at `(−8,−3)` — non-integral
  both ways. The second automorph `(r₁,s₁) = (r²−ac·s², 2rs+b·s²) = (127,48)`
  is genuinely required, and it regenerates exactly the emitted
  `[[127,336],[48,127]]`, shift `[237,90]`. **This is the case that proves
  shift-integrality can force a higher power, so the ladder of §4 cannot be
  skipped.**
- **Cases 1 and 8 are unchanged** because their `=4` unit is exactly `2×` the
  `=1` unit (`D = 8, 20`), so no overshoot exists to remove.

## 7. Complete as a description; one of the two enumerators is forward-only

**The class list is mathematically complete.** No brute-force solution of either
reference equation falls outside the emitted orbits. Redundant, but complete.

**Orbits are bi-infinite and seeds sit mid-orbit** — there is no end to start
from. The anchor's 6 seeds occupy positions −1 … 4 of the orbit in §1. The two
shipped enumerators differ on this:

| function | negative index | anchor coverage of the 11 solutions |
|---|---|---|
| `diophantine_instantiate_recurrence` | **no** — *"Positive-only this iteration: requires 0 <= i <= j. Negative i … is deferred."* | 7 of 11 (positions −1…5); misses `[37,48]`, `[−399,−520]`, `[4357,5676]`, `[−47523,−61912]` |
| `diophantine_instantiate_closed_form` | **yes** (`diophantine_solver.mac:14`, "allows n<0") | all 11 |

Verified: `diophantine_closed_form` succeeds on the anchor (6 closed forms), and
instantiating `n = −2 … 2` returns `[−399,−520]`, `[37,48]` and `[−47523,−61912]`
at `n = −1` of their respective orbits. **So the backward half is reachable — via
the closed-form route only.**

That route is not a free substitute, though: it is a separate user-facing
function that `solve_diophantine` does not call, it depends on `solve_rec`, and it
returns radical expressions rather than the recurrence's exact integer
arithmetic (Section K's own header notes the recurrence+seed form "already does
that, without radicals").

**Fixing the class count widens the gap in the recurrence path.** Collapsing to
the single minimal seed `[1,0]` takes it from 7 of 11 to **6 of 11**, since the
one seed sits at position 0 instead of spanning −1…4. Today's redundant seeds
accidentally buy extra backward coverage. So negative-index support in
`diophantine_instantiate_recurrence` should ship **with** the minimality fix, not
after it.

## 8. Why the 149-case is slow — it is not the Pell machinery

Detail in [`TODO.md`](TODO.md) item 6. The short version: `%pell_classes(149,
-154480)` takes 0.023 s and returns 12 classes, so class enumeration is fine.
The cost is the orbit walk, which carries **full-precision** `U, V` through up to
`m + 2 = 2982` steps per class per sign (24 walks), multiplying magnitude by
`u₁ ≈ 2.6·10¹⁰` each step — about 10.7 decimal digits per step, ~31,945 digits
by the last one — and calls `%recover_from_UV` (which invokes `linsolve`) at
*every* step.

Alpertron does none of this. Integrality is decided by a **congruence**, not a
scan: the Legendre transform `Dx = X+α`, `Dy = Y+β` turns the divisibility
condition into the modulus, and the classes are the roots of
`a·T² + b·T + c ≡ 0 (mod n)`. Verified for the 149-case:

```
α = 2cd − be = −60          β = 2ae − bd = −92
n = −D(ae² − bed + cd² + fD) = 287719 = 149 × 1931
```

Each root `T` gives `X = T·Y − n·k`, converting the form to a **norm-1**
equation `P·Y² + Q·Yk + R·k² = 1` with

```
P = (aT² + bT + c)/n     Q = −(2aT + b)     R = a·n
```

whose solutions are continued-fraction convergents inside one period (7–11 terms
here). Verified for `T = 28505`: `P = 14119`, `Q = −285037`, `R = 1438595`, and
`Q² − 4PR = 285037² − 4·14119·1438595 = 149 = D`. The `D`-divisibility of
`X+α, Y+β` is then tested **once per candidate seed** — 8 times total for this
equation, versus 24 × 2982.

**Caveat about the worked example.** `287719 = 149 × 1931` is **squarefree**
(both prime). Alpertron's §6.1 also requires a pass per `g > 0` with `g² | n`
(solve `n/g²` primitively, then scale by `g`), and this example has none. Its
short output is therefore *not* representative of the general case.

## 9. Maxima early-exit mechanisms — measured

Not specific to the hyperbolic solver, but established while designing its
first-hit searches (class roots, convergent scan, automorph ladder, unimodular
`(i,m)` search), all of which want "stop at the first hit and abandon the rest".
Tested against the installed Maxima 5.49; the full table and the per-site
one-line fixes it implies live in [`TODO.md`](TODO.md) item 5's caveats.

The headline is that **the flag idiom used throughout `diophantine_solver.mac`
does not stop the loop — it only suppresses further effect.** First-hit search
over 8 elements, hitting at the 3rd:

| pattern | iterations run |
|---|---|
| `for v in L do (… if v > 2 and hit = false then hit : v)` | **8** |
| `for v in L unless hit # false do (…)` | **3** |
| `for v in L while hit = false do (…)` | **3** |
| `for i : 1 thru 100 unless hit # false do (…)` | **4** (of 100) |

`while` and `unless` are clauses of `do`, combinable with both `for … in` and
`for … thru`, and they nest — a doubly-nested search with a clause at each level
stopped at 3 iterations with the correct answer. Miss a clause at one level and
the full-scan behaviour silently returns.

Two mechanisms were evaluated and rejected as escape hatches:

- **`return`** exits only the innermost loop; the enclosing `block` continues to
  its next statement. This is the hazard already documented at
  `diophantine_solver.mac:391`.
- **`go(tag)`** is a genuine Lisp-style tagbody jump, but **cannot cross a loop
  boundary** — `do loop: 'go' not within 'block': <tag>`, for `while` as well as
  `for`. It works only for a jump with no loop in between, or *as* a loop via
  backward jump (the idiom in Maxima's own documentation).

**`catch`/`throw`** is the only true non-local return: it escapes arbitrary
nesting depth, crosses function boundaries, nests correctly (innermost `catch`
wins), and is **independent of the error channel** — a `catch` does not intercept
`error()`, so using `throw` for control flow can neither swallow a genuine error
nor be swallowed by one. A `throw` with no enclosing `catch` is a loud error, not
a silent no-op. There is no `catch`/`throw` anywhere in `diophantine_solver.mac`
today; every early exit is a flag.

Unrelated but found on the same manual page: **`prederror` defaults to `false`**,
so a non-boolean predicate proceeds silently rather than erroring. Guards should
use `integerp`/`is()` rather than bare comparisons that could go symbolic.

---

## 10. The two ladders are different, and only one of them is bounded by 3

> Everything in this section is reproducible — unlike the §6 ground-truth scans,
> whose scratchpad scripts were lost. `maxima --very-quiet -b` either of
> [`../scratch/verify_pell_unit_4.mac`](../scratch/verify_pell_unit_4.mac) (~5 min) or
> [`../scratch/verify_automorph_ladder.mac`](../scratch/verify_automorph_ladder.mac) (~10 min)
> regenerates every number below.

Answering the spec's open `kbound` question turned up a naming collision that had
already produced a wrong rule in the spec. **Two distinct integers were both
being called `k`:**

| | what it counts | bound |
|---|---|---|
| **unit index** | least `k` with `ε₄ᵏ = ε₁`, i.e. how far the `t²−Du²=4` unit is below the `=1` unit | **`k ∈ {1,2,3}`** |
| **shift ladder** (`kbound`) | least `k` whose automorph power has an *integral* affine shift `[K,L]` | **`k ∈ {1,2}`** (measured) |

They are independent. The §3 "×1, ×2, ×3" table is the first; `%form_automorph`'s
`kbound` is the second. Case 10's `k=2` is the second.

### Unit index: `k ∈ {1,2,3}`, exhaustively

All 969 non-square `D` in `2..1000`: `k=1` for 800, `k=2` for 75, `k=3` for 94.
Every `ε₄ᵏ = ε₁` was verified by exact ring arithmetic on `(t+u√D)/2`, not
inferred. `ε₄` minimality was independently brute-forced (smallest `u>0` with
`Du²+4` square) for 647 of them; the other 322 had `u` too large to scan. Zero
failures. `k=3` occurs only for `D ≡ 5 (mod 8)`, as the theory predicts — 2 is
inert there, `(O/2O)* ≅ 𝔽₄* ≅ ℤ/3`, so a unit with both coordinates odd cubes
into `ℤ[√D]`. That makes `k ∣ 3` a *theorem*, not a measurement; `k=2` is the
`D ≡ 0 (mod 4)` case below.

### The `D ≡ 0 (mod 4)` defect this exposed

The spec's `%pell_unit_4` had two branches, odd and even, with even `D` handled
as `2×_pell_fundamental(D)`. **That is wrong for `D ≡ 0 (mod 4)`.** Writing
`t=2r` gives `4r²−Du²=4`:

- `D ≡ 2 (mod 4)` → `Du² ≡ 0 (mod 4)` forces `u` even → `ε₄ = 2·ε₁(D)`. ✓
- `D ≡ 0 (mod 4)` → `r² − (D/4)u² = 1`, **no parity constraint on `u`** → `ε₄` is
  the Pell unit of `D/4`, lifted as `[2T, U]`.

`D=28`: correct `ε₄ = (16,3)`, shortcut gives `(254,48)` — the *second* power.
`D=12`: correct `(4,1)`, shortcut `(14,4)`. A brute-force minimality scan over
`D ≤ 1000` flagged exactly 46 values, **all** `≡ 0 (mod 4)`. Note §3's table had
`(16,3)` and `(4,1)` right all along; only the spec's interface row was wrong.

This is the same `D`-versus-`D/4` confusion as the `alpertron-methods.md` §8
documentation error, resurfacing in a different place. Third occurrence in this
codebase — worth treating as a known failure mode rather than a coincidence.
(A **fourth** followed: `%form_automorph` anchoring on `D` rather than
`D/gcd(a,b,c)²` for non-primitive forms. TODO item 8, resolved.)

### Shift ladder: `k ≤ 2` over 88,040 tuples

`den = 4ac−b² = −D`, so shift integrality is a congruence mod `D` and the
required power is an order in a finite group — no *a priori* small bound. The
shift `[K,L]` does not depend on `f`, so the sweep ranges over `(a,b,c,d,e)` only:

| sweep | tuples | result |
|---|---|---|
| exhaustive `a,b,c ∈ [−6,6]`, `d,e ∈ [−4,4]`, `D>0` non-square | 68,040 | `k=1`: 46,912, `k=2`: 21,128 |
| random `a,b,c ∈ [−40,40]`, `d,e ∈ [−60,60]` | 20,000 | `k=1`: 8,923, `k=2`: 11,077 |

Zero exhaustions at `kmax=400` in either. Worst case `k=2` throughout.

**`kbound` cannot be derived from the unit index.** The natural conjecture — that
the `ε₁`-level automorph always has an integral shift, so shift-`k` divides
unit-`k` — is **false**. Originally (pre item 8, both `k`s on the `ε_D` scale):
12,888 of the 68,040 exhaustive cases violated it, and all six pairs
`(shift-k, unit-k) ∈ {1,2}×{1,2,3}` occurred, including `(2,1)` 10,824 times and
`(2,3)` 2,064 times. The bound on `kbound` is empirical only. Hence **default 4**
(2× margin) with the loud error on exhaustion retained.

**Re-measured after TODO item 8 — this pair enumeration changed too, not just
the shift-`k` table above (already re-measured in the addendum just below).**
`shift_ladder` in `scratch/verify_automorph_ladder.mac` now reports `ε_fD` rungs (the
*primitive* form's ladder — the item 8 fix, detailed in that same addendum),
while `unit_index(D)` still reports the
`ε_D`-scale unit index from the "Unit index" section above. For a non-primitive
tuple these are no longer even nominally the same kind of quantity — **a third
instance of "two different integers called `k`"** in this codebase, on top of
the `D`-vs-`D/4` confusion already flagged twice above. Re-running the same
68,040-tuple sweep today (`maxima --very-quiet -b scratch/verify_automorph_ladder.mac`)
gives **14** distinct `(shift-k, unit-k)` pairs, not six, with
`shift-k ∈ {1,2,3,4,5,6,12}`, and **16,232** divisibility violations, not
12,888:

| pair | count | pair | count |
|---|---|---|---|
| `[1,1]` | 30,532 | `[3,2]`  | 336 |
| `[1,2]` | 6,328  | `[4,1]`  | 1,440 |
| `[1,3]` | 6,948  | `[4,3]`  | 224 |
| `[2,1]` | 9,688  | `[5,3]`  | 320 |
| `[2,2]` | 8,000  | `[6,1]`  | 448 |
| `[2,3]` | 1,904  | `[6,2]`  | 240 |
| `[3,1]` | 1,488  | `[12,1]` | 144 |

This is not "the old numbers were wrong" — they correctly measured `ε_D`-scale
shift-`k`, pre item 8. What changed is the ladder itself: `shift_ladder` calls
`%form_automorph`, which item 8 moved onto the primitive form's `ε_fD` for
non-primitive tuples, so `shift-k` here now runs on a finer scale than
`unit-k` and the wider range (`k` up to 12, not 2) is exactly that finer ladder
reaching further. Treat any future re-run of this table the same way: check
which ladder scale `shift_ladder` is on before comparing its counts across a
change that touches `%form_automorph`.

**Re-measured after TODO item 8, and the scale of `k` changed.** The tables above
count rungs of the `ε_D` ladder. `%form_automorph` now walks the **primitive**
form's ladder `ε_fD`, `fD = D/cg²`, `cg = gcd(a,b,c)` — that was the item 8 fix,
and it is why a non-primitive form no longer gets a proper power of its
fundamental automorph. The two ladders differ by the subgroup index
`[⟨ε_fD⟩:⟨ε_D⟩]`, measured at **≤ 1.5·cg** over 10,740 `(cg ≤ 24, primitive form)`
pairs, so `%form_automorph` multiplies its `kbound` argument by that index. `4`
therefore remains a 2× margin *on the scale it was measured on*, and primitive
forms (`cg = 1`, index 1) are bit-for-bit unchanged.

Re-running the sweeps unchanged gives **zero exhaustions** over 68,040 + 20,000
tuples, with the worst `ε_fD` rung count `k = 12` at `[-6,-6,6,-4,-3]` (`cg = 6`)
and `k = 24` at `[28,-28,-28,-51,-38]` (`cg = 28`) — roughly `2·cg`, all of it
bookkeeping from the finer ladder rather than a harder search. Do **not** respond
to those numbers by raising `%automorph_kbound`: against a flat `kbound = 4`,
220 of 2,376 non-primitive tuples over `|a|,|b|,|c| ≤ 8` × 9 `(d,e)` pairs exhaust
the ladder — a loud error where the buggy code returned an over-large but usable
automorph — which is exactly the regression the index scaling exists to prevent.

### Corpus values

| equation | `D` | `ε₄` | shift-`k` | `(r,s)` actually used | shift |
|---|---|---|---|---|---|
| case 1 | 8 | `(6,2)` | 1 | `[3,2]` | `[0,0]` |
| case 2 | 12 | `(4,1)` | 1 | `[2,1]` | `[0,0]` |
| case 8 | 20 | `(18,4)` | 1 | `[9,4]` | `[0,0]` |
| case 10 | 28 | `(16,3)` | **2** | `[127,48]` | `[237,90]` |
| anchor | 13 | `(11,3)` | 1 | `[−4,−3]` **(negated)** | `[1,−1]` |
| 149-case | 149 | `(3723,305)` | 1 | `[−3844,−305]` **(negated)** | `[−1360,−540]` |
| C2 | 109 | `(68123,6525)` | 1 | `[−17749,−6525]` **(negated)** | `[−13850,−15275]` |

Three of the seven need the negated pair — the `(−r,−s)` trial is load-bearing,
not a formality. (`scratch/verify_automorph_ladder.mac` reports the *pre*-negation pair
in its `(r,s)` column; `k` and the shift are the reliable outputs there.)

### There are four sign variants, and the ladder only reaches two

`r² + b·r·s + a·c·s² = 1` is a quadratic in `r`, so each `s` admits **two** roots,
`r` and `−(b·s + r)` — they come from `±t` in `r = (t−b·u)/2`. With `±u` on top
of that, `(t,u) = (3723,305)` for the 149-case yields four valid parameter pairs:

| `(t,u)` | `(r,s)` | shift |
|---|---|---|
| `(3723, 305)` | `(3844, 305)` | non-integral |
| `(−3723, −305)` | `(−3844, −305)` | **`[−1360,−540]`** — Alpertron primary |
| `(−3723, 305)` | `(121, 305)` | `[−140,−1760]` — Alpertron "and also" |
| `(3723, −305)` | `(−121, −305)` | non-integral |

The spec's ladder tries only `±(r,s)` built from `t > 0`, so it reaches rows 1–2
and never rows 3–4. That is **fine and deterministic** — rows 2 and 3 are the
mutually inverse pair of §2, so either is a correct automorph, and the ladder
lands on Alpertron's *primary* recurrence. It does mean a test pinning
`[[121,−305],[1525,−3844]]` / `[−140,−1760]` pins an answer this algorithm never
produces; §4's unit-test row was corrected accordingly.

The 149-case shift `[−1360,−540]` is Alpertron's published `s1` (§2, §5), and
case 10's `[[127,336],[48,127]]` / `[237,90]` is what the library emits today —
two independent confirmations that the §6.4 formula and the corrected `ε₄` agree
with known-good output.

---

## Related documents

- [`TODO.md`](TODO.md) — item 6 (the performance report these findings came from),
  item 1 (LMM extra-period stub; the two-period PQa it needs is also needed here).
- [`alpertron-methods.md`](alpertron-methods.md) — §6.1 the `x = sy − Fz`
  reduction, §6.2 the automorph, §6.4 the shift constants and fallback ladder,
  §8 the automorph-convention warning this document is a case study in.
- [`alpertron-example-1.md`](alpertron-example-1.md) — the 149-case trace.
- [`pell-algorithms-jetir2202033.md`](pell-algorithms-jetir2202033.md) — the
  PQa/LMM route currently implemented.
