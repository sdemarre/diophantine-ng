# Hyperbolic solver: Legendre transform + modular-quadratic class enumeration

**Status:** design approved, not yet implemented
**Supersedes for the hyperbolic non-square path:** the `U²−D·V'²=M` + LMM +
orbit-walk pipeline in Section I of `diophantine_solver.mac`.

## Problem

Three defects in `%solve_hyperbolic`, all measured. Full evidence, including the
computations behind every number quoted here, is in
[`../../hyperbolic-interesting-details.md`](../../hyperbolic-interesting-details.md);
this spec cites its sections rather than repeating the derivations.

1. **It does not finish on large fundamental units.**
   `5x² − 13xy + y² − 4x − 4y − 15` (`D = 149`) was killed at 6.5 minutes;
   Alpertron solves it instantly and `~/src/diophantine-old` in 0.29 s. The cost
   is not the Pell machinery — `%pell_classes(149,-154480)` is 0.023 s for 12
   classes — it is the orbit walk carrying full-precision `U,V` through up to
   `m+2 = 2982` steps per class per sign (24 walks), ~10.7 decimal digits added
   per step, with `%recover_from_UV` calling `linsolve` at *every* step. (details §8)

2. **It emits redundant solution classes.** The recurrence is built from
   `_pell_fundamental(D)`, which solves `t²−Du²=1`, but the form automorph is the
   fundamental solution of `r² + b·r·s + a·c·s² = 1`, i.e. `t²−Du²=4` via
   `r=(t−bu)/2, s=u`. The `=1` unit is a *power* of it (×1, ×2 or ×3 depending on
   `D`, with no simple congruence test). Compounding this, `%hyp_recurrence`
   answers a non-integral affine shift by **squaring** the map instead of first
   trying `(−r,−s)`. For the `D=13` anchor the two multiply to ε⁶ — verified
   exactly equal to `Me^^6` — giving 6 classes where **1** exists. (details §3, §4)

3. **`diophantine_instantiate_recurrence` cannot walk backward.** Orbits are
   bi-infinite and seeds sit mid-orbit, so it reaches 7 of the anchor's 11
   smallest solutions. `diophantine_instantiate_closed_form` does support `n<0`
   and reaches all 11, but it needs `solve_rec` and returns radicals. Fixing
   defect 2 *narrows* the recurrence path to 6 of 11, because today's redundant
   seeds accidentally buy backward coverage. (details §7)

Defect 3 is therefore a prerequisite of defect 2, and defect 1's cheaper fix
(walking `[mod(U,m), mod(V,m)]`, `TODO.md` item 6) is partly throwaway work if
the Legendre route lands. All three ship together.

### Reference equations

Named consistently throughout this spec and the findings doc. "Case *n*" numbers
are the spec-case numbering used by `test_diophantine_solver.mac`.

| name | equation | `[a,b,c,d,e,f]` | `D` | classes old → new |
|---|---|---|---|---|
| case 1 | `x² − 2y² − 1` | `[1,0,−2,0,0,−1]` | 8 | 2 → 2 |
| case 2 | `x² − 3y² − 1` | `[1,0,−3,0,0,−1]` | 12 | **4 → 2** |
| case 8 | `x² − 5y² − 4` | `[1,0,−5,0,0,−4]` | 20 | 6 → 6 |
| case 10 | `x² − 7y² + 3x − 2y − 5` | `[1,0,−7,3,−2,−5]` | 28 | 2 → 2 (needs `k=2`) |
| anchor | `−3x² + xy + y² + 2x − y + 1` | `[−3,1,1,2,−1,1]` | 13 | **6 → 1** |
| 149-case | `5x² − 13xy + y² − 4x − 4y − 15` | `[5,−13,1,−4,−4,−15]` | 149 | — → 2 (new) |
| C2 | `3x² + 5xy − 7y² + 2x − 3y − 11` | `[3,5,−7,2,−3,−11]` | 109 | insoluble, stays insoluble |

## Approach

**Add the new pipeline alongside the old one and switch the dispatcher.**
`%reduce_to_pell`, `%recover_from_UV`, `%same_orbit`, `%pell_solve` and
`%pell_classes` remain in the file and keep their existing direct unit tests, but
leave the main path. Rejected alternatives: an in-place rewrite (loses the
differential oracle exactly when it is most useful) and a permanent dual-path
comparison mode (institutionalises two implementations of the same mathematics,
the problem `TODO.md` items 4–5 already complain about).

Retiring the now-unreferenced helpers is explicitly **out of scope** — a
follow-up, once the differential oracle has served its purpose.

## §1 Architecture

Five stages, each a separate function communicating by value. No bare-symbol
`assoc` keys cross a boundary (see
[`../../bare-symbol-assoc-key-cleanup.md`](../../bare-symbol-assoc-key-cleanup.md)).

```
%solve_hyperbolic  (Δ > 0, Δ non-square)
  │
  ├─ 1. %legendre_homogenize   Dx = X+α, Dy = Y+β  ⇒  aX²+bXY+cY² = n
  ├─ 2. %form_square_scales    per g with g²|n, solve n/g² primitively
  ├─ 3. %form_class_roots      roots of a·T²+b·T+c ≡ 0 (mod |n'|)
  ├─ 4. %form_norm1_seeds      X = T·Y − n'·k  ⇒  P·Y²+Q·Yk+R·k² = 1, CF convergents
  └─ 5. %form_automorph        (t,u) of t²−Du²=4 → matrix + shift
         then %canonical_seed + exact-equality dedup
```

The load-bearing change is that **integrality is decided by a congruence, not by
a scan.** The Legendre transform turns divisibility-by-`D` into the modulus, so
the lift is tested **once per candidate seed** — 8 times for the `D=149`
equation — instead of once per orbit step (24 × 2982).

## §2 Interfaces

| function | in → out | notes / guards |
|---|---|---|
| `%legendre_homogenize(coeffs)` | `[n, α, β, sc]` | `α = 2cd−be`, `β = 2ae−bd`, `n = −D(ae²−bed+cd²+fD)`. Lift `x=(X+α)/sc`, `y=(Y+β)/sc`. `sc = D` normally; when `d=e=0` the transform is pure scaling (`n = −f·D²`) so shortcut to `[−f, 0, 0, 1]` and avoid inflating `n` by `D²`. `n = 0` → degenerate-finite (see §3). **`sc` (scale), not `s`** — `s` is the automorph parameter below. |
| `%form_square_scales(n)` | `[g₁,…]` | all `g>0` with `g²∣n`. The non-primitive pass Alpertron's worked example skips because `287719` is squarefree. |
| `%form_class_roots(a,b,c,m)` | `[T₁,…]` in `[0,m)` | roots of `aT²+bT+c ≡ 0 (mod m)`, per prime power then `%crt_pair`. `p ∤ 2a`: `%sqrt_mod(D, pᵏ)` then `T ≡ (w−b)·(2a)⁻¹`. `p ∣ 2a`: the inverse does not exist — resolve directly over `pᵏ`, bounded since `pᵏ ∣ m`. |
| `%pqa_periods(P0,Q0,D,nper)` | PQa rows over `nper` periods | extends `%pqa`, which self-terminates at one period. Also required by `TODO.md` item 1; [`../../lmm-extra-period-design.md`](../../lmm-extra-period-design.md) already specifies a two-period PQa, so this is shared work. |
| `%form_norm1_seeds(a,b,c,n',T,D)` | `[[X,Y],…]` | `P=(aT²+bT+c)/n'`, `Q=−(2aT+b)`, `R=a·n'`. Asserts `Q²−4PR = D`. Expands `%pqa_periods(Q,2R,D,·)` and `(−Q,−2R,·)`; precondition `Q²≡D (mod 2R)` holds automatically since `Q²−D = 4PR`. Tests each convergent against `PY²+QYk+Rk²=1`; returns `X = T·Y − n'·k`. |
| `%pell_unit_4(D)` | `[t,u]`, `t²−Du²=4` | Three cases, **not two** (details §10). Odd `D`: first `%pqa(1,2,D)` row with `G²−DB² = ±4`; on `−4` square it (`t'=(t²+Du²)/2`, `u'=t·u`). `D ≡ 2 (mod 4)`: `2×_pell_fundamental(D)` — `t=2r` forces `u` even. **`D ≡ 0 (mod 4)`: `[2T, U]` from `_pell_fundamental(D/4)`** — `t=2r` gives `r²−(D/4)u²=1` with *no* parity constraint on `u`, so `2×_pell_fundamental(D)` overshoots by a factor (46 of the 969 `D ≤ 1000` — every `D ≡ 0 mod 4`). `D/4` is non-square whenever `D` is. Precondition `P₀²≡D (mod Q₀)` reduces to `1 ≡ D (mod 2)`, satisfied for all odd `D`. |
| `%form_automorph(a,b,c,d,e,D,kbound)` | `[[[P,Q],[R,S]], [K,L], k]` | `r=(t−bu)/2`, `s=u`; `P=r, Q=−cs, R=as, S=r+bs`. Shift per Alpertron §6.4 (below). Ladder: for `k=1,2,…` try `(rₖ,sₖ)` **and** `(−rₖ,−sₖ)`; first integral `[K,L]` wins. Returns `k`. The negated branch is load-bearing — 3 of the 7 corpus equations need it (details §10). Note `r²+brs+acs²=1` has **four** solutions per `ε₄` (two roots in `r`, times `±u`); trying only `±(r,s)` from `t>0` reaches two of them, deterministically selecting Alpertron's primary recurrence over its inverse. Both are correct; do not "fix" this by widening the search. **`kbound` defaults to 4**: measured max is `k=2` over 88,040 coefficient tuples (details §10), and 4 is a 2× margin on a step that costs one 2×2 multiply plus a divisibility test. The loud error on exhaustion stays — the bound is empirical, not proved. |
| `%invert_recurrence(Pm,sh)` | `[Pm', sh']` | `Pm' = [[S,−Q],[−R,P]]`, `sh' = [−(S·K−Q·L), −(−R·K+P·L)]`. Asserts `det = 1`. |
| `%canonical_seed(pt,Pm,sh)` | orbit-minimal `[x,y]` | descend while a neighbour is smaller under `(|x|+|y|, x, y)`. Terminating on a local minimum is safe: `|trace| > 2`, so points grow geometrically in both directions away from one. |
| `diophantine_invert_recurrence(rec)` | same shape in/out | **public.** Thin wrapper over `%invert_recurrence` on the clean `[x[n+1] = …, y[n+1] = …]` equation form. Builds the equation form from the matrix rather than re-extracting coefficients with `ratcoeff` + `subst(vars=0)` — the pattern `TODO.md` item 4 flags at `%cf_split`. |

Shift constants, with `den = 4ac−b²`, `tr₂ = P+S−2`, `w = b − b·r − 2ac·s`:

```
K = (c·d·tr₂ + e·w) / den
L = (d·w + a·e·tr₂) / den + d·s
```

Verified to reproduce Alpertron's published output for the 149-case bit-for-bit,
including *which* of the four sign combinations are integral. (details §5)

`%invert_recurrence` also replaces a hand-written copy of the same inverse
currently inline in `%same_orbit`, retiring one instance of `TODO.md` item 4.

### Data flow

```
coeffs → %legendre_homogenize → [n, α, β, sc]
         for g in %form_square_scales(n):            n' = n/g²
           for T in %form_class_roots(a,b,c,|n'|):   ← degeneracy ladder (§3)
             for [X,Y] in %form_norm1_seeds(…,n',T,D):
               lift once: x=(g·X+α)/sc, y=(g·Y+β)/sc ← the ONLY integrality gate
               keep iff both integral
         %canonical_seed(·) → exact-equality dedup → classes
```

Canonicalising *before* dedup makes orbit-equal points **literally equal**, so
dedup is `member` rather than `%same_orbit`'s bounded bidirectional walk. That
removes a whole class of "was the bound large enough?" doubt.

### Output contract

`classes = [[seed, recurrence_matrix, shift], …]` is unchanged, so Sections K and
L keep working. Three deliberate changes:

1. `fundamental_unit` → **`automorph = [r,s]`** plus **`automorph_power = k`**.
   Continuing to report a unit the solver no longer uses would be a trap;
   `automorph_power` makes case 10's genuine need for `k=2` visible.
2. `method`: `"pell_lmm"` → **`"legendre_congruence"`**.
3. Class counts: case 2 `4 → 2`, anchor `6 → 1` (measured, details §6).

## §3 Degeneracy ladder, errors, Maxima conventions

### T-reduction ladder

| condition | reduction | congruence |
|---|---|---|
| `gcd(a,b,n') = 1` | `X = T·Y − n'·k` | `a·T² + b·T + c ≡ 0 (mod \|n'\|)` |
| else if `gcd(b,c,n') = 1` | `Y = T·X − n'·z` (dual: call `%form_class_roots(c,b,a,\|n'\|)`) | `c·T² + b·T + a ≡ 0 (mod \|n'\|)` |
| else | unimodular `x = iX+jY, y = mX+qY`, `iq−jm = 1` | solve in new coordinates, map back |

Third rung: search `0 ≤ i < |n'|`, `0 ≤ m ≤ i+1` for the first coprime `(i,m)`
with `gcd(a·i²+b·i·m+c·m², n') = 1`; get `j,q` from `iq−jm=1` via `gcdex`. New
coefficients `a' = ai²+bim+cm²`, `b' = 2aij+b(iq+jm)+2cmq`, `c' = aj²+bjq+cq²`.

**Substitution coefficients are named `i,j,m,q`, not Alpertron's `i,j,m,n`** —
`n` is already the homogenized constant from stage 1.

This rung subsumes a case `TODO.md` item 2 currently rejects: with **`a = 0`**,
`R = a·n' = 0` and the norm-1 form collapses, so the primary rung is invalid —
but the dual rung handles it whenever `c ≠ 0`, and `a = c = 0` means `Δ = b²` is a
perfect square and never reaches here. `a=0` stops being a special case.

### Errors

Loud — a wrong answer must never be quieter than a crash:

- `%pell_unit_4`: no `±4` hit within the searched periods.
- `%form_automorph`: ladder exhausts `kbound`, naming shift-integrality as the cause.
- `%invert_recurrence`: `det ≠ 1`.
- `%form_norm1_seeds`: `Q²−4PR ≠ D`, or non-integral `P` (the congruence should
  have guaranteed it — if not, `%form_class_roots` is wrong).
- Unimodular search exhausting `0 ≤ i < |n'|`.

Deliberately **not** errors:

- **No solutions** → `[infinite_p = false, solutions = [], …]`. The C2 test
  (`3x²+5xy−7y²+2x−3y−11`) pins this and it stays pinned: claiming infinitude for
  an insoluble equation is the one failure worse than erroring.
- **`n = 0`** → degenerate-*finite*, not broken. With `Δ` non-square,
  `aX²+bXY+cY² = 0` forces `X=Y=0`, so there is one candidate `x=α/s, y=β/s`,
  kept iff integral.
- **Perfect-square `Δ`** → unchanged, still routed to `%hyperbolic_factored`
  before any of this. `TODO.md` item 2 stays open and untouched.

### Early exit

`return` inside a `for` inside a `block` exits only the loop; `go(tag)` cannot
cross a loop boundary at all; a bare flag does not stop the loop, it only
suppresses further effect. All measured — see `TODO.md` item 5's caveats and
details §9. Convention for new code:

- **`catch`/`throw`** where the exit must leave the whole function and nothing
  after matters: convergent scan, class-root first hit, automorph ladder,
  unimodular `(i,m)` search. One `throw` escapes all nesting at once, so there is
  no per-level obligation to forget.
- **`for … unless flag`** where the loop accumulates and only needs to stop
  scanning.

```maxima
f(args) := catch(block([...],
  for ... do (... if hit then throw(value) ...),
  default_value))$
```

`catch`/`throw` is a **new idiom for this file** — no occurrences today. Each
function header states which mechanism it uses and why. Converting the existing
flag-based sites belongs to `TODO.md` item 5, not here.

`prederror` defaults to `false`, so non-boolean predicates proceed silently.
Guards use `integerp`/`is()`, not bare comparisons that could go symbolic.

## §4 Testing

### Differential oracle — the main safety net

Approach A keeps the old path callable, so the central assertion is not "output
matches a hand-written expectation" but **"both descriptions generate the same
point set."**

```
for each equation E in the hyperbolic corpus:
    assert points(old_path(E), box) == points(new_path(E), box)
    assert length(new.classes) <= length(old.classes)
```

`points(·, box)` expands every class **forward and backward** until leaving the
box, then dedupes. Both directions are essential: with forward-only expansion
this test would pass while missing exactly defect 3. This is what makes the
class-count reduction safe — it proves *fewer seeds, same solutions* rather than
asking anyone to trust the index argument.

### Brute-force ground truth

Independent of both paths, since the differential test only proves they agree.
Scan `x`, test whether the discriminant of the quadratic in `y` is a perfect
square:

```
Δ_y(x) = (b·x+e)² − 4c(a·x²+d·x+f)      keep x where isqrt(Δ_y)² = Δ_y
y = (−(b·x+e) ± √Δ_y) / (2c)            keep integral y
```

Known ground truth: anchor **11** solutions in `|x| ≤ 200000`, **1** orbit;
149-case **8** in `|x| ≤ 300000`, **2** orbits with seeds `(9,3)` and `(34,13)`.

### Performance test

The `D=149` equation with a **2 s** wall-clock budget (against *did not finish at
6.5 min* today). The new path is congruence-bounded — `%pell_classes(149,−154480)`
alone is 0.023 s — so 2 s leaves ~100× headroom while still catching a 10×
regression, which a 30 s ceiling would not. If it proves flaky on a loaded
machine, raise it to 5 s rather than back to 30 s. Paired with a small-unit case
asserted unchanged, so a pass cannot come from having broken the general path.

### Unit tests

Expectations are values already computed during design, so they are known-good
rather than self-generated:

| function | pinned expectation |
|---|---|
| `%legendre_homogenize` | 149-case → `n=287719, α=−60, β=−92`; `d=e=0` → `s=1` |
| `%pell_unit_4` | `D=13 → (11,3)`; `D=149 → (3723,305)` via the norm-`−4` square of `(61,5)`; `D=8 → (6,2)`. **Plus one case per residue class**, since the three above are all `D ≢ 0 (mod 4)` and none would catch the superseded even-`D` rule: `D=12 → (4,1)` (not `(14,4)`) and `D=28 → (16,3)` (not `(254,48)`). |
| `%form_class_roots` | `5T²−13T+1 ≡ 0 (mod 287719)` → `46 (mod 149)`, `1235, 1471 (mod 1931)` |
| `%form_norm1_seeds` | `T=28505 → P=14119, Q=−285037, R=1438595`, `Q²−4PR = 149` |
| `%form_automorph` | 149-case → `[[−3844,305],[−1525,121]]`, `[−1360,−540]` — Alpertron's *primary* recurrence, i.e. the `(−r,−s)` branch. **Not** `[[121,−305],[1525,−3844]]`/`[−140,−1760]`: that is Alpertron's "and also" line, valid but built from `(121,305)`, which comes from `t<0` and is unreachable by a ladder that tries only `±(r,s)` from `t>0` (details §10). Anchor → `[[−4,3],[9,−7]]`, `[1,−1]` (also the negated branch); **case 10 → `k=2`**, `[[127,336],[48,127]]`, `[237,90]` |
| `%invert_recurrence` | Alpertron `A2 → A1` incl. shift `[−1360,−540]`; errors on `det ≠ 1` |
| `%canonical_seed` | anchor orbit → `[1,0]` from any of the 11 points |

**Case 10 pinning `k=2` is the most important single assertion here.** Its
ε-level shift is `13.5` at `(8,3)` and `−16.5` at `(−8,−3)` — non-integral both
ways — so the second automorph `(127,48)` is genuinely required, regenerating
exactly the currently-emitted `[[127,336],[48,127]]`, shift `[237,90]`. It is the
regression guard against someone reading §3 and concluding the fundamental
automorph always suffices.

It has since earned that billing twice over. `D=28 ≡ 0 (mod 4)`, so an
implementation using the **superseded** `%pell_unit_4` even-`D` rule
(`2×_pell_fundamental(D)` = `(254,48)` instead of the correct `(16,3)`) starts
the ladder one rung too high and reports `k=1` — while still emitting the right
matrix and the right shift. Every other assertion in this table passes. `k=2` is
the only one that fails. (details §10)

### Assertion updates

Only the three contract changes above. For the anchor, **replace the hard-coded
count with the property it was proxying**: every seed satisfies `F=0`, no two
seeds share an orbit, and the seed set is orbit-minimal. "6 classes" passed for
months while the answer was 6× redundant — a count assertion cannot distinguish
*correct* from *consistently wrong*.

### Negative-index coverage

`diophantine_instantiate_recurrence` over `i < 0 < j`: reaches all 11 anchor
solutions from the single minimal seed; `i=0` still matches today's output
exactly; agrees with `diophantine_instantiate_closed_form` over the same range —
a second differential check, against the already-working backward path.
Implementation note: invert **once**, then walk `|i|` steps back from the seed and
`j−i` forward. Never invert per step.

## Out of scope

- Retiring the unreferenced old helpers (follow-up, after the oracle is spent).
- `TODO.md` item 2 (perfect-square-Δ with linear terms / `a=0` in the *factored*
  path) — untouched, though the `a=0` insight above may simplify it.
- `TODO.md` item 5's conversion of existing flag-based loops.
- Elliptic and parabolic sections.

## Decisions log

| decision | choice |
|---|---|
| Scope | all three defects together — 3 is a prerequisite of 2, 1 is the timeout |
| Structure | new functions alongside; dispatcher switches; old path retained as oracle |
| Degenerate cases | full Alpertron §6.1 including the unimodular `(i,m)` search |
| Seed choice | canonical orbit-minimal point, deterministic and CF-order independent |
| Inverse recurrence | not emitted in output; internal `%invert_recurrence` + public `diophantine_invert_recurrence` |
| `fundamental_unit` | replaced by `automorph` + `automorph_power`, not kept alongside |
| Early exit | `catch`/`throw` for function-level exits, `for … unless` for scan-stopping |
