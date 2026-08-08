# Hyperbolic Legendre/Congruence Solver Implementation Plan

> **STATUS: IMPLEMENTED AND SUPERSEDED IN PLACES.** All 14 tasks shipped. This
> file is kept because [`HANDOVER-hyperbolic-legendre.md`](../../../HANDOVER-hyperbolic-legendre.md)
> links to it as the implementation plan, and because its derivations are still
> the best available account of *why* each stage is shaped the way it is. It is
> **not** an accurate description of the shipped code. Where a recipe here was
> found to be wrong, the block has been corrected in place and carries a
> `SUPERSEDED BY IMPLEMENTATION` note naming the defect; two such notes exist,
> covering `%form_norm1_seeds`'s `(Y,k)` pairing and its sign closure, and
> `%form_unimodular_sub`'s two impossible test inputs. The plan also uses
> `gcd(a,b,n')` / `gcd(b,c,n')` for the T-reduction rung predicates throughout;
> the shipped and correct predicates are `gcd(a,n')` / `gcd(c,n')`.
>
> **The authority for shipped behaviour is the code and its headers**, then
> [`docs/alpertron-methods.md`](../../alpertron-methods.md), then the design spec
> [`2026-07-25-hyperbolic-legendre-congruence-design.md`](../specs/2026-07-25-hyperbolic-legendre-congruence-design.md).
> The spec contains neither of the corrected recipes — both originated here.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the hyperbolic non-square solution path (`%reduce_to_pell` → LMM → orbit walk) with Alpertron's Legendre transform + modular-quadratic class enumeration, fixing a timeout, a redundant-class bug, and a missing backward walk.

**Architecture:** Five new stage functions plus helpers are added *alongside* the existing Section I code in `diophantine_solver.mac`; a new orchestrator `%solve_hyperbolic_legendre` wires them; `%solve_hyperbolic` switches to it at the end. The old path stays callable as a differential oracle. Integrality of the lift becomes a single congruence test per candidate seed instead of a test per orbit step.

**Tech Stack:** Maxima 5.49 (`maxima --very-quiet -b <file>`). Single library file `diophantine_solver.mac`, single test file `test_diophantine_solver.mac`. No external packages beyond what the file already uses (`zn_nth_root`, `ifactors`, `gcdex`, `inv_mod`, `linsolve`).

## Global Constraints

- **Spec:** `docs/superpowers/specs/2026-07-25-hyperbolic-legendre-congruence-design.md`. **Evidence for every pinned number:** `docs/hyperbolic-interesting-details.md`, cited below as "details §N".
- **Repo convention:** commit directly to `master`. There is no `main`. No `Co-Authored-By` trailers.
- **Run the suite with:** `maxima --very-quiet -b test_diophantine_solver.mac`. Baseline before this plan: **280 passed, 0 failed**. The count rises as tasks land; it must never fall and `failed` must always be 0.
- **New functions go in Section I** (`/* Section I: Hyperbolic Solver */`, currently lines 756–1219), after the existing helpers and before `%solve_hyperbolic`. Do not reorder or delete existing functions — the old path is the differential oracle.
- **Do not reintroduce Maxima's `cf`/`cfdisrep`.** They were rejected deliberately for PQa/LMM (`TODO.md` item 5).
- **Maxima early-exit rules, all measured (details §9):**
  - `return` inside a `for` inside a `block` exits **only the loop**; the loop expression takes that value.
  - `go(tag)` cannot cross a loop boundary.
  - A bare flag does **not** stop a loop, it only suppresses further effect. `for … unless flag` does stop it.
  - `catch`/`throw` is the only true non-local return, and is independent of the `error`/`errcatch` channel.
  - `block` locals are **dynamically scoped**.
  - `prederror` defaults to `false`, so non-boolean predicates proceed silently. Guard with `integerp`/`is()`.
- **Convention for new code:** `catch`/`throw` for exits that leave the whole function; `for … unless` for scan-stopping. `catch`/`throw` is a **new idiom in this file** — no occurrences today. Each new function's header comment states which mechanism it uses and why.
- **Never pass a bare struct-key symbol across a function boundary.** `classes`, `seed`, `shift`, `recurrence_matrix`, `method` etc. are `assoc` keys read as bare symbols; a caller-local variable with the same name poisons the lookup via dynamic scoping. See `docs/bare-symbol-assoc-key-cleanup.md` and the existing warning comment above `test_anchor_case`. New code passes values.
- **Naming:** the lift divisor is `sc` (**not** `s` — `s` is the automorph parameter). Unimodular substitution coefficients are `i,j,m,q` with `iq−jm=1` (**not** Alpertron's `i,j,m,n` — `n` is the homogenized constant).
- **`den = 4ac − b² = −D`**, and `D` is a positive non-square on this path, so shift denominators are never zero.

---

## File Structure

| file | responsibility | change |
|---|---|---|
| `diophantine_solver.mac` | the library; Section I holds all hyperbolic code | ~14 new functions in Section I; `%solve_hyperbolic` body switched at Task 13; `diophantine_instantiate_recurrence` (Section L) gains backward walk at Task 10 |
| `test_diophantine_solver.mac` | the whole suite; one `test_*()` function per area, all registered in `run_all_tests()` | one new `test_*()` per task, registered in `run_all_tests()` |

The repo keeps one large library file and one large test file. **Do not split them** — that is a restructure nobody asked for.

Existing helpers the new code builds on, all already present and tested:
`%is_perfect_square`, `%integer_sqrt`, `%sqrt_mod(a,n)`, `%crt_pair(x,m,y,k)`, `%pqa(P0,Q0,D)`, `%pqa_a(P,Q,a0)`, `_pell_fundamental(D)`.

---

## Task 1: `%pqa_periods` — PQa over N periods

`%pqa` self-terminates after one period. Stage 4 needs two. Also unblocks `TODO.md` item 1 (`docs/lmm-extra-period-design.md`).

**Files:**
- Modify: `diophantine_solver.mac` — insert after `%pqa` (ends line 882)
- Test: `test_diophantine_solver.mac` — new `test_pqa_periods()`, registered in `run_all_tests()`

**Interfaces:**
- Consumes: `%pqa(P0,Q0,D)`, `%pqa_a(P,Q,a0)`, `%integer_sqrt`, `%is_perfect_square`
- Produces: `%pqa_periods(P0, Q0, D, nper)` → list of rows `[i, a_i, P_i, Q_i, G_i, B_i]`, same row shape as `%pqa`. For `nper = 1` returns **exactly** `%pqa(P0,Q0,D)`.

- [ ] **Step 1: Write the failing test**

Add to `test_diophantine_solver.mac`, before `run_all_tests()`:

```maxima
test_pqa_periods() := block([r1, r2, rows, ok, row],
  print("--- %pqa_periods ---"),

  /* nper=1 must reproduce %pqa exactly */
  check("pqa_periods(0,1,13,1) = pqa", %pqa_periods(0, 1, 13, 1), %pqa(0, 1, 13)),
  check("pqa_periods(1,2,13,1) = pqa", %pqa_periods(1, 2, 13, 1), %pqa(1, 2, 13)),

  /* for (P0,Q0)=(0,1) the expansion is purely periodic, so N periods is N× rows */
  r1 : %pqa(0, 1, 13),
  r2 : %pqa_periods(0, 1, 13, 2),
  check("pqa_periods(0,1,13,2) doubles", length(r2), 2*length(r1)),
  check("pqa_periods 2 periods extends 1", rest(r2, -length(r1)), r1),

  /* every row still satisfies the PQa invariant G² − D·B² = ±Q_{i+1}·Q0 in sign
     only; assert the weaker, unconditional fact that G,B are integers and the
     convergent norms are bounded by 2√D in absolute value */
  rows : %pqa_periods(0, 1, 13, 3),
  ok : true,
  for row in rows do
    if not integerp(row[5]) or not integerp(row[6]) then ok : false,
  check_bool("pqa_periods 3 periods all-integer", ok),
  check("pqa_periods(0,1,13,3) triples", length(rows), 3*length(r1)),

  /* guards */
  check_bool("pqa_periods rejects square D",
             errcatch(%pqa_periods(0, 1, 9, 1)) = []),
  check_bool("pqa_periods rejects nper=0",
             errcatch(%pqa_periods(0, 1, 13, 0)) = []),
  check_bool("pqa_periods rejects bad precondition",
             errcatch(%pqa_periods(1, 4, 13, 1)) = []),

  print("")
)$
```

Register it in `run_all_tests()` immediately after `test_sqrt_mod(),`:

```maxima
  test_sqrt_mod(),
  test_pqa_periods(),
```

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: FAIL — Maxima reports `%pqa_periods` as an undefined function (the `check` calls error out or the run aborts). Any failure mode is fine; the point is it does not pass.

- [ ] **Step 3: Write minimal implementation**

Insert into `diophantine_solver.mac` after `%pqa` (after line 882):

```maxima
/* PQa expansion of (P0+√D)/Q0 over `nper` full periods.
 * Returns rows [i, a_i, P_i, Q_i, G_i, B_i], the same shape as %pqa.
 * nper=1 reproduces %pqa exactly.
 *
 * %pqa stops at the first repeated (P,Q) state. Here we note where that state
 * first occurred (`start`, 0-based) and the period length L = i − start, then
 * keep generating to start + nper·L rows. There is no early exit to manage, so
 * this uses a plain `while` with a computed target rather than catch/throw.
 * See docs/pell-algorithms-jetir2202033.md §6. */
%pqa_periods(P0, Q0, D, nper) := block(
  [a0, P, Q, a, G, B, G1, G2, B1, B2, i, rows, seen, hits, start, L, target],
  if D <= 0 or %is_perfect_square(D) then
    error("%pqa_periods: D must be a positive non-square, got ", D),
  if Q0 = 0 then error("%pqa_periods: Q0 must be nonzero"),
  if mod(D - P0^2, Q0) # 0 then
    error("%pqa_periods: require P0^2 ≡ D (mod Q0); P0=", P0, " Q0=", Q0, " D=", D),
  if not integerp(nper) or nper < 1 then
    error("%pqa_periods: nper must be a positive integer, got ", nper),

  a0 : %integer_sqrt(D),
  P : P0,  Q : Q0,
  G2 : -P0, G1 : Q0,        /* G_{-2}, G_{-1} */
  B2 : 1,   B1 : 0,         /* B_{-2}, B_{-1} */
  rows : [],  seen : [],  i : 0,
  start : false,  target : false,

  while target = false or i < target do (
    if start = false then (
      hits : sublist_indices(seen, lambda([z], is(z = [P, Q]))),
      if hits # [] then (
        start  : hits[1] - 1,          /* sublist_indices is 1-based */
        L      : i - start,
        target : start + nper*L
      ) else seen : endcons([P, Q], seen)
    ),
    a : %pqa_a(P, Q, a0),
    G : a*G1 + G2,
    B : a*B1 + B2,
    rows : endcons([i, a, P, Q, G, B], rows),
    block([Pn], Pn : a*Q - P,
      P : Pn,
      Q : (D - Pn^2) / Q),
    G2 : G1, G1 : G,
    B2 : B1, B1 : B,
    i : i + 1
  ),
  rows
)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: PASS for all 9 new checks; `Results: 289 passed, 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: %pqa_periods — PQa expansion over N periods

%pqa self-terminates at one period; stage 4 of the Legendre pipeline needs two.
Also unblocks TODO item 1 (docs/lmm-extra-period-design.md), which specifies the
same two-period expansion for the LMM path.

Claude-Session: https://claude.ai/code/session_01EMCxzbtTbZPJZoQWqoKXgP"
```

---

## Task 2: `%pell_unit_4` — fundamental solution of t² − Du² = 4

**Three** branches, not two. The `D ≡ 0 (mod 4)` branch is the one a naive implementation gets wrong (details §10), and Task 7's case-10 `k=2` assertion is the only thing that catches it.

**Files:**
- Modify: `diophantine_solver.mac` — insert after `%pell_neg_unit` (ends line 896)
- Test: `test_diophantine_solver.mac` — new `test_pell_unit_4()`, registered in `run_all_tests()`

**Interfaces:**
- Consumes: `%pqa(1,2,D)`, `_pell_fundamental(D)`, `%is_perfect_square`
- Produces: `%pell_unit_4(D)` → `[t, u]` with `t² − D·u² = 4`, `u > 0`, minimal such `u`

- [ ] **Step 1: Write the failing test**

```maxima
test_pell_unit_4() := block([r, D, ok],
  print("--- %pell_unit_4 ---"),

  /* odd D: via %pqa(1,2,D) */
  check("pell_unit_4(13)",  %pell_unit_4(13),  [11, 3]),
  check("pell_unit_4(5)",   %pell_unit_4(5),   [3, 1]),
  /* odd D reached through the norm-−4 square of (61,5) */
  check("pell_unit_4(149)", %pell_unit_4(149), [3723, 305]),

  /* D ≡ 2 mod 4: 2×_pell_fundamental(D) */
  check("pell_unit_4(6)",  %pell_unit_4(6),  [10, 4]),
  check("pell_unit_4(2)",  %pell_unit_4(2),  [6, 4]),

  /* D ≡ 0 mod 4: the Pell unit of D/4 lifted as [2T,U].
     These are the assertions that catch the superseded 2×_pell_fundamental(D)
     rule — it would give (14,4), (254,48), (34,6). details §10 */
  check("pell_unit_4(8)",  %pell_unit_4(8),  [6, 2]),
  check("pell_unit_4(12)", %pell_unit_4(12), [4, 1]),
  check("pell_unit_4(20)", %pell_unit_4(20), [18, 4]),
  check("pell_unit_4(28)", %pell_unit_4(28), [16, 3]),
  check("pell_unit_4(32)", %pell_unit_4(32), [6, 1]),

  /* the defining identity, and minimality of u, across a range */
  ok : true,
  for D : 2 thru 60 do
    if not %is_perfect_square(D) then block([e4, u],
      e4 : %pell_unit_4(D),
      if e4[1]^2 - D*e4[2]^2 # 4 then ok : false,
      if e4[2] <= 0 then ok : false,
      for u : 1 thru e4[2] - 1 do
        if %is_perfect_square(D*u^2 + 4) then ok : false
    ),
  check_bool("pell_unit_4 satisfies t²−Du²=4 and u minimal, D=2..60", ok),

  check_bool("pell_unit_4 rejects square D", errcatch(%pell_unit_4(9)) = []),
  check_bool("pell_unit_4 rejects D=0", errcatch(%pell_unit_4(0)) = []),

  print("")
)$
```

Register after `test_pqa_periods(),`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: FAIL — `%pell_unit_4` undefined.

- [ ] **Step 3: Write minimal implementation**

Insert after `%pell_neg_unit` (after line 896):

```maxima
/* Fundamental solution of t² − D·u² = 4, u > 0 minimal. This is the form
 * automorph's unit, NOT _pell_fundamental's t²−Du²=1 unit; the latter is a
 * power of it (×1, ×2 or ×3) and using it inflates the class count.
 * docs/alpertron-methods.md §8, details §3, §10.
 *
 * THREE cases, not two. Writing t = 2r in the even branch:
 *   D ≡ 2 (mod 4): 4r² − Du² = 4 forces u even ⇒ eps4 = 2·eps1(D).
 *   D ≡ 0 (mod 4): r² − (D/4)u² = 1, with NO parity constraint on u ⇒ eps4 is
 *                  the Pell unit of D/4, lifted as [2T, U]. Using 2·eps1(D)
 *                  here overshoots by a factor — it is the same D-versus-D/4
 *                  slip as the alpertron-methods.md §8 documentation error.
 *                  D/4 is non-square whenever D is (D = 4m² ⇒ D = (2m)²).
 * Odd D: %pqa(1,2,D) reaches it with no new CF code; on a norm-−4 hit, square
 * it via (t,u) → ((t²+Du²)/2, t·u).
 *
 * Uses catch/throw: the first ±4 row is the answer and nothing after it
 * matters, and `return` inside the `for` would only exit the loop. */
%pell_unit_4(D) := block([e1],
  if D <= 0 or %is_perfect_square(D) then
    error("%pell_unit_4: D must be a positive non-square, got ", D),

  if mod(D, 4) = 0 then (
    e1 : _pell_fundamental(D/4),
    [2*e1[1], e1[2]]
  ) elseif evenp(D) then (
    e1 : _pell_fundamental(D),
    [2*e1[1], 2*e1[2]]
  ) else catch(block([rows, row, g, b, nrm],
    rows : %pqa(1, 2, D),
    for row in rows do (
      g : row[5],  b : row[6],
      if b > 0 then (
        nrm : g^2 - D*b^2,
        if nrm =  4 then throw([g, b]),
        if nrm = -4 then throw([(g^2 + D*b^2)/2, g*b])
      )
    ),
    error("%pell_unit_4: no ±4 hit in one period of %pqa(1,2,", D, ")")
  ))
)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: PASS for all 14 new checks; `Results: 303 passed, 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: %pell_unit_4 — fundamental solution of t^2 - D u^2 = 4

Three branches, not two. For D = 0 mod 4 the answer is the Pell unit of D/4
lifted as [2T,U], not 2*_pell_fundamental(D) — the latter overshoots for all 46
such D below 1000 (details section 10). D=12 is (4,1) not (14,4); D=28 is (16,3)
not (254,48).

Claude-Session: https://claude.ai/code/session_01EMCxzbtTbZPJZoQWqoKXgP"
```

---

## Task 3: `%legendre_homogenize` — the Legendre transform

**Files:**
- Modify: `diophantine_solver.mac` — insert after `%pell_unit_4`
- Test: `test_diophantine_solver.mac` — new `test_legendre_homogenize()`

**Interfaces:**
- Consumes: nothing new
- Produces: `%legendre_homogenize(coeffs)` → `[n, alpha, beta, sc]`, where `coeffs = [a,b,c,d,e,f]`. The transform is `D·x = X + alpha`, `D·y = Y + beta`, giving `a·X² + b·X·Y + c·Y² = n`; the lift back is `x = (X + alpha)/sc`, `y = (Y + beta)/sc`.

- [ ] **Step 1: Write the failing test**

```maxima
test_legendre_homogenize() := block([r, X, Y, lhs_expr, rhs_expr],
  print("--- %legendre_homogenize ---"),

  /* 149-case: 5x²−13xy+y²−4x−4y−15, D=149. details §5 */
  r : %legendre_homogenize([5, -13, 1, -4, -4, -15]),
  check("homogenize 149 n",     r[1], 287719),
  check("homogenize 149 alpha", r[2], -60),
  check("homogenize 149 beta",  r[3], -92),
  check("homogenize 149 sc",    r[4], 149),

  /* d=e=0 shortcut: pure scaling, so do NOT inflate n by D² */
  check("homogenize case1 (d=e=0)", %legendre_homogenize([1, 0, -2, 0, 0, -1]),
        [1, 0, 0, 1]),
  check("homogenize case8 (d=e=0)", %legendre_homogenize([1, 0, -5, 0, 0, -4]),
        [4, 0, 0, 1]),

  /* the transform is an identity: substituting x=(X+α)/sc, y=(Y+β)/sc into
     the original equation must give (aX²+bXY+cY²−n)/sc² up to sign */
  r : %legendre_homogenize([5, -13, 1, -4, -4, -15]),
  lhs_expr : ratsimp(subst([x = (X + r[2])/r[4], y = (Y + r[3])/r[4]],
                           5*x^2 - 13*x*y + y^2 - 4*x - 4*y - 15)),
  rhs_expr : ratsimp((5*X^2 - 13*X*Y + Y^2 - r[1]) / r[4]^2),
  check("homogenize 149 is an identity", ratsimp(lhs_expr - rhs_expr), 0),

  /* anchor: −3x²+xy+y²+2x−y+1, D=13 */
  r : %legendre_homogenize([-3, 1, 1, 2, -1, 1]),
  lhs_expr : ratsimp(subst([x = (X + r[2])/r[4], y = (Y + r[3])/r[4]],
                           -3*x^2 + x*y + y^2 + 2*x - y + 1)),
  rhs_expr : ratsimp((-3*X^2 + X*Y + Y^2 - r[1]) / r[4]^2),
  check("homogenize anchor is an identity", ratsimp(lhs_expr - rhs_expr), 0),

  print("")
)$
```

Register after `test_pell_unit_4(),`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: FAIL — `%legendre_homogenize` undefined.

- [ ] **Step 3: Write minimal implementation**

```maxima
/* Legendre transform: D·x = X + α, D·y = Y + β turns the affine equation
 * a x² + b x y + c y² + d x + e y + f = 0 into the homogeneous
 * a X² + b X Y + c Y² = n. Returns [n, α, β, sc]; lift back with
 * x = (X + α)/sc, y = (Y + β)/sc.
 *
 * This is the load-bearing change of the rewrite: divisibility-by-D becomes the
 * modulus, so integrality is decided by ONE congruence per candidate seed
 * instead of once per orbit step. docs/alpertron-methods.md §6.1.
 *
 * When d = e = 0 the transform is pure scaling and would inflate n by D², so
 * shortcut to [−f, 0, 0, 1]. n = 0 is degenerate-FINITE, not an error: with Δ
 * non-square, aX²+bXY+cY² = 0 forces X = Y = 0. Straight-line code, no early
 * exit needed. */
%legendre_homogenize(coeffs) := block([a, b, c, d, e, f, D],
  a : coeffs[1], b : coeffs[2], c : coeffs[3],
  d : coeffs[4], e : coeffs[5], f : coeffs[6],
  D : b^2 - 4*a*c,
  if d = 0 and e = 0 then [-f, 0, 0, 1]
  else [ -D*(a*e^2 - b*e*d + c*d^2 + f*D),
         2*c*d - b*e,
         2*a*e - b*d,
         D ]
)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: PASS for all 8 new checks; `Results: 311 passed, 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: %legendre_homogenize — Legendre transform to a X^2 + b X Y + c Y^2 = n

Turns divisibility-by-D into the modulus so the lift is a single congruence per
candidate seed. Shortcuts d=e=0 to avoid inflating n by D^2.

Claude-Session: https://claude.ai/code/session_01EMCxzbtTbZPJZoQWqoKXgP"
```

---

## Task 4: `%form_square_scales` — the non-primitive pass

**Files:**
- Modify: `diophantine_solver.mac` — insert after `%legendre_homogenize`
- Test: `test_diophantine_solver.mac` — new `test_form_square_scales()`

**Interfaces:**
- Consumes: `%integer_sqrt`
- Produces: `%form_square_scales(n)` → ascending list of all `g > 0` with `g² | n`. `%form_square_scales(0)` → `[1]`.

- [ ] **Step 1: Write the failing test**

```maxima
test_form_square_scales() := block([],
  print("--- %form_square_scales ---"),

  /* 287719 = 149·1931 is squarefree, which is why Alpertron's worked example
     never exercises this pass */
  check("square_scales(287719)", %form_square_scales(287719), [1]),
  check("square_scales(36)",     %form_square_scales(36),     [1, 2, 3, 6]),
  check("square_scales(1)",      %form_square_scales(1),      [1]),
  check("square_scales(-8)",     %form_square_scales(-8),     [1, 2]),
  check("square_scales(-144)",   %form_square_scales(-144),   [1, 2, 3, 4, 6, 12]),
  check("square_scales(0)",      %form_square_scales(0),      [1]),

  print("")
)$
```

Register after `test_legendre_homogenize(),`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: FAIL — `%form_square_scales` undefined.

- [ ] **Step 3: Write minimal implementation**

```maxima
/* All g > 0 with g² | n, ascending. Used for the non-primitive pass: for each
 * such g, n/g² is solved primitively and the seeds scaled back by g.
 * g² ≤ |n| bounds the loop. n = 0 has no meaningful scale, so [1].
 * Straight accumulation, no early exit. */
%form_square_scales(n) := block([an, g, out],
  if n = 0 then return([1]),
  an : abs(n),
  out : [],
  for g : 1 thru %integer_sqrt(an) do
    if mod(an, g^2) = 0 then out : endcons(g, out),
  out
)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: PASS for all 6 new checks; `Results: 317 passed, 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: %form_square_scales — enumerate g with g^2 | n

The non-primitive pass. Alpertron's worked example skips it because 287719 is
squarefree, so it needs its own test coverage.

Claude-Session: https://claude.ai/code/session_01EMCxzbtTbZPJZoQWqoKXgP"
```

---

## Task 5: `%form_class_roots` — roots of aT² + bT + c ≡ 0 (mod m)

**Files:**
- Modify: `diophantine_solver.mac` — insert after `%form_square_scales`
- Test: `test_diophantine_solver.mac` — new `test_form_class_roots()`

**Interfaces:**
- Consumes: `%sqrt_mod(a,n)`, `%crt_pair(x,m,y,k)`
- Produces:
  - `%form_class_roots_pp(a, b, c, p, k)` → all roots in `[0, p^k)` mod `p^k`
  - `%form_class_roots(a, b, c, m)` → all roots in `[0, |m|)` mod `|m|`, ascending

- [ ] **Step 1: Write the failing test**

```maxima
test_form_class_roots() := block([rts, ok, t],
  print("--- %form_class_roots ---"),

  /* 149-case: 5T²−13T+1 ≡ 0. 287719 = 149·1931; D = 149 ≡ 0 mod 149 gives a
     double root there, and two roots mod 1931. details §5 */
  check("class_roots mod 149",  %form_class_roots(5, -13, 1, 149),  [46]),
  check("class_roots mod 1931", %form_class_roots(5, -13, 1, 1931), [1235, 1471]),
  rts : %form_class_roots(5, -13, 1, 287719),
  check("class_roots mod 287719 count", length(rts), 2),
  check_bool("class_roots mod 287719 contains 28505", member(28505, rts)),

  /* every returned root must actually be a root, in range */
  ok : true,
  for t in rts do (
    if mod(5*t^2 - 13*t + 1, 287719) # 0 then ok : false,
    if t < 0 or t >= 287719 then ok : false
  ),
  check_bool("class_roots mod 287719 all valid and in range", ok),

  /* exhaustive cross-check against brute force on small moduli, including
     p | 2a cases where the (2a)⁻¹ completion of the square is unavailable */
  ok : true,
  for m : 2 thru 40 do
    block([brute, got, tt],
      brute : [],
      for tt : 0 thru m - 1 do
        if mod(2*tt^2 + 6*tt + 4, m) = 0 then brute : endcons(tt, brute),
      got : %form_class_roots(2, 6, 4, m),
      if got # brute then ok : false),
  check_bool("class_roots(2,6,4,m) matches brute force, m=2..40", ok),

  ok : true,
  for m : 2 thru 40 do
    block([brute, got, tt],
      brute : [],
      for tt : 0 thru m - 1 do
        if mod(3*tt^2 + tt + 5, m) = 0 then brute : endcons(tt, brute),
      got : %form_class_roots(3, 1, 5, m),
      if got # brute then ok : false),
  check_bool("class_roots(3,1,5,m) matches brute force, m=2..40", ok),

  /* no roots is an empty list, not an error */
  check("class_roots with no solutions", %form_class_roots(1, 0, 1, 4), []),
  check("class_roots mod 1", %form_class_roots(5, -13, 1, 1), [0]),

  print("")
)$
```

Register after `test_form_square_scales(),`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: FAIL — `%form_class_roots` undefined.

- [ ] **Step 3: Write minimal implementation**

```maxima
/* All z in [0, p^k) with a·z² + b·z + c ≡ 0 (mod p^k).
 *
 * p ∤ 2a: complete the square. 4a(aT²+bT+c) = (2aT+b)² − D with D = b²−4ac, so
 *   (2aT+b)² ≡ D and T ≡ (w−b)·(2a)⁻¹ for each square root w. Delegates to
 *   %sqrt_mod, which is prime-power + CRT and therefore sub-linear in p^k.
 * p | 2a: the inverse does not exist, so resolve directly over p^k. Bounded
 *   because p^k divides the caller's modulus.
 * Accumulates, no early exit. */
%form_class_roots_pp(a, b, c, p, k) := block([pe, D, ws, out, w, t, inv2a],
  pe : p^k,
  if gcd(2*a, pe) = 1 then (
    D : b^2 - 4*a*c,
    ws : %sqrt_mod(D, pe),
    inv2a : inv_mod(2*a, pe),
    out : [],
    for w in ws do out : endcons(mod((w - b)*inv2a, pe), out),
    sort(listify(setify(out)))
  ) else (
    out : [],
    for t : 0 thru pe - 1 do
      if mod(a*t^2 + b*t + c, pe) = 0 then out : endcons(t, out),
    out
  )
)$

/* All T in [0, |m|) with a·T² + b·T + c ≡ 0 (mod |m|), ascending.
 * Solved per prime power and recombined by CRT, mirroring %sqrt_mod: the cost
 * follows the factorization of m rather than its magnitude, which matters
 * because the Legendre transform hands us moduli far larger than the equation's
 * visible coefficients. Empty list = no roots, which is NOT an error.
 * Accumulates across primes with a `dead` flag; the flag suppresses further
 * effect rather than stopping the loop, which is fine here (details §9). */
%form_class_roots(a, b, c, m) := block(
  [am, fs, res, modsofar, pe, roots, nxt, dead, x, r, fp],
  am : abs(m),
  if am <= 1 then return([0]),
  fs : ifactors(am),
  res : [0],  modsofar : 1,  dead : false,
  for fp in fs do
    if not dead then (
      pe : fp[1]^fp[2],
      roots : %form_class_roots_pp(a, b, c, fp[1], fp[2]),
      if roots = [] then dead : true
      else (
        nxt : [],
        for x in res do
          for r in roots do nxt : endcons(%crt_pair(x, modsofar, r, pe), nxt),
        res : nxt,
        modsofar : modsofar * pe
      )
    ),
  if dead then [] else sort(res)
)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: PASS for all 10 new checks; `Results: 327 passed, 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: %form_class_roots — roots of a T^2 + b T + c = 0 mod m

Per prime power then CRT, so cost follows the factorization rather than the
magnitude. Handles p | 2a directly, where completing the square is unavailable.
Cross-checked exhaustively against brute force for m = 2..40.

Claude-Session: https://claude.ai/code/session_01EMCxzbtTbZPJZoQWqoKXgP"
```

---

## Task 6: `%form_norm1_seeds` — convergent scan for P Y² + Q Y k + R k² = 1

**Files:**
- Modify: `diophantine_solver.mac` — insert after `%form_class_roots`
- Test: `test_diophantine_solver.mac` — new `test_form_norm1_seeds()`

**Interfaces:**
- Consumes: `%pqa_periods(P0,Q0,D,nper)` (Task 1)
- Produces:
  - `%form_norm1_params(a, b, c, np, T)` → `[P, Q, R]` with `P=(aT²+bT+c)/np`, `Q=−(2aT+b)`, `R=a·np`
  - `%form_norm1_seeds(a, b, c, np, T, D)` → list of `[X, Y]` with `a·X² + b·X·Y + c·Y² = np`

**Why both signs of `k` are tested per row:** the pairing of PQa's `(G_i, B_i)` onto `(Y, k)` carries a sign that depends on which root of `R t² ± Q t + P` the expansion approximates. Rather than derive it and risk a silent sign error, each row is *tested* against the equation exactly. The form is homogeneous of degree 2, so `(−Y,−k)` duplicates `(Y,k)`; only `(B, G)` and `(B, −G)` are distinct.

- [ ] **Step 1: Write the failing test**

```maxima
test_form_norm1_seeds() := block([prm, sds, ok, sd],
  print("--- %form_norm1_seeds ---"),

  /* 149-case, T = 28505, n' = 287719. details §5 */
  prm : %form_norm1_params(5, -13, 1, 287719, 28505),
  check("norm1_params P", prm[1], 14119),
  check("norm1_params Q", prm[2], -285037),
  check("norm1_params R", prm[3], 1438595),
  check("norm1_params Q²−4PR = D",
        prm[2]^2 - 4*prm[1]*prm[3], 149),

  /* every returned seed must satisfy the homogeneous form exactly */
  sds : %form_norm1_seeds(5, -13, 1, 287719, 28505, 149),
  ok : true,
  for sd in sds do
    if 5*sd[1]^2 - 13*sd[1]*sd[2] + sd[2]^2 # 287719 then ok : false,
  check_bool("norm1_seeds 149 all satisfy aX²+bXY+cY²=n'", ok),

  /* case 1 (x²−2y²−1): n' = 1, T = 0 is a root of T²−2 ≡ 0 mod 1 */
  sds : %form_norm1_seeds(1, 0, -2, 1, 0, 8),
  ok : true,
  for sd in sds do
    if sd[1]^2 - 2*sd[2]^2 # 1 then ok : false,
  check_bool("norm1_seeds case1 all satisfy X²−2Y²=1", ok),
  check_bool("norm1_seeds case1 non-empty", length(sds) > 0),

  /* R = 0 must be a loud error — the caller owes us the degeneracy ladder */
  check_bool("norm1_seeds errors on R=0",
             errcatch(%form_norm1_seeds(0, 3, 1, 5, 1, 9)) = []),

  /* discriminant mismatch must be a loud error */
  check_bool("norm1_seeds errors on wrong D",
             errcatch(%form_norm1_seeds(5, -13, 1, 287719, 28505, 148)) = []),

  print("")
)$
```

Register after `test_form_class_roots(),`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: FAIL — `%form_norm1_params` undefined.

- [ ] **Step 3: Write minimal implementation**

```maxima
/* The norm-1 form parameters for the substitution X = T·Y − n'·k.
 * Substituting into aX²+bXY+cY² = n' and dividing by n' gives
 *   P·Y² + Q·Y·k + R·k² = 1,  P=(aT²+bT+c)/n', Q=−(2aT+b), R=a·n'.
 * P is an integer precisely because T is a root of aT²+bT+c ≡ 0 (mod |n'|). */
%form_norm1_params(a, b, c, np, T) := [ (a*T^2 + b*T + c)/np,
                                        -(2*a*T + b),
                                        a*np ]$

/* Integer points [X,Y] with a·X² + b·X·Y + c·Y² = n', found by scanning PQa
 * convergents for solutions of P·Y² + Q·Y·k + R·k² = 1 and mapping back with
 * X = T·Y − n'·k.
 *
 * Two expansions are scanned, (Q, 2R) and (−Q, −2R), covering both roots of the
 * associated quadratic. The PQa precondition P0² ≡ D (mod Q0) holds
 * automatically: Q² − D = 4PR and 2R | 4PR.
 *
 * The (G_i, B_i) → (Y, k) pairing carries a sign that depends on which root the
 * expansion approximates. Rather than derive it, each row is TESTED against the
 * equation exactly — two candidates per row, since the form is homogeneous of
 * degree 2 and (−Y,−k) duplicates (Y,k). Exact test, so no false positives.
 *
 * Two periods: solutions of the norm-1 equation need not appear in the first
 * (TODO item 1, docs/lmm-extra-period-design.md).
 *
 * Accumulates every hit, so no early exit — a `for … unless` would be wrong
 * here, we want them all. */
%form_norm1_seeds(a, b, c, np, T, D) := block(
  [prm, P, Q, R, rows, row, out, Y, kk, sgn, expansion, u],
  prm : %form_norm1_params(a, b, c, np, T),
  P : prm[1],  Q : prm[2],  R : prm[3],
  if R = 0 then
    error("%form_norm1_seeds: R = a·n' = 0, the norm-1 form has collapsed; ",
          "the caller must use the dual or unimodular rung of the T-reduction ",
          "ladder. a=", a, " n'=", np),
  if not integerp(P) then
    error("%form_norm1_seeds: P = (aT²+bT+c)/n' is not an integer (P=", P,
          "); T=", T, " is not a root mod ", np, " — %form_class_roots is wrong"),
  if Q^2 - 4*P*R # D then
    error("%form_norm1_seeds: Q²−4PR = ", Q^2 - 4*P*R, " but D = ", D),

  out : [],
  for expansion in [[Q, 2*R], [-Q, -2*R]] do (
    rows : %pqa_periods(expansion[1], expansion[2], D, 2),
    for row in rows do (
      Y : row[6],
      for sgn in [1, -1] do (
        u : sgn*row[5],
        if integerp((u - Q*Y)/(2*R)) then (
          kk : (u - Q*Y)/(2*R),
          if P*Y^2 + Q*Y*kk + R*kk^2 = 1 then
            out : endcons([T*Y - np*kk, Y], out)
        )
      )
    )
  ),
  /* close under negation, then dedupe by exact equality, order preserved */
  out : append(out, map(lambda([p], [-p[1], -p[2]]), out)),
  block([uniq, p], uniq : [],
    for p in out do if not member(p, uniq) then uniq : endcons(p, uniq),
    uniq)
)$
```

> **SUPERSEDED BY IMPLEMENTATION — this block was corrected in place.** As
> originally planned it read `Y : row[6], kk : sgn*row[5]`, pairing `k` directly
> with `±G_i`. That pairing is dimensionally wrong (`Q0 = 2R` divides `G_i`
> identically in some cases) and provably finds **zero** solutions for valid
> inputs — e.g. `a=1,b=0,c=-2,np=1,T=0,D=8`, whose fundamental `[Y,k] = [2,3]`
> needs `k = (6−0)/2`, not `k = 6`. The correct derivation completes the square,
> `4R·(P·Y²+Q·Y·k+R·k²) = (2R·k+Q·Y)² − D·Y²`, so `u = 2R·k + Q·Y` must satisfy
> `u² − D·Y² = 4R`; setting `Y = B_i`, `u = ±G_i` tests exactly the PQa rows
> where that lands, and `k = (u − Q·Y)/(2R)` — guarded by `integerp` so a
> non-hit is skipped rather than accepted as a bogus division.
>
> The `append`/negation line is a **later** correction, from the post-merge fix
> wave: `Y = B_i` is a continued-fraction denominator and so never negative, so
> the scan only ever emits one member of each `±` pair, while the caller's
> affine lift `x = (X+α)/sc` is not sign-symmetric. Dropping the negated member
> loses whole solution classes — `x²−3xy−3y²+x+y = 0` reported "no solutions"
> when it has infinitely many. Add `check_bool("norm1_seeds ... non-empty",
> length(sds) > 0)` and a negation-closure check to the tests below; the
> original test set asserted only "every returned seed is valid", which is
> vacuously true of `[]` and is exactly how the zero-hit pairing passed review.
>
> The shipped version is `%form_norm1_seeds` in `diophantine_solver.mac`; read
> its header for the full derivation.

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: PASS for all 9 new checks; `Results: 336 passed, 0 failed`.

If "norm1_seeds case1 non-empty" fails, the `(Y,k)` pairing found nothing — check that both expansions are being scanned and that `%pqa_periods` is returning rows for `(Q,2R)` with `Q` negative (`%pqa_a` handles `Q < 0` via its second branch).

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: %form_norm1_seeds — convergent scan for P Y^2 + Q Y k + R k^2 = 1

Scans two PQa expansions over two periods and tests each convergent against the
equation exactly, rather than deriving the (G,B) -> (Y,k) sign pairing and
risking a silent error. Errors loudly on R=0, non-integral P, or a discriminant
mismatch.

Claude-Session: https://claude.ai/code/session_01EMCxzbtTbZPJZoQWqoKXgP"
```

---

## Task 7: `%form_automorph` — matrix, affine shift, and the k ladder

**This task carries the single most important assertion in the plan: case 10 → `k = 2`.** An implementation with the superseded `%pell_unit_4` even-`D` rule still emits the correct matrix and the correct shift here, and every other assertion in this task passes. Only `k = 2` fails. Do not weaken it.

**Files:**
- Modify: `diophantine_solver.mac` — insert after `%form_norm1_seeds`
- Test: `test_diophantine_solver.mac` — new `test_form_automorph()`

**Interfaces:**
- Consumes: `%pell_unit_4(D)` (Task 2)
- Produces:
  - `%automorph_kbound` — global, default `4`
  - `%automorph_mul(A, B, D)` → product of two norm-4 units `(t+u√D)/2`
  - `%form_shift(a, b, c, d, e, r, s)` → `[K, L]` or `false` if non-integral
  - `%form_automorph(a, b, c, d, e, D, kbound)` → `[[[P,Q],[R,S]], [K,L], k]`

- [ ] **Step 1: Write the failing test**

```maxima
test_form_automorph() := block([r, ok, D, e4],
  print("--- %form_automorph ---"),

  /* 149-case → Alpertron's PRIMARY recurrence, i.e. the (−r,−s) branch.
     NOT [[121,−305],[1525,−3844]]/[−140,−1760]: that is Alpertron's "and also"
     line, built from (121,305), which comes from t<0 and is unreachable by a
     ladder trying only ±(r,s) from t>0. Both are correct — they are mutual
     inverses (details §2, §10) — but only one is what this algorithm produces. */
  r : %form_automorph(5, -13, 1, -4, -4, 149, 4),
  check("automorph 149 matrix", r[1], [[-3844, 305], [-1525, 121]]),
  check("automorph 149 shift",  r[2], [-1360, -540]),
  check("automorph 149 k",      r[3], 1),

  /* anchor, also the negated branch */
  r : %form_automorph(-3, 1, 1, 2, -1, 13, 4),
  check("automorph anchor matrix", r[1], [[-4, 3], [9, -7]]),
  check("automorph anchor shift",  r[2], [1, -1]),
  check("automorph anchor k",      r[3], 1),

  /* CASE 10 — the regression guard. D=28 ≡ 0 mod 4, so a wrong %pell_unit_4
     starts the ladder one rung too high and reports k=1 while still emitting
     the right matrix and shift. details §10 */
  r : %form_automorph(1, 0, -7, 3, -2, 28, 4),
  check("automorph case10 matrix", r[1], [[127, 336], [48, 127]]),
  check("automorph case10 shift",  r[2], [237, 90]),
  check("automorph case10 k=2 (THE regression guard)", r[3], 2),

  /* zero-shift cases */
  r : %form_automorph(1, 0, -2, 0, 0, 8, 4),
  check("automorph case1 matrix", r[1], [[3, 4], [2, 3]]),
  check("automorph case1 shift",  r[2], [0, 0]),
  r : %form_automorph(1, 0, -3, 0, 0, 12, 4),
  check("automorph case2 matrix", r[1], [[2, 3], [1, 2]]),
  check("automorph case2 shift",  r[2], [0, 0]),

  /* the returned matrix must have determinant 1, and (r,s) must satisfy the
     automorph identity r² + b·r·s + a·c·s² = 1, across the whole corpus */
  ok : true,
  for cf in [[1, 0, -2, 0, 0], [1, 0, -3, 0, 0], [1, 0, -5, 0, 0],
             [1, 0, -7, 3, -2], [-3, 1, 1, 2, -1], [5, -13, 1, -4, -4],
             [3, 5, -7, 2, -3]] do
    block([aa, bb, cc2, m, P, Q, R, S, rr, ss],
      aa : cf[1], bb : cf[2], cc2 : cf[3],
      m : %form_automorph(aa, bb, cc2, cf[4], cf[5], bb^2 - 4*aa*cc2, 4)[1],
      P : m[1][1], Q : m[1][2], R : m[2][1], S : m[2][2],
      if P*S - Q*R # 1 then ok : false,
      rr : P,
      ss : if aa # 0 then R/aa else -Q/cc2,
      if rr^2 + bb*rr*ss + aa*cc2*ss^2 # 1 then ok : false),
  check_bool("automorph: det 1 and r²+brs+acs²=1 across the corpus", ok),

  /* ladder exhaustion is a loud error, and case 10 needs more than one rung */
  check_bool("automorph errors when kbound too small",
             errcatch(%form_automorph(1, 0, -7, 3, -2, 28, 1)) = []),

  /* the documented default */
  check("automorph kbound default", %automorph_kbound, 4),

  print("")
)$
```

Register after `test_form_norm1_seeds(),`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: FAIL — `%form_automorph` undefined.

- [ ] **Step 3: Write minimal implementation**

```maxima
/* Default ladder bound for %form_automorph. The measured maximum is k = 2 over
 * 88,040 coefficient tuples (68,040 exhaustive + 20,000 random, zero
 * exhaustions at kmax=400), so 4 is a 2× margin on a rung that costs one 2×2
 * multiply plus a divisibility test. The bound is EMPIRICAL, not proved — which
 * is why exhausting it is a loud error rather than a silent fallback.
 * Reproduce with scratch/verify_automorph_ladder.mac. details §10 */
%automorph_kbound : 4$

/* Product of two solutions of t² − D·u² = 4, as elements (t+u√D)/2 of norm 1:
 *   (t1+u1√D)/2 · (t2+u2√D)/2 = ((t1t2+D·u1u2)/2 + (t1u2+t2u1)/2·√D)/2 */
%automorph_mul(A, B, D) := [ (A[1]*B[1] + D*A[2]*B[2])/2,
                             (A[1]*B[2] + B[1]*A[2])/2 ]$

/* The affine shift [K,L] for automorph parameters (r,s), or false when it is
 * not integral. docs/alpertron-methods.md §6.4; verified to reproduce
 * Alpertron's published output bit-for-bit, including WHICH of the four sign
 * combinations are integral (details §5).
 *   den = 4ac − b² = −D, so it is never zero on this path. */
%form_shift(a, b, c, d, e, r, s) := block([den, P, S, tr2, w, K, L],
  den : 4*a*c - b^2,
  P : r,  S : r + b*s,
  tr2 : P + S - 2,
  w : b - b*r - 2*a*c*s,
  K : (c*d*tr2 + e*w) / den,
  L : (d*w + a*e*tr2) / den + d*s,
  if integerp(K) and integerp(L) then [K, L] else false
)$

/* The form automorph as an affine map: 2×2 matrix [[P,Q],[R,S]] plus shift
 * [K,L], together with the ladder index k that produced it.
 *
 * (r,s) comes from the t²−Du²=4 unit via r=(t−bu)/2, s=u, which satisfies
 * r² + b·r·s + a·c·s² = 1; the matrix is P=r, Q=−c·s, R=a·s, S=r+b·s.
 *
 * Ladder: for k = 1,2,… try (rₖ,sₖ) and then (−rₖ,−sₖ); the first integral
 * shift wins. The negated branch is load-bearing — 3 of the 7 corpus equations
 * need it (details §10). Note r²+brs+acs²=1 has FOUR solutions per unit (two
 * roots in r, times ±u); trying only ±(r,s) from t>0 reaches two of them and
 * deterministically selects Alpertron's primary recurrence over its inverse.
 * Both are correct. Do not "fix" this by widening the search.
 *
 * Uses catch/throw: the first integral rung is the answer and nothing after it
 * matters, and `return` inside the `for` would exit only the loop. */
%form_automorph(a, b, c, d, e, D, kbound) := catch(block(
  [e4, cur, k, r, s, sh],
  if D <= 0 or %is_perfect_square(D) then
    error("%form_automorph: D must be a positive non-square, got ", D),
  if not integerp(kbound) or kbound < 1 then
    error("%form_automorph: kbound must be a positive integer, got ", kbound),
  e4 : %pell_unit_4(D),
  cur : e4,
  for k : 1 thru kbound do (
    r : (cur[1] - b*cur[2])/2,  s : cur[2],
    sh : %form_shift(a, b, c, d, e, r, s),
    if sh = false then (
      sh : %form_shift(a, b, c, d, e, -r, -s),
      if sh # false then (r : -r,  s : -s)
    ),
    if sh # false then
      throw([ [[r, -c*s], [a*s, r + b*s]], sh, k ]),
    cur : %automorph_mul(cur, e4, D)
  ),
  error("%form_automorph: no integral affine shift within kbound = ", kbound,
        " automorph powers; the shift-integrality ladder is exhausted. ",
        "a=", a, " b=", b, " c=", c, " d=", d, " e=", e, " D=", D)
))$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: PASS for all 14 new checks; `Results: 350 passed, 0 failed`.

If **only** "automorph case10 k=2" fails while its matrix and shift pass, `%pell_unit_4` has the `D ≡ 0 mod 4` branch wrong — go back to Task 2. That is exactly the failure this assertion exists to catch.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: %form_automorph — form automorph matrix, affine shift, and k ladder

Ladder tries (r,s) then (-r,-s) per power of the t^2-Du^2=4 unit; the negated
branch is needed by 3 of the 7 corpus equations. kbound defaults to 4, a 2x
margin on a measured max of 2 over 88040 tuples, with loud failure on
exhaustion since the bound is empirical.

Case 10 pinning k=2 is the regression guard for the D = 0 mod 4 branch of
%pell_unit_4: a wrong unit still emits the right matrix and shift there, and
only k exposes it.

Claude-Session: https://claude.ai/code/session_01EMCxzbtTbZPJZoQWqoKXgP"
```

---

## Task 8: `%invert_recurrence` and `diophantine_invert_recurrence`

**Files:**
- Modify: `diophantine_solver.mac` — `%invert_recurrence` after `%form_automorph`; `diophantine_invert_recurrence` at the end of Section L (after `diophantine_instantiate_closed_form`, ends line 1773)
- Test: `test_diophantine_solver.mac` — new `test_invert_recurrence()`

**Interfaces:**
- Consumes: nothing new
- Produces:
  - `%invert_recurrence(Pm, sh)` → `[Pm', sh']`, the affine inverse. Errors unless `det(Pm) = 1`.
  - `diophantine_invert_recurrence(rec)` → same `[x[n+1] = …, y[n+1] = …]` shape in and out. **Public.**

- [ ] **Step 1: Write the failing test**

```maxima
test_invert_recurrence() := block([inv, rec, back, roundtrip],
  print("--- %invert_recurrence ---"),

  /* Alpertron's A2 → A1, including the shift. details §2 */
  inv : %invert_recurrence([[121, -305], [1525, -3844]], [-140, -1760]),
  check("invert A2 matrix", inv[1], [[-3844, 305], [-1525, 121]]),
  check("invert A2 shift",  inv[2], [-1360, -540]),

  /* and back again */
  inv : %invert_recurrence([[-3844, 305], [-1525, 121]], [-1360, -540]),
  check("invert A1 matrix", inv[1], [[121, -305], [1525, -3844]]),
  check("invert A1 shift",  inv[2], [-140, -1760]),

  /* det ≠ 1 is a loud error */
  check_bool("invert errors on det≠1",
             errcatch(%invert_recurrence([[2, 0], [0, 2]], [0, 0])) = []),

  /* public wrapper: round-trip on the equation form */
  rec : [subvar(x, n+1) = -3844*subvar(x, n) + 305*subvar(y, n) - 1360,
         subvar(y, n+1) = -1525*subvar(x, n) + 121*subvar(y, n) - 540],
  back : diophantine_invert_recurrence(rec),
  check("invert_recurrence public x",
        ratsimp(rhs(back[1])),
        ratsimp(121*subvar(x, n) - 305*subvar(y, n) - 140)),
  check("invert_recurrence public y",
        ratsimp(rhs(back[2])),
        ratsimp(1525*subvar(x, n) - 3844*subvar(y, n) - 1760)),

  roundtrip : diophantine_invert_recurrence(back),
  check("invert_recurrence round-trip x",
        ratsimp(rhs(roundtrip[1]) - rhs(rec[1])), 0),
  check("invert_recurrence round-trip y",
        ratsimp(rhs(roundtrip[2]) - rhs(rec[2])), 0),

  print("")
)$
```

Register after `test_form_automorph(),`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: FAIL — `%invert_recurrence` undefined.

- [ ] **Step 3: Write minimal implementation**

In Section I, after `%form_automorph`:

```maxima
/* Affine inverse of T(x,y) = (P·x+Q·y+K, R·x+S·y+L) with Pm=[[P,Q],[R,S]],
 * sh=[K,L]. The 2×2 block is a unit power so det = 1 and the inverse is
 * integral: Pm' = [[S,−Q],[−R,P]], sh' = −Pm'·sh.
 *
 * Orbits are bi-infinite and seeds sit mid-orbit, so walking backward is not
 * optional — it is how the canonical seed is found (%canonical_seed) and how
 * negative indices are instantiated (Section L). A hand-written copy of this
 * inverse currently sits inline in %same_orbit; this retires one instance of
 * TODO item 4. Straight-line code. */
%invert_recurrence(Pm, sh) := block([P, Q, R, S, K, L, det],
  P : Pm[1][1], Q : Pm[1][2], R : Pm[2][1], S : Pm[2][2],
  K : sh[1],    L : sh[2],
  det : P*S - Q*R,
  if det # 1 then
    error("%invert_recurrence: the 2×2 block must have determinant 1, got ",
          det, "; Pm = ", Pm),
  [ [[S, -Q], [-R, P]],
    [ -(S*K - Q*L), -(-R*K + P*L) ] ]
)$
```

At the end of Section L (after `diophantine_instantiate_closed_form`):

```maxima
/*
 * diophantine_invert_recurrence(rec) takes the clean recurrence form
 *   [x[n+1] = P·x[n]+Q·y[n]+K,  y[n+1] = R·x[n]+S·y[n]+L]
 * and returns the same shape describing the inverse map, so a caller can walk
 * an orbit backward without inverting anything itself.
 *
 * The inverse is NOT emitted in solver output: Alpertron prints one, but it is
 * the same recurrence, and printing both reads as two independent families when
 * there is one (details §2). This is a tool, not a result.
 *
 * The output is built from the matrix returned by %invert_recurrence rather
 * than by re-extracting coefficients from freshly constructed expressions —
 * the ratcoeff + subst(vars=0) pattern TODO item 4 flags at %cf_split.
 * Extraction on the INPUT is unavoidable, and mirrors %hyp_recurrence.
 */
diophantine_invert_recurrence(rec) := block(
  [xn1, yn1, rx, ry, v1, v2, idx, xn, yn, P, Q, K, R, S, L, inv, Pm2, sh2],
  if not listp(rec) or length(rec) # 2 then
    error("diophantine_invert_recurrence: expected a two-element list ",
          "[x[n+1] = ..., y[n+1] = ...]; got: ", rec),
  xn1 : lhs(rec[1]),  yn1 : lhs(rec[2]),
  rx  : rhs(rec[1]),  ry  : rhs(rec[2]),
  v1  : op(xn1),      v2  : op(yn1),
  idx : first(args(xn1)) - 1,           /* x[n+1] → n */
  xn  : subvar(v1, idx),  yn : subvar(v2, idx),
  P : ratcoeff(rx, xn),  Q : ratcoeff(rx, yn),
  K : subst([xn = 0, yn = 0], rx),
  R : ratcoeff(ry, xn),  S : ratcoeff(ry, yn),
  L : subst([xn = 0, yn = 0], ry),
  inv : %invert_recurrence([[P, Q], [R, S]], [K, L]),
  Pm2 : inv[1],  sh2 : inv[2],
  [ xn1 = Pm2[1][1]*xn + Pm2[1][2]*yn + sh2[1],
    yn1 = Pm2[2][1]*xn + Pm2[2][2]*yn + sh2[2] ]
)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: PASS for all 9 new checks; `Results: 359 passed, 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: %invert_recurrence + public diophantine_invert_recurrence

Affine inverse of the recurrence, asserted to have determinant 1. Needed for the
canonical seed descent and for negative-index instantiation. The inverse is a
tool, not output: Alpertron prints one but it is the same recurrence, and
printing both reads as two independent families when there is one.

Claude-Session: https://claude.ai/code/session_01EMCxzbtTbZPJZoQWqoKXgP"
```

---

## Task 9: `%canonical_seed` — orbit-minimal representative

Canonicalising *before* dedup makes orbit-equal points literally equal, so dedup becomes `member` instead of `%same_orbit`'s bounded bidirectional walk — removing a whole class of "was the bound large enough?" doubt.

**Files:**
- Modify: `diophantine_solver.mac` — insert after `%invert_recurrence`
- Test: `test_diophantine_solver.mac` — new `test_canonical_seed()`

**Interfaces:**
- Consumes: `%invert_recurrence(Pm, sh)` (Task 8)
- Produces:
  - `%pt_less(p, q)` → true iff `p` precedes `q` under `(|x|+|y|, x, y)` lexicographically
  - `%canonical_seed(pt, Pm, sh)` → the orbit-minimal point reachable from `pt`

- [ ] **Step 1: Write the failing test**

```maxima
test_canonical_seed() := block([Pm, sh, orbit, cur, i, ok, inv, Pmi, shi],
  print("--- %canonical_seed ---"),

  check_bool("pt_less by norm",    %pt_less([1, 0], [3, 4])),
  check_bool("pt_less tie by x",   %pt_less([-2, 1], [2, 1])),
  check_not("pt_less irreflexive", %pt_less([1, 0], [1, 0])),

  /* anchor orbit: walk ±6 steps from the known minimal seed [1,0] and assert
     every point canonicalises back to it. details §1, §6 */
  Pm : [[-4, 3], [9, -7]],  sh : [1, -1],
  inv : %invert_recurrence(Pm, sh),  Pmi : inv[1],  shi : inv[2],
  orbit : [[1, 0]],
  cur : [1, 0],
  for i : 1 thru 6 do (
    cur : [Pm[1][1]*cur[1] + Pm[1][2]*cur[2] + sh[1],
           Pm[2][1]*cur[1] + Pm[2][2]*cur[2] + sh[2]],
    orbit : endcons(cur, orbit)),
  cur : [1, 0],
  for i : 1 thru 6 do (
    cur : [Pmi[1][1]*cur[1] + Pmi[1][2]*cur[2] + shi[1],
           Pmi[2][1]*cur[1] + Pmi[2][2]*cur[2] + shi[2]],
    orbit : endcons(cur, orbit)),
  check("anchor orbit has 13 distinct points", length(setify(orbit)), 13),

  ok : true,
  for cur in orbit do
    if %canonical_seed(cur, Pm, sh) # [1, 0] then ok : false,
  check_bool("anchor: all 13 orbit points canonicalise to [1,0]", ok),

  /* every point of the orbit still satisfies the anchor equation, so the test
     orbit is real and not an artefact of a wrong matrix */
  ok : true,
  for cur in orbit do
    if -3*cur[1]^2 + cur[1]*cur[2] + cur[2]^2 + 2*cur[1] - cur[2] + 1 # 0 then
      ok : false,
  check_bool("anchor test orbit satisfies F=0", ok),

  /* a seed already minimal is returned unchanged */
  check("canonical_seed fixed point", %canonical_seed([1, 0], Pm, sh), [1, 0]),

  print("")
)$
```

Register after `test_invert_recurrence(),`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: FAIL — `%pt_less` undefined.

- [ ] **Step 3: Write minimal implementation**

```maxima
/* Total order on integer points: (|x|+|y|, x, y) lexicographically. Total, so
 * the orbit minimum is unique and canonicalisation is deterministic — unlike a
 * CF-order-dependent choice of seed. */
%pt_less(p, q) := block([np, nq],
  np : abs(p[1]) + abs(p[2]),
  nq : abs(q[1]) + abs(q[2]),
  is( np < nq
      or (np = nq and (p[1] < q[1]
                       or (p[1] = q[1] and p[2] < q[2]))) )
)$

/* The orbit-minimal point reachable from pt under the affine recurrence,
 * descending to whichever of the forward or backward neighbour is smaller.
 *
 * Terminating at a local minimum is safe, not a heuristic: |trace| > 2 for a
 * non-square D, so points grow geometrically in BOTH directions away from a
 * single minimum — the orbit is V-shaped under this norm and has no second
 * basin to get stuck in.
 *
 * Canonicalising before dedup makes orbit-equal points literally equal, so the
 * caller dedupes with `member` rather than %same_orbit's bounded walk.
 *
 * The guard is a bug detector, not a search bound: reaching it means |trace| ≤ 2
 * and the caller handed us something that is not a hyperbolic automorph. */
%canonical_seed(pt, Pm, sh) := block(
  [inv, Pmi, shi, cur, fwd, bwd, best, moved, guard],
  inv : %invert_recurrence(Pm, sh),
  Pmi : inv[1],  shi : inv[2],
  cur : pt,  moved : true,  guard : 0,
  while moved and guard < 10000 do (
    moved : false,
    guard : guard + 1,
    fwd : [Pm[1][1]*cur[1] + Pm[1][2]*cur[2] + sh[1],
           Pm[2][1]*cur[1] + Pm[2][2]*cur[2] + sh[2]],
    bwd : [Pmi[1][1]*cur[1] + Pmi[1][2]*cur[2] + shi[1],
           Pmi[2][1]*cur[1] + Pmi[2][2]*cur[2] + shi[2]],
    best : cur,
    if %pt_less(fwd, best) then best : fwd,
    if %pt_less(bwd, best) then best : bwd,
    if best # cur then (cur : best,  moved : true)
  ),
  if guard >= 10000 then
    error("%canonical_seed: descent failed to terminate after 10000 steps; ",
          "|trace| ≤ 2? Pm = ", Pm, " sh = ", sh, " from pt = ", pt),
  cur
)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: PASS for all 7 new checks; `Results: 366 passed, 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: %canonical_seed — deterministic orbit-minimal representative

Descends to the orbit minimum under (|x|+|y|, x, y), which is total, so the
choice of seed no longer depends on CF ordering. Canonicalising before dedup
makes orbit-equal points literally equal, replacing %same_orbit's bounded
bidirectional walk with member and removing the 'was the bound large enough'
question.

Claude-Session: https://claude.ai/code/session_01EMCxzbtTbZPJZoQWqoKXgP"
```

---

## Task 10: Backward walk in `diophantine_instantiate_recurrence`

**Defect 3, and a prerequisite of defect 2.** This must land *before* the class count narrows in Task 13: today's redundant seeds accidentally buy backward coverage, so narrowing first would regress reachability from 7 of 11 to 6 of 11 (details §7).

**Files:**
- Modify: `diophantine_solver.mac` — replace `diophantine_instantiate_recurrence` (lines 1703–1745, comment block included)
- Test: `test_diophantine_solver.mac` — new `test_instantiate_backward()`; existing `test_instantiation()` must keep passing unchanged

**Interfaces:**
- Consumes: `%invert_recurrence(Pm, sh)` (Task 8)
- Produces: `diophantine_instantiate_recurrence(rec_sol, n, i, j)` — same signature and same return shape (one sublist of `[v1 = val, v2 = val]` per seed), now accepting `i < 0`. Requires `i <= j`.

- [ ] **Step 1: Write the failing test**

```maxima
test_instantiate_backward() := block(
  [rec_sol, pts, ok, p, F, fwd, cf, cfpts, k],
  print("--- instantiate: backward walk ---"),

  F(xa, ya) := -3*xa^2 + xa*ya + ya^2 + 2*xa - ya + 1,

  /* the anchor's single minimal class, built by hand so this task does not
     depend on the dispatcher switch (Task 13) */
  rec_sol : [ recurrence = [subvar(x, n+1) = -4*subvar(x, n) + 3*subvar(y, n) + 1,
                            subvar(y, n+1) =  9*subvar(x, n) - 7*subvar(y, n) - 1],
              seeds = [[x = 1, y = 0]] ],

  /* negative indices are now accepted */
  pts : diophantine_instantiate_recurrence(rec_sol, n, -5, 5)[1],
  check("backward: 11 points from -5..5", length(pts), 11),

  ok : true,
  for p in pts do
    if ratsimp(F(rhs(p[1]), rhs(p[2]))) # 0 then ok : false,
  check_bool("backward: all 11 satisfy F=0", ok),

  check("backward: index 0 is the seed", pts[6], [x = 1, y = 0]),

  /* i = 0 still reproduces today's behaviour exactly */
  fwd : diophantine_instantiate_recurrence(rec_sol, n, 0, 4)[1],
  check("backward: i=0 unchanged, 5 points", length(fwd), 5),
  check("backward: i=0 starts at seed", fwd[1], [x = 1, y = 0]),
  check("backward: i=0 agrees with -5..5 slice", fwd, rest(pts, 5)),

  /* differential check against the already-working backward path */
  cf : diophantine_closed_form(rec_sol),
  cfpts : diophantine_instantiate_closed_form(cf, n, -5, 5)[1],
  ok : true,
  for k : 1 thru 11 do
    if rhs(cfpts[k][1]) # rhs(pts[k][1]) or rhs(cfpts[k][2]) # rhs(pts[k][2]) then
      ok : false,
  check_bool("backward: agrees with closed form over -5..5", ok),

  /* guards */
  check_bool("backward: errors when i > j",
             errcatch(diophantine_instantiate_recurrence(rec_sol, n, 3, 1)) = []),
  check_bool("backward: errors on non-integer i",
             errcatch(diophantine_instantiate_recurrence(rec_sol, n, 1.5, 3)) = []),

  print("")
)$
```

Register after `test_instantiation(),`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -30`
Expected: FAIL — the first check errors, because `diophantine_instantiate_recurrence` still rejects `i < 0` with "negative start index not supported".

- [ ] **Step 3: Write minimal implementation**

Replace `diophantine_instantiate_recurrence` and its comment block (lines 1703–1745) with:

```maxima
/*
 * diophantine_instantiate_recurrence(rec_sol, n, i, j) walks the
 * recurrence+seeds description of an infinite hyperbolic family and
 * returns the concrete integer points for indices i..j (inclusive),
 * one nested sublist per seed. The seed is the index-0 point.
 *
 * Orbits are BI-INFINITE and seeds sit mid-orbit, so negative indices are not a
 * nicety: with one canonical seed per orbit, forward-only iteration reaches 6 of
 * the anchor's 11 smallest solutions (details §7). The inverse map is computed
 * ONCE via %invert_recurrence and applied |i| times to reach the starting index;
 * never invert per step.
 *
 * Arithmetic on the forward leg is delegated to Maxima's substitution engine, as
 * before: at index k the next point is subst(current, subst(n = k, recurrence)).
 */
diophantine_instantiate_recurrence(rec_sol, n, i, j) := block(
  [rec, seeds, v1, v2, idx, xn, yn, P, Q, K, R, S, L, inv, Pmi, shi,
   out, sd, cur, k, pts, start],
  rec   : assoc(recurrence, rec_sol),
  seeds : assoc(seeds, rec_sol),
  if rec = false or seeds = false then
    error("diophantine_instantiate_recurrence: expected an infinite hyperbolic ",
          "result with `recurrence` and `seeds` fields; got: ", rec_sol),
  if not integerp(i) or not integerp(j) then
    error("diophantine_instantiate_recurrence: i and j must be integers; got: ",
          i, " ", j),
  if i > j then
    error("diophantine_instantiate_recurrence: require i <= j; got i = ", i,
          ", j = ", j),

  v1 : op(lhs(rec[1])),  v2 : op(lhs(rec[2])),
  start : min(i, 0),

  /* the inverse, built once, only when we actually walk backward */
  if start < 0 then (
    idx : first(args(lhs(rec[1]))) - 1,
    xn : subvar(v1, idx),  yn : subvar(v2, idx),
    P : ratcoeff(rhs(rec[1]), xn),  Q : ratcoeff(rhs(rec[1]), yn),
    K : subst([xn = 0, yn = 0], rhs(rec[1])),
    R : ratcoeff(rhs(rec[2]), xn),  S : ratcoeff(rhs(rec[2]), yn),
    L : subst([xn = 0, yn = 0], rhs(rec[2])),
    inv : %invert_recurrence([[P, Q], [R, S]], [K, L]),
    Pmi : inv[1],  shi : inv[2]
  ),

  out : [],
  for sd in seeds do (
    cur : [rhs(sd[1]), rhs(sd[2])],
    /* step back to `start` */
    for k : 1 thru -start do
      cur : [Pmi[1][1]*cur[1] + Pmi[1][2]*cur[2] + shi[1],
             Pmi[2][1]*cur[1] + Pmi[2][2]*cur[2] + shi[2]],
    /* then walk forward to j, collecting from i */
    pts : [],
    for k : start thru j do (
      if k >= i then pts : endcons([v1 = cur[1], v2 = cur[2]], pts),
      if k < j then
        cur : [ratsimp(subst([subvar(v1, k) = cur[1], subvar(v2, k) = cur[2]],
                             subst(n = k, rhs(rec[1])))),
               ratsimp(subst([subvar(v1, k) = cur[1], subvar(v2, k) = cur[2]],
                             subst(n = k, rhs(rec[2]))))]
    ),
    out : endcons(pts, out)
  ),
  out
)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -30`
Expected: PASS for all 9 new checks **and** every check in the existing `test_instantiation()` still passing; `Results: 375 passed, 0 failed`.

The existing `test_instantiation()` is the regression gate here — if any of its checks flip, the forward path changed shape and the rewrite is wrong.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: backward walk in diophantine_instantiate_recurrence

Orbits are bi-infinite and seeds sit mid-orbit, so forward-only iteration
reaches 6 of the anchor's 11 smallest solutions once the class count is correct.
Inverts once via %invert_recurrence and steps back |i| times, never per step.

This lands BEFORE the class count narrows: today's redundant seeds accidentally
buy backward coverage, so narrowing first would regress reachability.

Claude-Session: https://claude.ai/code/session_01EMCxzbtTbZPJZoQWqoKXgP"
```

---

## Task 11: `%form_unimodular_sub` — third rung of the T-reduction ladder

Only reached when `gcd(a,b,n') ≠ 1` **and** `gcd(b,c,n') ≠ 1`. No corpus equation exercises it, so it needs its own constructed tests.

**Files:**
- Modify: `diophantine_solver.mac` — insert after `%canonical_seed`
- Test: `test_diophantine_solver.mac` — new `test_form_unimodular_sub()`

**Interfaces:**
- Consumes: `gcdex`
- Produces: `%form_unimodular_sub(a, b, c, np)` → `[i, j, m, q, a2, b2, c2]` with `i·q − j·m = 1` and `gcd(a2, np) = 1`, where substituting `X = i·X' + j·Y'`, `Y = m·X' + q·Y'` sends `aX²+bXY+cY²` to `a2·X'²+b2·X'Y'+c2·Y'²`.

- [ ] **Step 1: Write the failing test**

```maxima
test_form_unimodular_sub() := block([r, i, j, m, q, a2, b2, c2, lhs_e, rhs_e],
  print("--- %form_unimodular_sub ---"),

  /* 2X²+6XY+3Y² with n'=6: gcd(a,n')=2 and gcd(c,n')=3, so both the primary
     and dual rungs are unavailable — and, crucially, the two obstructions come
     from DIFFERENT primes, which is what makes the rung solvable at all.
     D = 36−24 = 12, non-square. */
  r : %form_unimodular_sub(2, 6, 3, 6),
  i : r[1], j : r[2], m : r[3], q : r[4],
  a2 : r[5], b2 : r[6], c2 : r[7],
  check("unimodular det", i*q - j*m, 1),
  check_bool("unimodular makes gcd(a',n')=1", gcd(a2, 6) = 1),

  /* the substitution must be an algebraic identity */
  lhs_e : ratsimp(subst([X = i*XX + j*YY, Y = m*XX + q*YY],
                        2*X^2 + 6*X*Y + 3*Y^2)),
  rhs_e : ratsimp(a2*XX^2 + b2*XX*YY + c2*YY^2),
  check("unimodular substitution is an identity", ratsimp(lhs_e - rhs_e), 0),

  /* the discriminant is a unimodular invariant */
  check("unimodular preserves discriminant", b2^2 - 4*a2*c2, 6^2 - 4*2*3),

  /* a second case, with a larger modulus */
  r : %form_unimodular_sub(3, 15, 5, 15),
  i : r[1], j : r[2], m : r[3], q : r[4],
  a2 : r[5], b2 : r[6], c2 : r[7],
  check("unimodular2 det", i*q - j*m, 1),
  check_bool("unimodular2 makes gcd(a',n')=1", gcd(a2, 15) = 1),
  lhs_e : ratsimp(subst([X = i*XX + j*YY, Y = m*XX + q*YY],
                        3*X^2 + 15*X*Y + 5*Y^2)),
  rhs_e : ratsimp(a2*XX^2 + b2*XX*YY + c2*YY^2),
  check("unimodular2 substitution is an identity", ratsimp(lhs_e - rhs_e), 0),

  /* the rung has a real precondition: when ONE prime divides all of a, b, c and
     n', no change of basis can make the leading coefficient coprime to n' —
     a·i²+b·i·m+c·m² inherits the common factor. Exhaustion must be loud. */
  check_bool("unimodular errors when no (i,m) can work",
             errcatch(%form_unimodular_sub(2, 6, 2, 2)) = []),

  print("")
)$
```

> **SUPERSEDED BY IMPLEMENTATION — this block was corrected in place.** The two
> inputs originally planned here, `%form_unimodular_sub(2, 6, 2, 2)` and
> `%form_unimodular_sub(6, 12, 6, 6)`, are **mathematically impossible**: in each
> one a single prime (`2`, and `2` and `3` respectively) divides `a`, `b`, `c`
> *and* `n'`, so `a·i² + b·i·m + c·m² ≡ 0 (mod p)` for every `(i,m)` and no
> unimodular change of basis exists. The rung is solvable only when the primary
> and dual obstructions trace back to *different* primes. They are replaced above
> by two verified cases — `(2,6,3,6)` with the distinct primes `2` and `3`, and
> `(3,15,5,15)` — plus `(2,6,2,2)` retained in its correct role, as the input on
> which exhaustion must be a loud error.
>
> Note also that the rung predicates named in this plan were `gcd(a,b,n')` and
> `gcd(b,c,n')` throughout. The post-merge fix wave corrected them to
> `gcd(a,n')` and `gcd(c,n')` — see `%solve_hyperbolic_legendre` and the ⚠️ note
> at `docs/alpertron-methods.md` §6.1. This function's own internal test,
> `gcd(a2, np) = 1`, was always on the leading coefficient alone and was right.

Register after `test_canonical_seed(),`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: FAIL — `%form_unimodular_sub` undefined.

- [ ] **Step 3: Write minimal implementation**

```maxima
/* Third rung of the T-reduction ladder: when neither gcd(a,b,n')=1 (primary)
 * nor gcd(b,c,n')=1 (dual) holds, change basis by a unimodular substitution
 *   X = i·X' + j·Y',  Y = m·X' + q·Y',   i·q − j·m = 1
 * chosen so that the new leading coefficient is coprime to n', which restores
 * the primary rung. docs/alpertron-methods.md §6.1.
 *
 * Search order is Alpertron's: 0 ≤ i < |n'|, 0 ≤ m ≤ i+1, first coprime (i,m)
 * with gcd(a·i²+b·i·m+c·m², n') = 1. j and q come from gcdex: gcdex(i,m)
 * returns [u,v,g] with u·i+v·m = g, so for g = 1 taking q = u, j = −v gives
 * i·q − j·m = i·u + v·m = 1.
 *
 * SUBSTITUTION COEFFICIENTS ARE i,j,m,q — not Alpertron's i,j,m,n, because n
 * is already the homogenized constant from stage 1.
 *
 * This rung subsumes a case TODO item 2 rejects: with a = 0 the norm-1 form
 * collapses (R = a·n' = 0) so the primary rung is invalid, but the dual rung
 * covers it whenever c ≠ 0, and a = c = 0 means Δ = b² is a perfect square and
 * never reaches here. a = 0 stops being a special case.
 *
 * Uses catch/throw: the first usable (i,m) is the answer and the enclosing
 * double loop must be abandoned entirely — a flag would not stop either loop. */
%form_unimodular_sub(a, b, c, np) := catch(block([i, m, u, v, g, jj, qq, a2],
  if np = 0 then
    error("%form_unimodular_sub: n' must be nonzero"),
  for i : 0 thru abs(np) - 1 do
    for m : 0 thru i + 1 do
      if gcd(i, m) = 1 then (
        a2 : a*i^2 + b*i*m + c*m^2,
        if gcd(a2, np) = 1 then (
          g  : gcdex(i, m),
          u  : g[1],  v : g[2],
          qq : u,  jj : -v,
          throw([ i, jj, m, qq,
                  a2,
                  2*a*i*jj + b*(i*qq + jj*m) + 2*c*m*qq,
                  a*jj^2 + b*jj*qq + c*qq^2 ])
        )
      ),
  error("%form_unimodular_sub: no unimodular (i,m) with 0 ≤ i < ", abs(np),
        " makes the leading coefficient coprime to n' = ", np,
        "; a=", a, " b=", b, " c=", c)
))$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: PASS for all 8 new checks; `Results: 383 passed, 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: %form_unimodular_sub — third rung of the T-reduction ladder

Change of basis restoring gcd(a', n') = 1 when neither the primary nor the dual
rung applies. No corpus equation reaches it, so it is tested by construction:
determinant 1, coprimality achieved, substitution verified as an algebraic
identity, discriminant preserved.

Named i,j,m,q rather than Alpertron's i,j,m,n since n is the homogenized
constant.

Claude-Session: https://claude.ai/code/session_01EMCxzbtTbZPJZoQWqoKXgP"
```

---

## Task 12: `%solve_hyperbolic_legendre` — the orchestrator

Wires all five stages. Still **not** reachable from the dispatcher — Task 13 does that — so this task can be verified in isolation against the old path.

**Files:**
- Modify: `diophantine_solver.mac` — insert after `%form_unimodular_sub`, before `%solve_hyperbolic`
- Test: `test_diophantine_solver.mac` — new `test_solve_hyperbolic_legendre()`

**Interfaces:**
- Consumes: `%legendre_homogenize`, `%form_square_scales`, `%form_class_roots`, `%form_norm1_seeds`, `%form_unimodular_sub`, `%form_automorph`, `%canonical_seed`, `%automorph_kbound`
- Produces: `%solve_hyperbolic_legendre(coeffs, vars)` → same association-list shape as `%solve_hyperbolic`:
  - no solutions: `[infinite_p = false, solutions = [], method = "legendre_congruence"]`
  - otherwise: `[infinite_p = true, automorph = [r,s], automorph_power = k, classes = [[seed = [x,y], recurrence_matrix = [[P,Q],[R,S]], shift = [K,L]], …], method = "legendre_congruence"]`

- [ ] **Step 1: Write the failing test**

```maxima
test_solve_hyperbolic_legendre() := block([res, cls, ok, cc, sd, seeds],
  print("--- %solve_hyperbolic_legendre ---"),

  /* case 1: x²−2y²−1 */
  res : %solve_hyperbolic_legendre([1, 0, -2, 0, 0, -1], [x, y]),
  check("legendre case1 infinite", assoc(infinite_p, res), true),
  check("legendre case1 method", assoc(method, res), "legendre_congruence"),
  check("legendre case1 automorph", assoc(automorph, res), [3, 2]),
  check("legendre case1 automorph_power", assoc(automorph_power, res), 1),
  cls : assoc(classes, res),
  ok : true,
  for cc in cls do (
    sd : assoc(seed, cc),
    if sd[1]^2 - 2*sd[2]^2 - 1 # 0 then ok : false),
  check_bool("legendre case1 seeds satisfy F=0", ok),

  /* case 2: 4 → 2 classes (details §6) */
  res : %solve_hyperbolic_legendre([1, 0, -3, 0, 0, -1], [x, y]),
  check("legendre case2 classes", length(assoc(classes, res)), 2),
  ok : true,
  for cc in assoc(classes, res) do (
    sd : assoc(seed, cc),
    if sd[1]^2 - 3*sd[2]^2 - 1 # 0 then ok : false),
  check_bool("legendre case2 seeds satisfy F=0", ok),

  /* anchor: 6 → 1 class, seed [1,0] (details §1, §6) */
  res : %solve_hyperbolic_legendre([-3, 1, 1, 2, -1, 1], [x, y]),
  check("legendre anchor classes", length(assoc(classes, res)), 1),
  check("legendre anchor seed", assoc(seed, assoc(classes, res)[1]), [1, 0]),
  check("legendre anchor matrix",
        assoc(recurrence_matrix, assoc(classes, res)[1]), [[-4, 3], [9, -7]]),
  check("legendre anchor shift",
        assoc(shift, assoc(classes, res)[1]), [1, -1]),

  /* 149-case: 2 orbits, seeds (9,3) and (34,13) (details §2) */
  res : %solve_hyperbolic_legendre([5, -13, 1, -4, -4, -15], [x, y]),
  check("legendre 149 classes", length(assoc(classes, res)), 2),
  seeds : makelist(assoc(seed, cc), cc, assoc(classes, res)),
  ok : true,
  for cc in assoc(classes, res) do (
    sd : assoc(seed, cc),
    if 5*sd[1]^2 - 13*sd[1]*sd[2] + sd[2]^2 - 4*sd[1] - 4*sd[2] - 15 # 0 then
      ok : false),
  check_bool("legendre 149 seeds satisfy F=0", ok),

  /* case 8 and case 10 unchanged in count */
  res : %solve_hyperbolic_legendre([1, 0, -5, 0, 0, -4], [x, y]),
  check("legendre case8 classes", length(assoc(classes, res)), 6),
  res : %solve_hyperbolic_legendre([1, 0, -7, 3, -2, -5], [x, y]),
  check("legendre case10 classes", length(assoc(classes, res)), 2),
  check("legendre case10 automorph_power", assoc(automorph_power, res), 2),

  /* C2: insoluble stays insoluble, and must NOT claim infinitude */
  res : %solve_hyperbolic_legendre([3, 5, -7, 2, -3, -11], [x, y]),
  check("legendre C2 infinite_p false", assoc(infinite_p, res), false),
  check("legendre C2 no solutions", assoc(solutions, res), []),
  check("legendre C2 method", assoc(method, res), "legendre_congruence"),

  /* no two classes share an orbit — the property the old count assertion was
     proxying for */
  res : %solve_hyperbolic_legendre([-3, 1, 1, 2, -1, 1], [x, y]),
  cls : assoc(classes, res),
  check_bool("legendre anchor seeds are orbit-distinct",
             length(setify(makelist(assoc(seed, cc), cc, cls))) = length(cls)),

  print("")
)$
```

Register after `test_form_unimodular_sub(),`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -30`
Expected: FAIL — `%solve_hyperbolic_legendre` undefined.

- [ ] **Step 3: Write minimal implementation**

```maxima
/* The Legendre/congruence hyperbolic solver: Δ > 0 and non-square.
 *
 * Five stages (spec §1):
 *   1. %legendre_homogenize   D·x = X+α, D·y = Y+β  ⇒  aX²+bXY+cY² = n
 *   2. %form_square_scales    per g with g²|n, solve n/g² primitively
 *   3. %form_class_roots      roots of a·T²+b·T+c ≡ 0 (mod |n'|)
 *   4. %form_norm1_seeds      X = T·Y − n'·k  ⇒  P·Y²+Q·Yk+R·k² = 1
 *   5. %form_automorph        the (t,u) of t²−Du²=4 → matrix + shift
 *
 * The load-bearing change: integrality of the lift is decided by a CONGRUENCE,
 * once per candidate seed — 8 times for the 149-case — rather than once per
 * orbit step (24 walks × 2982 steps in the old path, details §8).
 *
 * Canonicalising each surviving point before dedup makes orbit-equal points
 * literally equal, so dedup is `member`, not a bounded bidirectional walk.
 *
 * Accumulates over stages; the only early exits are inside the helpers. */
%solve_hyperbolic_legendre(coeffs, vars) := block(
  [a, b, c, d, e, f, D, hom, n, al, be, sc, aut, Pm, sh, kpow, r, s,
   raw, g, np, roots, T, XY, pt, xv, yv, scales, uniq, reps, classes_out, cc],
  a : coeffs[1], b : coeffs[2], c : coeffs[3],
  d : coeffs[4], e : coeffs[5], f : coeffs[6],
  D : b^2 - 4*a*c,

  /* stage 5 first: the automorph does not depend on the seeds, and its ladder
     is the most likely thing to fail loudly */
  aut  : %form_automorph(a, b, c, d, e, D, %automorph_kbound),
  Pm   : aut[1],  sh : aut[2],  kpow : aut[3],
  r    : Pm[1][1],
  s    : if a # 0 then Pm[2][1]/a else -Pm[1][2]/c,

  hom : %legendre_homogenize(coeffs),
  n : hom[1],  al : hom[2],  be : hom[3],  sc : hom[4],

  raw : [],

  if n = 0 then (
    /* degenerate-FINITE, not broken: with Δ non-square, aX²+bXY+cY²=0 forces
       X=Y=0, so there is exactly one candidate. */
    xv : al/sc,  yv : be/sc,
    if integerp(xv) and integerp(yv) then raw : [[xv, yv]]
  ) else (
    scales : %form_square_scales(n),
    for g in scales do block([npr, rts, tt, pts, p, X2, Y2],
      npr : n/g^2,
      /* T-reduction ladder (spec §3). The unimodular rung changes basis, so its
         seeds are mapped back through the substitution before lifting. */
      if gcd(gcd(a, b), npr) = 1 then (
        rts : %form_class_roots(a, b, c, abs(npr)),
        for tt in rts do
          for p in %form_norm1_seeds(a, b, c, npr, tt, D) do
            raw : endcons([g*p[1], g*p[2]], raw)
      ) elseif gcd(gcd(b, c), npr) = 1 then (
        /* dual rung: solve with (c,b,a) and swap the coordinates back */
        rts : %form_class_roots(c, b, a, abs(npr)),
        for tt in rts do
          for p in %form_norm1_seeds(c, b, a, npr, tt, D) do
            raw : endcons([g*p[2], g*p[1]], raw)
      ) else block([sub, i2, j2, m2, q2, a2, b2, c2],
        sub : %form_unimodular_sub(a, b, c, npr),
        i2 : sub[1], j2 : sub[2], m2 : sub[3], q2 : sub[4],
        a2 : sub[5], b2 : sub[6], c2 : sub[7],
        rts : %form_class_roots(a2, b2, c2, abs(npr)),
        for tt in rts do
          for p in %form_norm1_seeds(a2, b2, c2, npr, tt, D) do
            raw : endcons([g*(i2*p[1] + j2*p[2]),
                           g*(m2*p[1] + q2*p[2])], raw)
      )
    ),
    /* THE integrality gate — one congruence test per candidate seed */
    block([lifted, p],
      lifted : [],
      for p in raw do (
        xv : (p[1] + al)/sc,
        yv : (p[2] + be)/sc,
        if integerp(xv) and integerp(yv) then lifted : endcons([xv, yv], lifted)
      ),
      raw : lifted)
  ),

  /* canonicalise, then dedupe by exact equality */
  uniq : [],
  for pt in raw do block([cn],
    cn : %canonical_seed(pt, Pm, sh),
    if not member(cn, uniq) then uniq : endcons(cn, uniq)),
  reps : uniq,

  if reps = [] then
    return([ infinite_p = false, solutions = [], method = "legendre_congruence" ]),

  classes_out : [],
  for cc in reps do
    classes_out : endcons([ seed = cc,
                            recurrence_matrix = Pm,
                            shift = sh ],
                          classes_out),

  [ infinite_p = true,
    automorph = [r, s],
    automorph_power = kpow,
    classes = classes_out,
    method = "legendre_congruence" ]
)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -30`
Expected: PASS for all 21 new checks; `Results: 404 passed, 0 failed`.

Debugging notes, in the order these are likely to bite:
- **Wrong class counts** — check the lift gate is applied to `g*X + α`, not `X + α`.
- **Empty classes for a soluble equation** — the `(Y,k)` sign pairing in Task 6, or `%form_class_roots` returning `[]` when it should not.
- **`s` extraction wrong when `a = 0`** — `Pm[2][1] = a·s` is `0`, hence the `c` fallback via `Q = −c·s`. `a = c = 0` cannot reach here (Δ would be a perfect square).

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: %solve_hyperbolic_legendre — the five-stage orchestrator

Wires homogenize, square scales, the T-reduction ladder, class roots, norm-1
seeds, and the automorph into one pipeline, with a single congruence gate
deciding integrality per candidate seed instead of per orbit step.

Not yet reachable from the dispatcher, so the old path remains the live one and
this can be diffed against it.

Claude-Session: https://claude.ai/code/session_01EMCxzbtTbZPJZoQWqoKXgP"
```

---

## Task 13: Switch the dispatcher and update the output contract

**Files:**
- Modify: `diophantine_solver.mac` — `%solve_hyperbolic` body (lines 1130–1219)
- Modify: `test_diophantine_solver.mac` — `test_hyperbolic_solver()` (the `fundamental_unit` / `pell_lmm` checks, lines 603–609) and `test_anchor_case()` (lines 1042–1078)

**Interfaces:**
- Consumes: `%solve_hyperbolic_legendre(coeffs, vars)` (Task 12)
- Produces: `%solve_hyperbolic(eqn, coeffs, vars)` — unchanged signature; perfect-square Δ still routes to `%hyperbolic_factored`; otherwise delegates to the new path.

**Expected output changes — these are correct, not regressions (details §6):**

| what | old | new |
|---|---|---|
| case 2 classes | 4 | **2** |
| anchor classes | 6 | **1** |
| `method` | `"pell_lmm"` | `"legendre_congruence"` |
| `fundamental_unit` | `[3,1]` (case 1) | `automorph = [3,2]` + `automorph_power = 1` |
| cases 1, 8, 10, C2 | — | unchanged |

- [ ] **Step 1: Write the failing test**

Replace the `fundamental_unit`/`method` block in `test_hyperbolic_solver()` (lines 603–609) with:

```maxima
  /* structure: method label and automorph shape (replaces fundamental_unit) */
  block([res1, res10],
    res1 : %solve_hyperbolic(x^2 - 2*y^2 - 1, [1, 0, -2, 0, 0, -1], [x, y]),
    check("case1 automorph", assoc(automorph, res1), [3, 2]),
    check("case1 automorph_power", assoc(automorph_power, res1), 1),
    check_bool("case1 fundamental_unit is gone",
               assoc(fundamental_unit, res1) = false),
    res10 : %solve_hyperbolic(x^2 - 7*y^2 + 3*x - 2*y - 5, [1, 0, -7, 3, -2, -5], [x, y]),
    check("case10 method legendre_congruence",
          assoc(method, res10), "legendre_congruence"),
    check("case10 automorph_power", assoc(automorph_power, res10), 2)
  ),
```

Replace `test_anchor_case()` (lines 1042–1078) with — note the count assertion is replaced by the *properties it was proxying*, because "6 classes" passed for months while the answer was 6× redundant:

```maxima
test_anchor_case() := block([F, r, sdata, cls_list, mats, shifts, cs, sd, cl,
                             rec, xr, yr, ok, a, b, x1, y1, sds, pts, p],
  print("--- Anchor case: single shared recurrence ---"),
  F(xa, ya) := -3*xa^2 + xa*ya + ya^2 + 2*xa - ya + 1,

  r : solve_diophantine(-3*x^2 + x*y + y^2 + 2*x - y + 1, true),
  check("anchor: hyperbolic", assoc(type, r), "hyperbolic"),
  check("anchor: infinite", assoc(infinite_p, r), true),
  sdata : assoc(solution_data, r),
  cls_list : assoc(classes, sdata),

  /* 6 → 1. The old count was consistently wrong, so assert the PROPERTIES a
     correct class list has, not just the number. details §1, §4 */
  check("anchor: 1 class", length(cls_list), 1),
  mats   : makelist(assoc(recurrence_matrix, cl), cl, cls_list),
  shifts : makelist(assoc(shift, cl), cl, cls_list),
  check("anchor: one distinct matrix", length(setify(mats)), 1),
  check("anchor: one distinct shift",  length(setify(shifts)), 1),
  check("anchor: matrix is the =4 automorph", mats[1], [[-4, 3], [9, -7]]),
  check("anchor: shift", shifts[1], [1, -1]),

  sds : makelist(assoc(seed, cl), cl, cls_list),
  check("anchor: seed is orbit-minimal [1,0]", sds[1], [1, 0]),

  /* property 1: every seed satisfies F = 0 */
  ok : true,
  for sd in sds do if ratsimp(F(sd[1], sd[2])) # 0 then ok : false,
  check_bool("anchor: every seed satisfies F=0", ok),

  /* property 2: no two seeds share an orbit */
  ok : true,
  for sd in sds do
    for p in sds do
      if sd # p and %same_orbit(sd, p, mats[1], shifts[1], 50) then ok : false,
  check_bool("anchor: no two seeds share an orbit", ok),

  /* property 3: the seed set is orbit-minimal */
  ok : true,
  for sd in sds do
    if %canonical_seed(sd, mats[1], shifts[1]) # sd then ok : false,
  check_bool("anchor: seed set is orbit-minimal", ok),

  /* clean output: recurrence + 1 seed */
  cs : solve_diophantine(-3*x^2 + x*y + y^2 + 2*x - y + 1),
  check_bool("anchor: clean has recurrence", listp(assoc(recurrence, cs))),
  check("anchor: clean 1 seed", length(assoc(seeds, cs)), 1),

  /* correctness: every seed and its forward image satisfy F = 0 */
  rec : assoc(recurrence, cs),
  xr : rhs(rec[1]), yr : rhs(rec[2]),
  ok : true,
  for sd in assoc(seeds, cs) do (
    a : rhs(sd[1]), b : rhs(sd[2]),
    if ratsimp(F(a, b)) # 0 then ok : false,
    x1 : subst([subvar(x, n) = a, subvar(y, n) = b], xr),
    y1 : subst([subvar(x, n) = a, subvar(y, n) = b], yr),
    if ratsimp(F(x1, y1)) # 0 then ok : false
  ),
  check_bool("anchor: seeds and forward images satisfy F=0", ok),

  /* backward walk now reaches all 11 smallest solutions from ONE seed —
     the payoff of Task 10 combined with the corrected class count. details §7 */
  pts : diophantine_instantiate_recurrence(cs, n, -5, 5)[1],
  check("anchor: 11 points from one seed over -5..5", length(pts), 11),
  ok : true,
  for p in pts do
    if ratsimp(F(rhs(p[1]), rhs(p[2]))) # 0 then ok : false,
  check_bool("anchor: all 11 satisfy F=0", ok),

  print("")
)$
```

The `NOTE` comment above `test_anchor_case` about keeping struct-key symbols
(`classes`) out of this block's locals **stays** — the hazard is unchanged.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -40`
Expected: FAIL — `case1 automorph` gets `false` (the old path still emits `fundamental_unit`), `anchor: 1 class` gets `6`, `case10 method` gets `"pell_lmm"`.

- [ ] **Step 3: Write minimal implementation**

Replace the body of `%solve_hyperbolic` (lines 1130–1219) with:

```maxima
/* Full solver for the hyperbolic case Δ = b²−4ac > 0.
 * Δ a perfect square → the form factors, finite solution list (unchanged).
 * Otherwise → the Legendre transform + modular-quadratic class enumeration.
 *
 * The former U²−D·V'²=M + LMM + orbit-walk pipeline is superseded but retained
 * in this file (%reduce_to_pell, %recover_from_UV, %same_orbit, %pell_solve,
 * %pell_classes) as a differential oracle and for its own unit tests. Retiring
 * it is a follow-up, once the oracle is spent. */
%solve_hyperbolic(eqn, coeffs, vars) := block([a, b, c, D],
  a : coeffs[1], b : coeffs[2], c : coeffs[3],
  D : b^2 - 4*a*c,

  if %is_perfect_square(D) then
    return([ infinite_p = false,
             solutions = %hyperbolic_factored(coeffs, vars),
             method = "factorization" ]),

  %solve_hyperbolic_legendre(coeffs, vars)
)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -40`
Expected: all checks pass, `failed` is 0. Class-count checks elsewhere in the suite may also need updating to the values in the table above — update **only** those, and only to the documented values.

If `test_solve_diophantine`, `test_full_integration` or `test_clean_output` fail on a count, check it against the table before changing it. A count that changes in a way the table does not predict is a **bug**, not a stale expectation.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: switch the hyperbolic dispatcher to the Legendre path

Case 2 goes 4 -> 2 classes and the anchor 6 -> 1; method becomes
legendre_congruence; fundamental_unit is replaced by automorph +
automorph_power. Cases 1, 8, 10 and C2 are unchanged. All measured in advance
(details section 6).

The anchor's count assertion is replaced by the properties it was proxying —
every seed satisfies F=0, no two share an orbit, the set is orbit-minimal.
'6 classes' passed for months while the answer was 6x redundant; a count cannot
distinguish correct from consistently wrong.

Claude-Session: https://claude.ai/code/session_01EMCxzbtTbZPJZoQWqoKXgP"
```

---

## Task 14: Differential oracle, brute-force ground truth, performance test

The main safety net. The central assertion is not "output matches a hand-written expectation" but **"both descriptions generate the same point set"** — proving *fewer seeds, same solutions* rather than asking anyone to trust the subgroup-index argument.

**Files:**
- Modify: `test_diophantine_solver.mac` — new `test_hyperbolic_differential()`, registered last in `run_all_tests()`
- Create: nothing

**Interfaces:**
- Consumes: `%solve_hyperbolic_legendre`, the retained old path (`%reduce_to_pell`, `%pell_solve`, `%recover_from_UV`, `%same_orbit`), `%invert_recurrence`
- Produces: no library functions — test-local helpers only

**`points(·, box)` must expand forward AND backward.** With forward-only expansion this test passes while missing defect 3 entirely.

- [ ] **Step 1: Write the failing test**

```maxima
/* Expand every class of a result forward AND backward until both coordinates
 * leave the box, then dedupe. Both directions are essential: forward-only
 * expansion makes the differential test pass while missing defect 3.
 *
 * The 100-step cap is a safety valve, not the real bound: |trace| > 2 means the
 * coordinates grow geometrically, so the `unless` fires within a handful of
 * steps for any sane box. Without a cap a pathological matrix would build
 * integers with astronomically many digits before anyone noticed. */
%points_in_box(res, box) := block([out, cc, Pm, sh, inv, Pmi, shi, cur, i, cls],
  out : [],
  if assoc(infinite_p, res) # true then return([]),
  cls : assoc(classes, res),
  for cc in cls do (
    Pm : assoc(recurrence_matrix, cc),
    sh : assoc(shift, cc),
    inv : %invert_recurrence(Pm, sh),
    Pmi : inv[1],  shi : inv[2],
    cur : assoc(seed, cc),
    if abs(cur[1]) <= box and abs(cur[2]) <= box and not member(cur, out) then
      out : endcons(cur, out),
    block([p, i],
      p : assoc(seed, cc),
      for i : 1 thru 100 unless (abs(p[1]) > box and abs(p[2]) > box) do (
        p : [Pm[1][1]*p[1] + Pm[1][2]*p[2] + sh[1],
             Pm[2][1]*p[1] + Pm[2][2]*p[2] + sh[2]],
        if abs(p[1]) <= box and abs(p[2]) <= box and not member(p, out) then
          out : endcons(p, out))),
    block([p, i],
      p : assoc(seed, cc),
      for i : 1 thru 100 unless (abs(p[1]) > box and abs(p[2]) > box) do (
        p : [Pmi[1][1]*p[1] + Pmi[1][2]*p[2] + shi[1],
             Pmi[2][1]*p[1] + Pmi[2][2]*p[2] + shi[2]],
        if abs(p[1]) <= box and abs(p[2]) <= box and not member(p, out) then
          out : endcons(p, out)))
  ),
  sort(out)
)$

/* Independent ground truth, using neither path: scan x and keep the integral y.
 * Δ_y(x) = (b·x+e)² − 4c(a·x²+d·x+f); y = (−(b·x+e) ± √Δ_y)/(2c). */
%brute_points(coeffs, box) := block(
  [a, b, c, d, e, f, out, xv, dy, rt, yv, sgn],
  a : coeffs[1], b : coeffs[2], c : coeffs[3],
  d : coeffs[4], e : coeffs[5], f : coeffs[6],
  out : [],
  if c = 0 then error("%brute_points: c = 0 not supported by this scan"),
  for xv : -box thru box do (
    dy : (b*xv + e)^2 - 4*c*(a*xv^2 + d*xv + f),
    if dy >= 0 and %is_perfect_square(dy) then (
      rt : %integer_sqrt(dy),
      for sgn in [1, -1] do (
        yv : (-(b*xv + e) + sgn*rt)/(2*c),
        if integerp(yv) and not member([xv, yv], out) then
          out : endcons([xv, yv], out)))
  ),
  sort(out)
)$

test_hyperbolic_differential() := block(
  [corpus, eq, oldr, newr, po, pn, ok, t0, elapsed, res, bf],
  print("--- Hyperbolic differential oracle ---"),

  /* the old path is still callable; both must generate the same point set */
  corpus : [ [[1, 0, -2, 0, 0, -1],   200],
             [[1, 0, -3, 0, 0, -1],   200],
             [[1, 0, -5, 0, 0, -4],   200],
             [[1, 0, -7, 3, -2, -5],  200],
             [[-3, 1, 1, 2, -1, 1],   200] ],
  ok : true,
  for eq in corpus do block([cf, bx, o, nn],
    cf : eq[1],  bx : eq[2],
    o  : %solve_hyperbolic_old_path(cf, [x, y]),
    nn : %solve_hyperbolic_legendre(cf, [x, y]),
    if %points_in_box(o, bx) # %points_in_box(nn, bx) then (
      ok : false,
      print("    DIFFERENTIAL MISMATCH for ", cf),
      print("      old: ", %points_in_box(o, bx)),
      print("      new: ", %points_in_box(nn, bx)))),
  check_bool("differential: old and new generate the same points", ok),

  /* new never emits more classes than old */
  ok : true,
  for eq in corpus do block([cf, o, nn],
    cf : eq[1],
    o  : %solve_hyperbolic_old_path(cf, [x, y]),
    nn : %solve_hyperbolic_legendre(cf, [x, y]),
    if length(assoc(classes, nn)) > length(assoc(classes, o)) then ok : false),
  check_bool("differential: new class count never exceeds old", ok),

  /* brute-force ground truth, independent of both paths */
  res : %solve_hyperbolic_legendre([-3, 1, 1, 2, -1, 1], [x, y]),
  bf  : %brute_points([-3, 1, 1, 2, -1, 1], 300),
  check_bool("ground truth: anchor new path covers brute force",
             sublist(bf, lambda([p], not member(p, %points_in_box(res, 300)))) = []),

  res : %solve_hyperbolic_legendre([5, -13, 1, -4, -4, -15], [x, y]),
  bf  : %brute_points([5, -13, 1, -4, -4, -15], 300),
  check_bool("ground truth: 149-case new path covers brute force",
             sublist(bf, lambda([p], not member(p, %points_in_box(res, 300)))) = []),

  /* performance: the 149-case did not finish in 6.5 minutes on the old path.
     2 s leaves ~100x headroom over the measured cost while still catching a
     10x regression. If this proves flaky on a loaded machine raise it to 5 s,
     NOT back to 30 s. */
  t0 : elapsed_real_time(),
  res : %solve_hyperbolic_legendre([5, -13, 1, -4, -4, -15], [x, y]),
  elapsed : elapsed_real_time() - t0,
  check("perf: 149-case still correct", length(assoc(classes, res)), 2),
  check_bool("perf: 149-case under 2 s", elapsed < 2),
  if elapsed >= 2 then print("    elapsed was ", elapsed, " s"),

  /* paired small-unit case, so a pass cannot come from having broken the
     general path */
  t0 : elapsed_real_time(),
  res : %solve_hyperbolic_legendre([1, 0, -2, 0, 0, -1], [x, y]),
  check("perf: case1 still correct", length(assoc(classes, res)), 2),
  check_bool("perf: case1 under 2 s", elapsed_real_time() - t0 < 2),

  print("")
)$
```

Register last in `run_all_tests()`, after `test_anchor_case(),`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -30`
Expected: FAIL — `%solve_hyperbolic_old_path` is undefined. Task 13 replaced `%solve_hyperbolic`'s body, so the old pipeline is no longer reachable by any name.

- [ ] **Step 3: Write minimal implementation**

Add to `diophantine_solver.mac`, immediately **before** the new `%solve_hyperbolic`: the pre-Task-13 body, renamed. Recover it verbatim with:

```bash
git show HEAD~1:diophantine_solver.mac | sed -n '1130,1219p'
```

Take that text, rename the function to `%solve_hyperbolic_old_path`, drop its
first parameter (`eqn`, which the body never uses) so the signature is
`(coeffs, vars)`, and delete the perfect-square-Δ early return (the caller
handles that). Head it with:

```maxima
/* THE DIFFERENTIAL ORACLE — the pre-Legendre pipeline, kept callable.
 *
 * This is the superseded U²−D·V'²=M + LMM + orbit-walk path, preserved verbatim
 * apart from its name and the removal of the perfect-square-Δ branch. It exists
 * so test_hyperbolic_differential can assert that the new path generates the
 * SAME POINT SET from FEWER SEEDS, rather than asking anyone to trust the
 * subgroup-index argument.
 *
 * It is not reachable from %solve_hyperbolic and must not become so. Retiring it
 * — along with %reduce_to_pell, %recover_from_UV, %same_orbit, %pell_solve and
 * %pell_classes — is a follow-up, once the oracle is spent.
 *
 * NOTE: it is slow by construction on large fundamental units (the 149-case did
 * not finish in 6.5 minutes, details §8), so the differential corpus above
 * deliberately excludes it. */
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -30`
Expected: PASS for all 8 new checks; `failed` is 0.

If "differential: old and new generate the same points" fails, the printed
`old:`/`new:` lists localise it. A point in `old` but not `new` is a **lost
solution** — the serious direction, most likely the lift gate or a missing
`%form_class_roots` root. A point in `new` but not `old` is usually the old
path's forward-only reach, i.e. a *correct* new point; confirm against
`%brute_points` before adjusting anything.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "test: differential oracle, brute-force ground truth, perf budget

Asserts that the old and new hyperbolic paths generate the same point set over a
box, expanding forward AND backward — forward-only expansion would let this pass
while missing the backward-walk defect entirely. This is what makes the class
count reduction safe: fewer seeds, same solutions, rather than trusting the
subgroup-index argument.

Adds independent brute-force ground truth (scan x, keep integral y) so the
differential test cannot be satisfied by two paths agreeing on a wrong answer,
and pins the 149-case at a 2 s budget against did-not-finish-at-6.5-min.

Claude-Session: https://claude.ai/code/session_01EMCxzbtTbZPJZoQWqoKXgP"
```

---

## Final verification

- [ ] **Full suite green:** `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -5` → `failed` is **0**, and the passed count is **strictly greater than 280**.
- [ ] **Evidence scripts still reproduce:** `maxima --very-quiet -b scratch/verify_pell_unit_4.mac` and `maxima --very-quiet -b scratch/verify_automorph_ladder.mac`. Now that `%pell_unit_4` and `%form_automorph` exist in the library, **rewrite both scripts to call them** instead of their own local `unit4`/`shift_ladder` copies. Until that is done they are a second implementation of the same mathematics — the duplication `TODO.md` items 4–5 complain about. Afterwards they become a slow differential oracle, which is what they should have been.
- [ ] **Update `TODO.md`:** item 6 (the 149-case timeout) is resolved; item 1's two-period PQa is delivered as `%pqa_periods`; item 4 loses one instance (the inline inverse in `%same_orbit` can now call `%invert_recurrence`). Items 2 and 5 are untouched and stay open.
- [ ] **Update `HANDOVER-hyperbolic-legendre.md`** to reflect that the spec is implemented, or delete it in favour of a fresh handover.
- [ ] **Out of scope, do not do here:** retiring `%reduce_to_pell`, `%recover_from_UV`, `%same_orbit`, `%pell_solve`, `%pell_classes`, `%hyp_recurrence`, `%mat_all_integer`; `TODO.md` item 2; `TODO.md` item 5's conversion of existing flag-based loops; the elliptic and parabolic sections.

## Self-review notes

**Spec coverage.** Every §2 interface has a task: `%legendre_homogenize` (3), `%form_square_scales` (4), `%form_class_roots` (5), `%pqa_periods` (1), `%form_norm1_seeds` (6), `%pell_unit_4` (2), `%form_automorph` (7), `%invert_recurrence` + `diophantine_invert_recurrence` (8), `%canonical_seed` (9). §3's ladder is Tasks 11–12, its error list is distributed across the tasks that own each function, and its `catch`/`throw` convention is applied in Tasks 2, 7 and 11. §4's differential oracle, ground truth, perf budget and assertion updates are Tasks 13–14. All three defects: timeout (12), redundant classes (13), backward walk (10).

**Two deviations from the spec, both deliberate and both explained inline.** (1) The `%form_automorph` 149-case expectation is `[[−3844,305],[−1525,121]]`/`[−1360,−540]`, not the spec's original `[[121,−305],[1525,−3844]]`/`[−140,−1760]` — the latter is unreachable by a ladder trying only `±(r,s)` from `t > 0`. Both are correct and mutually inverse; the spec was corrected to match. (2) `%form_norm1_seeds` tests both signs of `k` per convergent rather than deriving the pairing, trading a derivation that is easy to get silently wrong for one extra exact integer test per row.

**Task 12 is the largest and the likeliest to need iteration** — it is the only one that composes all the others, and its failure modes are listed in its Step 4.
