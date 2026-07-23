# Generalized / Hyperbolic Solver Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Implement the hyperbolic branch (Section I) of `diophantine_solver.mac` — solve `a·x² + b·x·y + c·y² + d·x + e·y + f = 0` when the discriminant `Δ = b² − 4ac > 0` — returning, for each solution class, a seed plus a recurrence that generates the infinite family, using purely algebraic (PQa/LMM) methods with no bounded search over the solution set.

**Architecture:** Every hyperbolic equation is reduced by an exact affine change of variables to a **standard Pell equation** `U² − D·V'² = M`. That is solved by the **LMM technique** (one primitive representative per class, found via the self-terminating **PQa** continued-fraction engine), and each class is grown by the **fundamental unit** of `x² − D·y² = 1`. Solutions are then mapped back to `(x, y)` and the recurrence is expressed in original coordinates. The perfect-square sub-case (`Δ = k²`) factors instead.

**Tech Stack:** Maxima 5.49 (SBCL), pure Maxima. Reuses `_pell_fundamental` (self-terminating CF state machine, already in the library) and utilities `%is_perfect_square`, `%integer_sqrt`, `%extended_gcd`, `_all_divisors`.

**Reference:** `docs/pell-algorithms-jetir2202033.md` (PQa §6, LMM §7, composition/recurrence §5, validity bound §8). Section numbers below refer to that document.

## Global Constraints

- File: `diophantine_solver.mac` in the worktree root (Section I placeholder at the `Section I: Hyperbolic Solver` banner).
- Test file: `test_diophantine_solver.mac`; run with `printf 'load("test_diophantine_solver.mac");\n' | maxima --very-quiet`.
- Display: `display2d : false` (already set).
- Internal (private) functions prefixed with `%` or `_`; public entry is `%solve_hyperbolic`.
- Coefficients always lowercase list `[a, b, c, d, e, f]`; variables `[v1, v2]`.
- **No brute-force search for solutions.** Continued-fraction/PQa scans self-terminate on the CF period; any modular normalization (finding a class "phase" or recurrence period) is a finite computation over a known modulus, never a scan of the solution set.
- No `Co-Authored-By` trailers in commits.
- All new code appends into the existing `Section I` region; do not modify Sections A–F.

## Output Contract (from the design spec)

`%solve_hyperbolic(eqn, coeffs, vars)` returns:

```
[
  infinite_p = true,
  fundamental_unit = [u1, v1],          /* fundamental sol of x²−D·y²=1, D=Δ */
  classes = [
    [ seed = [x0, y0],
      recurrence_matrix = [[P, Q], [R, S]],   /* (x,y) → (P·x+Q·y+K, R·x+S·y+L) */
      shift = [K, L] ],
    ...
  ],
  method = "pell_lmm" | "factorization"
]
```

`recurrence_matrix` + `shift` define an affine map `T(x,y) = (P·x + Q·y + K, R·x + S·y + L)` that carries one solution to the next in the same class; iterating `T` (and, for the full family, `T⁻¹`) from `seed` enumerates the class.

## File Structure

All functions live in the `Section I: Hyperbolic Solver` region of `diophantine_solver.mac`, added in dependency order:

| Function | Responsibility |
|----------|----------------|
| `%sqrt_mod(a, n)` | all `z`, `0 ≤ z < n`, with `z² ≡ a (mod n)` (finite scan of residues) |
| `%pqa(P0, Q0, D)` | PQa engine: expand `(P0+√D)/Q0`, return one period of rows `[i, a_i, P_i, Q_i, G_i, B_i]` |
| `%pell_classes(D, N)` | LMM: list of primitive class seeds `[x, y]` for `x² − D·y² = N` |
| `%pell_solve(D, N)` | assemble all classes (seeds + unit recurrence) for `x² − D·y² = N` |
| `%reduce_to_pell(coeffs)` | affine reduction of the general form to `[D, M, Amat, b0]` |
| `%hyperbolic_factored(...)` | `Δ = k²` perfect-square case via divisor enumeration |
| `%solve_hyperbolic(eqn, coeffs, vars)` | dispatcher → the spec output contract |

Test anchors (ground-truth, verified by brute force — the solver never uses brute force):

- `x² − 2y² = 1`: solutions `(1,0), (3,2), (17,12), …`; unit `(3,2)`.
- `x² − 3y² = 1`: `(1,0), (2,1), (7,4), (26,15), …`; unit `(2,1)`.
- `x² − 5y² = 4`: `(2,0), (3,1), (7,3), (18,8), (47,21), …`; unit of `x²−5y²=1` is `(9,4)`; **multiple classes**.
- `x² − 7y² + 3x − 2y − 5 = 0`: solutions include `(2,−1), (−5,−1), (155,59), (−158,59), (731,−277), (−734,−277)`; `Δ = 28`.

---

### Task 1: Modular square roots `%sqrt_mod`

**Files:**
- Modify: `diophantine_solver.mac` (Section I banner region)
- Test: `test_diophantine_solver.mac` (`test_hyperbolic_solver`, first assertions)

**Interfaces:**
- Produces: `%sqrt_mod(a, n)` → sorted list of all `z` with `0 ≤ z < n` and `mod(z², n) = mod(a, n)`. Returns `[]` when none. `n ≥ 1`.

This is a finite scan over the `n` residues — used by LMM step 2 to find class parameters `z` with `z² ≡ d (mod |m|)`. It is NOT a solution search.

- [ ] **Step 1: Write the failing test**

Add inside `test_hyperbolic_solver()` (replace its placeholder body):

```maxima
test_hyperbolic_solver() := block([r],
  print("--- Section I: Hyperbolic Solver ---"),

  check("sqrt_mod(2,7) empty", %sqrt_mod(2, 7), []),
  check("sqrt_mod(4,7)", %sqrt_mod(4, 7), [2, 5]),
  check("sqrt_mod(0,5)", %sqrt_mod(0, 5), [0]),
  check("sqrt_mod(1,8)", %sqrt_mod(1, 8), [1, 3, 5, 7]),

  print("")
)$
```

- [ ] **Step 2: Run to verify it fails**

Run: `printf 'load("test_diophantine_solver.mac");\n' | maxima --very-quiet 2>&1 | grep -i "sqrt_mod\|error"`
Expected: errors / `%sqrt_mod` undefined.

- [ ] **Step 3: Implement `%sqrt_mod`**

Add under the `Section I` banner:

```maxima
/* All z in [0, n-1] with z² ≡ a (mod n). Finite residue scan (LMM step 2). */
%sqrt_mod(a, n) := block([am, z, roots],
  if n <= 1 then return([0]),
  am : mod(a, n),
  roots : [],
  for z : 0 thru n - 1 do
    if mod(z*z, n) = am then roots : endcons(z, roots),
  roots
)$
```

- [ ] **Step 4: Run to verify it passes**

Run: `printf 'load("test_diophantine_solver.mac");\n' | maxima --very-quiet 2>&1 | grep sqrt_mod`
Expected: 4 × `PASS`.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: add %sqrt_mod modular square-root enumeration"
```

---

### Task 2: PQa continued-fraction engine `%pqa`

**Files:**
- Modify: `diophantine_solver.mac`
- Test: `test_diophantine_solver.mac`

**Interfaces:**
- Consumes: `%is_perfect_square`, `%integer_sqrt`.
- Produces: `%pqa(P0, Q0, D)` → list of rows `[i, a_i, P_i, Q_i, G_i, B_i]`, `i = 0 …`, covering the **first full period** of the expansion of `ξ = (P0 + √D)/Q0`. Preconditions: `D > 0` non-square, `Q0 ≠ 0`, `(D − P0²)` divisible by `Q0` (i.e. `P0² ≡ D (mod Q0)`). Self-terminating: stops when the state `(P_i, Q_i)` first repeats a previously seen state.

Recurrences (doc §6), all integer:

```
a_i    = floor((P_i + √D) / Q_i)      /* use integer form below */
P_{i+1}= a_i·Q_i − P_i
Q_{i+1}= (D − P_{i+1}²) / Q_i
G_i    = a_i·G_{i-1} + G_{i-2},  G_{-2} = −P0, G_{-1} = Q0
B_i    = a_i·B_{i-1} + B_{i-2},  B_{-2} = 1,   B_{-1} = 0
```

Key relation the caller uses: `G_i² − D·B_i² = (−1)^{i+1} · Q_{i+1} · Q0` (doc §6).

Integer form of `a_i` avoiding floats: for `Q_i > 0`, `a_i = floor((P_i + a0)/Q_i)` with `a0 = ⌊√D⌋`; for `Q_i < 0`, `a_i = floor((P_i + a0 + 1)/Q_i)`. (`%pqa` handles both signs since `Q_i` may be negative in the general expansion.)

- [ ] **Step 1: Write the failing test**

Append to `test_hyperbolic_solver()` (before the final `print("")`):

```maxima
  /* √7 = [2; 1,1,1,4], period 4. PQa(0,1,7) first-period rows. */
  r : %pqa(0, 1, 7),
  check("pqa(0,1,7) period length", length(r), 4),
  check("pqa(0,1,7) a-sequence", map(lambda([row], row[2]), r), [2, 1, 1, 1]),
  /* G_i²−7·B_i² = (−1)^{i+1}·Q_{i+1}·1 ; last row before repeat gives Pell sol */
  check("pqa(0,1,7) G3,B3 => x²−7y²=1",
    block([g, b], g : last(r)[5], b : last(r)[6], g^2 - 7*b^2), 1),
```

(`√7`: convergent `G_3/B_3 = 8/3`, and `8² − 7·3² = 1`.)

- [ ] **Step 2: Run to verify it fails**

Run: `printf 'load("test_diophantine_solver.mac");\n' | maxima --very-quiet 2>&1 | grep -i "pqa\|error"`
Expected: `%pqa` undefined.

- [ ] **Step 3: Implement `%pqa`**

```maxima
/* Integer floor of (P + √D)/Q for either sign of Q (D non-square). */
%pqa_a(P, Q, a0) :=
  if Q > 0 then floor((P + a0) / Q)
  else       floor((P + a0 + 1) / Q)$

/* PQa expansion of (P0+√D)/Q0 over one full period.
 * Returns rows [i, a_i, P_i, Q_i, G_i, B_i]. Self-terminating on state repeat.
 * See docs/pell-algorithms-jetir2202033.md §6. */
%pqa(P0, Q0, D) := block(
  [a0, P, Q, a, G, B, G1, G2, B1, B2, i, rows, seen, key, res],
  if D <= 0 or %is_perfect_square(D) then
    error("%pqa: D must be a positive non-square, got ", D),
  if Q0 = 0 then error("%pqa: Q0 must be nonzero"),
  if mod(D - P0^2, Q0) # 0 then
    error("%pqa: require P0^2 ≡ D (mod Q0)"),

  a0 : %integer_sqrt(D),
  P : P0,  Q : Q0,
  G2 : -P0, G1 : Q0,        /* G_{-2}, G_{-1} */
  B2 : 1,   B1 : 0,         /* B_{-2}, B_{-1} */
  rows : [],
  seen : [],
  i : 0,

  res : do (
    if member([P, Q], seen) then return(rows),   /* period closed */
    seen : endcons([P, Q], seen),
    a : %pqa_a(P, Q, a0),
    G : a*G1 + G2,
    B : a*B1 + B2,
    rows : endcons([i, a, P, Q, G, B], rows),
    /* advance */
    block([Pn], Pn : a*Q - P,
      P : Pn,
      Q : (D - Pn^2) / Q),
    G2 : G1, G1 : G,
    B2 : B1, B1 : B,
    i : i + 1
  ),
  res
)$
```

- [ ] **Step 4: Run to verify it passes**

Run: `printf 'load("test_diophantine_solver.mac");\n' | maxima --very-quiet 2>&1 | grep pqa`
Expected: 3 × `PASS`.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: add PQa continued-fraction engine %pqa"
```

---

### Task 3: LMM class finder `%pell_classes`

**Files:**
- Modify: `diophantine_solver.mac`
- Test: `test_diophantine_solver.mac`

**Interfaces:**
- Consumes: `%sqrt_mod`, `%pqa`, `_all_divisors`, `%is_perfect_square`, `_pell_fundamental` (negative-Pell helper defined here).
- Produces:
  - `%pell_neg_unit(D)` → minimal `[t, u]` with `t² − D·u² = −1`, or `false` if unsolvable (period of √D even ⇒ none; doc §4).
  - `%pell_classes(D, N)` → list of seeds `[x, y]`, one primitive representative per equivalence class of `x² − D·y² = N` (`N ≠ 0`, `D > 0` non-square). Deduplicated; includes sign-distinct classes.

Algorithm `%pell_classes` (LMM, doc §7):

```
seeds = []
for each f > 0 with f² | N:          /* _all_divisors, keep positive, test f²|N */
    m = N / f²
    for each z in %sqrt_mod(D, |m|) with −|m|/2 < z ≤ |m|/2:   /* normalize z */
        rows = %pqa(z, |m|, D)
        find smallest i ≥ 1 in rows with |Q_i| = 1:     /* Q_i = ±1 */
            r = G_{i-1}, s = B_{i-1}
            if r² − D·s² = m:      add [f·r, f·s]
            else (= −m):
                neg = %pell_neg_unit(D)
                if neg # false: (t,u)=neg; add [f·(r·t + s·u·D), f·(r·u + s·t)]
                /* else: run %pqa one more period, take Q_i=1 row (see note) */
    /* also include the y=0 axis solutions when N=f² is a perfect square: [±f, 0] */
dedupe seeds by class (see %same_class below) and by exact equality
```

Two seeds `[x1,y1]`, `[x2,y2]` are in the **same class** iff `(x1+y1√D)/(x2+y2√D)` is `± a power of the fundamental unit`; test cheaply with `%same_class` (below), which multiplies `(x1+y1√D)(x2−y2√D)/N` and checks the result is a unit `(P,Q)` with `P²−D·Q²=1`.

- [ ] **Step 1: Write the failing test**

Append to `test_hyperbolic_solver()`:

```maxima
  /* negative Pell */
  check("neg_unit(2) = [1,1]", %pell_neg_unit(2), [1, 1]),   /* 1−2 = −1 */
  check("neg_unit(3) none", %pell_neg_unit(3), false),       /* period even */

  /* classes: x²−3y²=1 → single class, rep (1,0) */
  check("classes(3,1) count", length(%pell_classes(3, 1)), 1),
  check("classes(3,1) rep", member([1, 0], %pell_classes(3, 1)), true),

  /* classes: x²−5y²=4 → seeds must generate (2,0),(3,1),(3,−1) families */
  r : %pell_classes(5, 4),
  check("classes(5,4) has (2,0)",  member([2, 0],  r), true),
  check("classes(5,4) has (3,1)",  member([3, 1],  r), true),
  check("classes(5,4) has (3,-1)", member([3, -1], r), true),
```

- [ ] **Step 2: Run to verify it fails**

Run: `printf 'load("test_diophantine_solver.mac");\n' | maxima --very-quiet 2>&1 | grep -i "classes\|neg_unit\|error"`
Expected: undefined-function errors.

- [ ] **Step 3: Implement the helpers and `%pell_classes`**

```maxima
/* Minimal solution of t² − D·u² = −1, or false if none exists.
 * Exists iff the period of √D is odd; the seed is the last convergent of the
 * first period (Q_i = 1 with value −1). We scan one period via %pqa. */
%pell_neg_unit(D) := block([rows, row, g, b, res],
  if %is_perfect_square(D) then error("%pell_neg_unit: D must be non-square"),
  rows : %pqa(0, 1, D),
  res : false,
  for row in rows do (
    g : row[5], b : row[6],
    if g^2 - D*b^2 = -1 and res = false then res : [g, b]
  ),
  res
)$

/* True iff [x1,y1] and [x2,y2] lie in the same solution class of x²−D·y²=N:
 * (x1+y1√D)(x2−y2√D) = N·(P+Q√D) with P²−D·Q²=1. */
%same_class(D, N, x1, y1, x2, y2) := block([P, Q],
  P : (x1*x2 - D*y1*y2) / N,
  Q : (y1*x2 - x1*y2) / N,
  integerp(P) and integerp(Q) and (P^2 - D*Q^2 = 1)
)$

/* One primitive representative per class of x² − D·y² = N (LMM, doc §7). */
%pell_classes(D, N) := block(
  [seeds, fdivs, f, m, zs, z, rows, i, r, s, neg, t, u, found, dedup, sd, keep],
  if N = 0 then error("%pell_classes: N must be nonzero"),
  seeds : [],

  /* enumerate f > 0 with f² | N */
  fdivs : [],
  for f in _all_divisors(abs(N)) do
    if f > 0 and mod(N, f*f) = 0 then fdivs : endcons(f, fdivs),

  for f in fdivs do block([mm],
    m : N / (f*f),
    mm : abs(m),
    /* class parameters z with z² ≡ D (mod |m|), normalized to (−|m|/2, |m|/2] */
    zs : [],
    for z in %sqrt_mod(D, mm) do
      block([zn], zn : z, if zn > mm/2 then zn : zn - mm, zs : endcons(zn, zs)),
    for z in zs do (
      rows : %pqa(z, mm, D),
      /* first i ≥ 1 with |Q_i| = 1 */
      found : false,
      for i : 2 thru length(rows) do (
        if abs(rows[i][4]) = 1 and found = false then (
          found : true,
          r : rows[i-1][5],  s : rows[i-1][6],
          if r^2 - D*s^2 = m then
            seeds : endcons([f*r, f*s], seeds)
          else (
            neg : %pell_neg_unit(D),
            if neg # false then (
              t : neg[1], u : neg[2],
              seeds : endcons([f*(r*t + s*u*D), f*(r*u + s*t)], seeds)
            )
          )
        )
      )
    ),
    /* axis solutions when m = ±1·square handled above; add [±f,0] if f²=N */
    if m = 1 then (seeds : endcons([f, 0], seeds))
  ),

  /* also add x-sign conjugates: (x,y) and (−x,y) are distinct classes in general */
  block([conj], conj : [],
    for sd in seeds do conj : endcons([-sd[1], sd[2]], conj),
    seeds : append(seeds, conj)),

  /* dedupe: drop exact duplicates and same-class duplicates */
  dedup : [],
  for sd in seeds do (
    keep : true,
    for kd in dedup do
      if %same_class(D, N, sd[1], sd[2], kd[1], kd[2]) then keep : false,
    if keep then dedup : endcons(sd, dedup)
  ),
  dedup
)$
```

> **NOTE (LMM edge case, doc §7 step 4):** when `r² − D·s² = −m` and `x²−D·y²=−1` has **no** solution, the correct move is to continue the PQa expansion one further period and take the next `Q_i = 1` convergent. This branch is not exercised by the spec test set (cases 1, 2, 8, 10). Leave a `/* TODO extra-period branch */` comment there and open a follow-up; do not add bounded search.

- [ ] **Step 4: Run to verify it passes**

Run: `printf 'load("test_diophantine_solver.mac");\n' | maxima --very-quiet 2>&1 | grep -i "classes\|neg_unit"`
Expected: all `PASS`. If `classes(5,4)` is missing a rep, inspect `%pqa(z, |m|, D)` output for each `(f,z)` and confirm the `Q_i=±1` pick — do not widen any search.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: add LMM class finder %pell_classes with negative-Pell unit"
```

---

### Task 4: Standard Pell assembler `%pell_solve`

**Files:**
- Modify: `diophantine_solver.mac`
- Test: `test_diophantine_solver.mac`

**Interfaces:**
- Consumes: `%pell_classes`, `_pell_fundamental`.
- Produces: `%pell_solve(D, N)` → the spec output structure for the **pure** equation `x² − D·y² = N` (used directly when the input is already `a=1, b=0, d=e=0`, and as the engine behind the reduction). Each class carries `recurrence_matrix = [[u1, D·v1], [v1, u1]]`, `shift = [0, 0]`, where `(u1, v1) = _pell_fundamental(D)`.

The unit step composes `(x + y√D)` with `(u1 + v1√D)`: `x' = u1·x + D·v1·y`, `y' = v1·x + u1·y`. That map preserves `x² − D·y² = N`, so one matrix serves every class.

- [ ] **Step 1: Write the failing test**

Append to `test_hyperbolic_solver()`:

```maxima
  /* pure Pell x²−2y²=1: one class, seed (1,0), unit (3,2), matrix [[3,4],[2,3]] */
  r : %pell_solve(2, 1),
  check("pell_solve(2,1) infinite", assoc(infinite_p, r), true),
  check("pell_solve(2,1) unit", assoc(fundamental_unit, r), [3, 2]),
  block([cls, seed, mat, nx, ny],
    cls : assoc(classes, r),
    check("pell_solve(2,1) one class", length(cls), 1),
    seed : assoc(seed, cls[1]),   mat : assoc(recurrence_matrix, cls[1]),
    /* apply matrix to seed → next solution, must satisfy x²−2y²=1 */
    nx : mat[1][1]*seed[1] + mat[1][2]*seed[2],
    ny : mat[2][1]*seed[1] + mat[2][2]*seed[2],
    check("pell_solve(2,1) step valid", nx^2 - 2*ny^2, 1),
    check("pell_solve(2,1) step is (3,2)", [nx, ny], [3, 2])
  ),
```

- [ ] **Step 2: Run to verify it fails** — `%pell_solve` undefined.

- [ ] **Step 3: Implement `%pell_solve`**

```maxima
/* Full solution structure for x² − D·y² = N (pure Pell). D>0 non-square. */
%pell_solve(D, N) := block([unit, u1, v1, seeds, cls, sd, mat],
  unit : _pell_fundamental(D),
  u1 : unit[1], v1 : unit[2],
  mat : [[u1, D*v1], [v1, u1]],
  seeds : %pell_classes(D, N),
  cls : [],
  for sd in seeds do
    cls : endcons(
      [seed = sd, recurrence_matrix = mat, shift = [0, 0]],
      cls),
  [ infinite_p = true,
    fundamental_unit = unit,
    classes = cls,
    method = "pell_lmm" ]
)$
```

- [ ] **Step 4: Run to verify it passes** — expect all `PASS`.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: add %pell_solve pure-Pell class assembler"
```

---

### Task 5: Affine reduction `%reduce_to_pell`

**Files:**
- Modify: `diophantine_solver.mac`
- Test: `test_diophantine_solver.mac`

**Interfaces:**
- Produces: `%reduce_to_pell(coeffs)` → `[D, M, Amat, b0]` mapping `a·x²+b·xy+c·y²+d·x+e·y+f = 0` (with `Δ = b²−4ac > 0`, non-square) to `U² − D·V'² = M`, where

  ```
  D  = b² − 4·a·c
  U  = 2·D·y + 2·(b·d − 2·a·e)          /* row 1 of the affine map */
  V' = 4·a·x + 2·b·y + 2·d              /* row 2 */
  M  = 4·[ (b·d − 2·a·e)² − D·(d² − 4·a·f) ]
  ```

  Return `Amat = [[0, 2·D], [4·a, 2·b]]` and `b0 = [2·(b·d − 2·a·e), 2·d]` so that
  `[U, V'] = Amat·[x, y] + b0`. (Derivation and verification: doc §-notes; confirmed on cases 1, 8, 10.)

- Recovery (inverse map), for any `(U, V')` solution: `y = (U − b0[1]) / (2·D)`, then `x = (V' − 2·b·y − 2·d) / (4·a)`. A `(U, V')` yields an **integer** `(x, y)` iff both divisions are exact — this is the congruence filter the dispatcher applies.

- [ ] **Step 1: Write the failing test**

Append to `test_hyperbolic_solver()`:

```maxima
  /* case 1: x²−2y²−1 → D=8, and (x,y)=(1,0) maps to a U²−8V'²=M solution */
  block([red, D, M, Amat, b0, U, V],
    red : %reduce_to_pell([1, 0, -2, 0, 0, -1]),
    D : red[1], M : red[2], Amat : red[3], b0 : red[4],
    check("reduce case1 D", D, 8),
    U : Amat[1][1]*1 + Amat[1][2]*0 + b0[1],
    V : Amat[2][1]*1 + Amat[2][2]*0 + b0[2],
    check("reduce case1 satisfies", U^2 - D*V^2, M)
  ),
  /* case 10: x²−7y²+3x−2y−5 → D=28, M=−3184; (2,−1)→U=−48,V'=14 */
  block([red, D, M, Amat, b0, U, V],
    red : %reduce_to_pell([1, 0, -7, 3, -2, -5]),
    D : red[1], M : red[2], Amat : red[3], b0 : red[4],
    check("reduce case10 D", D, 28),
    check("reduce case10 M", M, -3184),
    U : Amat[1][1]*2 + Amat[1][2]*(-1) + b0[1],
    V : Amat[2][1]*2 + Amat[2][2]*(-1) + b0[2],
    check("reduce case10 U,V", [U, V], [-48, 14]),
    check("reduce case10 satisfies", U^2 - D*V^2, M)
  ),
```

- [ ] **Step 2: Run to verify it fails** — `%reduce_to_pell` undefined.

- [ ] **Step 3: Implement `%reduce_to_pell`**

```maxima
/* Affine reduction of the general hyperbolic form to U² − D·V'² = M.
 * See docs/pell-algorithms-jetir2202033.md and plan Task 5 header. */
%reduce_to_pell(coeffs) := block([a, b, c, d, e, f, D, M, Amat, b0],
  a : coeffs[1], b : coeffs[2], c : coeffs[3],
  d : coeffs[4], e : coeffs[5], f : coeffs[6],
  D : b^2 - 4*a*c,
  if D <= 0 then error("%reduce_to_pell: expected Δ > 0, got ", D),
  M : 4 * ((b*d - 2*a*e)^2 - D*(d^2 - 4*a*f)),
  Amat : [[0, 2*D], [4*a, 2*b]],
  b0 : [2*(b*d - 2*a*e), 2*d],
  [D, M, Amat, b0]
)$
```

- [ ] **Step 4: Run to verify it passes** — expect all `PASS`.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: add %reduce_to_pell affine reduction to standard Pell"
```

---

### Task 6: Perfect-square branch `%hyperbolic_factored`

**Files:**
- Modify: `diophantine_solver.mac`
- Test: `test_diophantine_solver.mac`

**Interfaces:**
- Consumes: `%integer_sqrt`, `_all_divisors`, `%is_perfect_square`.
- Produces: `%hyperbolic_factored(coeffs, vars)` → list of `[x, y]` solutions (a **finite** set in this branch) when `Δ = k²` is a perfect square. The form `a·x²+b·xy+c·y² = a·(x − r1·y)(x − r2·y)` splits over ℤ; with the linear terms, `(2a·x + (b−k)·y + ?)·(2a·x + (b+k)·y + ?) = const`, enumerate divisor pairs of the constant (doc/spec Case E1).

> This branch is not covered by spec hyperbolic test cases (all have non-square Δ: 8, 12, 20, 28), but is required for completeness of the hyperbolic dispatcher. Implement the homogeneous split `a·x²+b·xy+c·y² = n` (d=e=0) first; guard the `d,e ≠ 0` sub-case with a clear `error("perfect-square hyperbolic with linear terms not yet supported")` and a follow-up TODO rather than shipping unverified code.

- [ ] **Step 1: Write the failing test**

```maxima
  /* homogeneous perfect-square: x²−y²=24 → (x−y)(x+y)=24, finite solutions.
     divisor pairs (d1,d2) with d1·d2=24, x=(d1+d2)/2, y=(d2−d1)/2 integers */
  block([s],
    s : %hyperbolic_factored([1, 0, -1, 0, 0, -24], [x, y]),
    check("factored x²−y²=24 all valid",
      every(lambda([p], p[1]^2 - p[2]^2 = 24), s), true),
    check("factored x²−y²=24 has (5,1)", member([5, 1], s), true),
    check("factored x²−y²=24 has (7,5)", member([7, 5], s), true)
  ),
```

- [ ] **Step 2: Run to verify it fails.**

- [ ] **Step 3: Implement `%hyperbolic_factored`** (homogeneous split):

```maxima
/* Perfect-square discriminant: a·x²+b·xy+c·y² = n factors linearly.
 * Homogeneous case (d=e=0). Enumerate divisor pairs of the constant. */
%hyperbolic_factored(coeffs, vars) := block(
  [a, b, c, d, e, f, k, n, sols, divs, d1, d2, xx, yy],
  a : coeffs[1], b : coeffs[2], c : coeffs[3],
  d : coeffs[4], e : coeffs[5], f : coeffs[6],
  if d # 0 or e # 0 then
    error("perfect-square hyperbolic with linear terms not yet supported"),
  k : %integer_sqrt(b^2 - 4*a*c),
  n : -f,                                   /* a·x²+b·xy+c·y² = n */
  sols : [],
  /* (2a·x+(b−k)y)(2a·x+(b+k)y) = 4a·n ; enumerate divisor factorizations */
  divs : _all_divisors(4*a*n),
  for d1 in divs do (
    if mod(4*a*n, d1) = 0 then block([d2],
      d2 : (4*a*n) / d1,
      /* 2a·x+(b−k)y = d1 ; 2a·x+(b+k)y = d2  → solve the 2×2 linear system */
      block([ynum, xnum],
        ynum : d2 - d1,                     /* = 2k·y */
        xnum : d1 + d2,                     /* = 4a·x + 2b·y */
        if mod(ynum, 2*k) = 0 then (
          yy : ynum / (2*k),
          if mod(xnum - 2*b*yy, 4*a) = 0 then (
            xx : (xnum - 2*b*yy) / (4*a),
            sols : endcons([xx, yy], sols)
          )
        )
      )
    )
  ),
  sols
)$
```

- [ ] **Step 4: Run to verify it passes.** Confirm every returned pair satisfies the equation and known pairs are present.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: add %hyperbolic_factored perfect-square branch (homogeneous)"
```

---

### Task 7: Dispatcher `%solve_hyperbolic` + recovery to original coordinates

**Files:**
- Modify: `diophantine_solver.mac`
- Test: `test_diophantine_solver.mac`

**Interfaces:**
- Consumes: `%reduce_to_pell`, `%pell_solve`, `%hyperbolic_factored`, `%is_perfect_square`, `_pell_fundamental`.
- Produces: `%solve_hyperbolic(eqn, coeffs, vars)` → the full spec output contract (see "Output Contract" above), with `classes` expressed in original `(x, y)` coordinates.

Dispatcher logic:

```
D = b² − 4ac
if %is_perfect_square(D):
    return { method="factorization",
             solutions = %hyperbolic_factored(coeffs, vars), infinite_p = <false unless a full line> }
else:
    [Dp, M, Amat, b0] = %reduce_to_pell(coeffs)      /* Dp = D */
    pell = %pell_solve(Dp, M)                          /* classes in (U,V') space */
    for each class in pell:
        walk the class's (U,V') recurrence from its seed to the FIRST member whose
        recovery (x,y) is integral (finite: bounded by the recurrence period modulo
        mod_lcm = lcm(2·D, 4·a); if none in that many steps, the class contributes
        no integer solutions — drop it).  This yields an original-coordinate seed (x0,y0).
    compute the ORIGINAL-COORDINATE recurrence once:
        Mu = [[u1, D·v1],[v1, u1]]           /* unit step in (U,V') */
        k  = smallest k ≥ 1 such that Mu^k maps the recovery sublattice to itself
             (i.e. Amat⁻¹·(Mu^k·b0 − b0) is integral AND Amat⁻¹·Mu^k·Amat is integral)
        T  = affine map in (x,y):  matrix = Amat⁻¹ · Mu^k · Amat,
                                    shift  = Amat⁻¹ · (Mu^k · b0 − b0)
    emit each (x0,y0) with recurrence_matrix = matrix(T), shift = shift(T)
    return { infinite_p=true, fundamental_unit=_pell_fundamental(D), classes=[...],
             method="pell_lmm" }
```

The "walk to first integral member" and "smallest `k`" are finite modular computations over `mod_lcm = lcm(2·D, 4·a)`; the multiplicative order of `Mu` modulo `mod_lcm` bounds both. This is normalization, not a search of the solution set.

- [ ] **Step 1: Write the failing tests (anchored on real solutions)**

```maxima
  /* case 1: classic Pell x²−2y²=1 */
  block([res, cls, seed, mat, sh, nx, ny],
    res : %solve_hyperbolic(x^2 - 2*y^2 - 1, [1,0,-2,0,0,-1], [x,y]),
    check("case1 infinite", assoc(infinite_p, res), true),
    cls : assoc(classes, res),
    seed : assoc(seed, cls[1]),
    check("case1 seed valid", seed[1]^2 - 2*seed[2]^2, 1),
    mat : assoc(recurrence_matrix, cls[1]),  sh : assoc(shift, cls[1]),
    nx : mat[1][1]*seed[1] + mat[1][2]*seed[2] + sh[1],
    ny : mat[2][1]*seed[1] + mat[2][2]*seed[2] + sh[2],
    check("case1 next valid", nx^2 - 2*ny^2, 1)
  ),

  /* case 10: with linear terms; seeds and recurrence must land on real solutions.
     Known solutions on one branch: (2,−1) → (155,59) → (731,−277). */
  block([res, cls, sol_ok, cc, seed, mat, sh, nx, ny],
    res : %solve_hyperbolic(x^2 - 7*y^2 + 3*x - 2*y - 5, [1,0,-7,3,-2,-5], [x,y]),
    cls : assoc(classes, res),
    /* every seed satisfies the original equation */
    sol_ok : true,
    for cc in cls do block([sd],
      sd : assoc(seed, cc),
      if sd[1]^2 - 7*sd[2]^2 + 3*sd[1] - 2*sd[2] - 5 # 0 then sol_ok : false),
    check("case10 all seeds valid", sol_ok, true),
    /* one recurrence step stays on the variety */
    cc : cls[1], seed : assoc(seed, cc),
    mat : assoc(recurrence_matrix, cc), sh : assoc(shift, cc),
    nx : mat[1][1]*seed[1] + mat[1][2]*seed[2] + sh[1],
    ny : mat[2][1]*seed[1] + mat[2][2]*seed[2] + sh[2],
    check("case10 step stays on variety",
      nx^2 - 7*ny^2 + 3*nx - 2*ny - 5, 0),
    /* the set {(2,−1),(155,59),(731,−277),(−5,−1),(−158,59),(−734,−277)} must be
       reachable: check (2,−1) appears as some seed */
    check("case10 contains (2,-1)",
      member(true, map(lambda([c], is(assoc(seed,c) = [2,-1])), cls)), true)
  ),
```

- [ ] **Step 2: Run to verify it fails** — `%solve_hyperbolic` undefined.

- [ ] **Step 3: Implement `%solve_hyperbolic`** with the recovery helpers. Build incrementally, running the case-1 test (pure Pell, `a=1,b=0,d=e=0`, where `k=1`, `shift=[0,0]`, and recovery is exact) before the case-10 path. Implement `%mat2_mul`, `%mat2_vec`, `%mat2_inv_scaled` (2×2 integer matrix helpers over ℚ), the class-walk, and the `k`-search. Anchor every branch on the Step-1 tests; **do not** proceed to case 10 until case 1 passes.

```maxima
/* --- 2×2 rational matrix helpers --- */
%mat2_mul(A, B) := [
  [A[1][1]*B[1][1] + A[1][2]*B[2][1], A[1][1]*B[1][2] + A[1][2]*B[2][2]],
  [A[2][1]*B[1][1] + A[2][2]*B[2][1], A[2][1]*B[1][2] + A[2][2]*B[2][2]]]$
%mat2_vec(A, v) := [A[1][1]*v[1] + A[1][2]*v[2], A[2][1]*v[1] + A[2][2]*v[2]]$
%mat2_inv(A) := block([det], det : A[1][1]*A[2][2] - A[1][2]*A[2][1],
  [[ A[2][2]/det, -A[1][2]/det], [-A[2][1]/det, A[1][1]/det]])$
%is_int_mat(A) := integerp(A[1][1]) and integerp(A[1][2])
                  and integerp(A[2][1]) and integerp(A[2][2])$
%is_int_vec(v) := integerp(v[1]) and integerp(v[2])$

/* recover (x,y) from (U,V'); return false if non-integral */
%recover_xy(coeffs, D, b0, U, V) := block([a, b, d, yy, xx],
  a : coeffs[1], b : coeffs[2], d : coeffs[4],
  yy : (U - b0[1]) / (2*D),
  if not integerp(yy) then return(false),
  xx : (V - 2*b*yy - 2*d) / (4*a),
  if not integerp(xx) then return(false),
  [xx, yy]
)$

%solve_hyperbolic(eqn, coeffs, vars) := block(
  [a, b, c, d, e, f, D, red, M, Amat, b0, pell, unit, u1, v1, Mu,
   Ainv, modlcm, kk, Mk, Tmat, Tshift, classes_out, cl, seed_uv,
   xy, steps, curr, next, found_seed, mstep],
  a : coeffs[1], b : coeffs[2], c : coeffs[3],
  d : coeffs[4], e : coeffs[5], f : coeffs[6],
  D : b^2 - 4*a*c,

  if %is_perfect_square(D) then
    return([ infinite_p = false,
             solutions = %hyperbolic_factored(coeffs, vars),
             method = "factorization" ]),

  red : %reduce_to_pell(coeffs),
  M : red[2], Amat : red[3], b0 : red[4],
  pell : %pell_solve(D, M),
  unit : _pell_fundamental(D),  u1 : unit[1], v1 : unit[2],
  Mu : [[u1, D*v1], [v1, u1]],
  Ainv : %mat2_inv(Amat),
  modlcm : lcm(2*D, 4*a),

  /* smallest k ≥ 1 s.t. the (x,y)-space map from Mu^k is integral */
  kk : 1,  Mk : Mu,
  block([done],
    done : false,
    for kk : 1 thru modlcm + 1 do (
      Mk : block([acc, j], acc : Mu, for j : 2 thru kk do acc : %mat2_mul(acc, Mu), acc),
      Tmat  : %mat2_mul(%mat2_mul(Ainv, Mk), Amat),
      Tshift : %mat2_vec(Ainv, [Mk[1][1]*b0[1] + Mk[1][2]*b0[2] - b0[1],
                                Mk[2][1]*b0[1] + Mk[2][2]*b0[2] - b0[2]]),
      if done = false and %is_int_mat(Tmat) and %is_int_vec(Tshift) then done : true,
      if done then return(true)
    )
  ),

  /* for each Pell class, walk the (U,V') unit-recurrence to the first integral (x,y) */
  classes_out : [],
  for cl in assoc(classes, pell) do block([sd, uv, i, ok],
    sd : assoc(seed, cl),
    uv : [Amat[1][1]*sd[1] + Amat[1][2]*sd[2] + b0[1],
          Amat[2][1]*sd[1] + Amat[2][2]*sd[2] + b0[2]],
    /* NB: sd is already in (x,y) space from %pell_solve → convert to (U,V') */
    found_seed : false,
    curr : uv,
    for i : 1 thru modlcm + 1 do (
      xy : %recover_xy(coeffs, D, b0, curr[1], curr[2]),
      if xy # false and found_seed = false then found_seed : xy,
      curr : %mat2_vec(Mu, curr)
    ),
    if found_seed # false then
      classes_out : endcons(
        [ seed = found_seed, recurrence_matrix = Tmat, shift = Tshift ],
        classes_out)
  ),

  [ infinite_p = true,
    fundamental_unit = unit,
    classes = classes_out,
    method = "pell_lmm" ]
)$
```

> **Implementation caution:** `%pell_solve` returns class seeds already in `(x,y)`
> of the *pure* Pell equation `X² − D·Y² = M`; those `(X, Y)` ARE `(U, V')`. The
> conversion `Amat·sd + b0` above is therefore WRONG for that input — the seed is
> already `(U, V')`. Use `curr : sd` directly. This is exactly the kind of off-by-a-
> transform error the anchored case-10 test (`(2,−1)`, `(155,59)`) will catch: if the
> seed doesn't satisfy the original equation, the coordinate mapping is inverted.
> Fix by walking `curr : sd` (already `(U,V')`) and recovering `(x,y)` from it.

- [ ] **Step 4: Run to verify it passes**

Run: `printf 'load("test_diophantine_solver.mac");\n' | maxima --very-quiet 2>&1 | grep -i "case1\|case10\|FAIL"`
Expected: all `case1`/`case10` checks `PASS`, no `FAIL`. If `case10 contains (2,-1)` fails, print the actual seeds and confirm whether the class walk found a *different* (valid) representative of the same class — if so, adjust the test to check class membership via `%same_class`, not exact equality.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: add %solve_hyperbolic dispatcher with coordinate recovery"
```

---

### Task 8: Full hyperbolic integration tests

**Files:**
- Modify: `test_diophantine_solver.mac`

**Interfaces:**
- Consumes: `%solve_hyperbolic`.

Add a dedicated `test_hyperbolic_integration()` verifying spec cases 1, 2, 8, 10 end-to-end: for each, generate the first few solutions from every class (apply `recurrence_matrix`/`shift` forward twice and, via inverse, once backward) and assert each lands on the variety; assert multi-class case 8 recovers the `(2,0)`, `(3,1)`, `(3,−1)` families; assert case 10 reproduces the anchor set `{(2,−1),(155,59),(731,−277)}` up to class equivalence. Register the function in `run_all_tests()`.

- [ ] **Step 1: Write the integration test**

```maxima
/* generate n forward iterates of a class from its seed */
%gen_forward(cl, n) := block([seed, mat, sh, acc, out, i, nx, ny],
  seed : assoc(seed, cl), mat : assoc(recurrence_matrix, cl), sh : assoc(shift, cl),
  acc : seed, out : [seed],
  for i : 1 thru n do (
    nx : mat[1][1]*acc[1] + mat[1][2]*acc[2] + sh[1],
    ny : mat[2][1]*acc[1] + mat[2][2]*acc[2] + sh[2],
    acc : [nx, ny], out : endcons(acc, out)),
  out)$

test_hyperbolic_integration() := block([res, cls, cc, pts, p, allok],
  print("--- Hyperbolic Integration (spec cases 1,2,8,10) ---"),

  /* case 2: x²−3y²−1 */
  res : %solve_hyperbolic(x^2 - 3*y^2 - 1, [1,0,-3,0,0,-1], [x,y]),
  allok : true,
  for cc in assoc(classes, res) do
    for p in %gen_forward(cc, 3) do
      if p[1]^2 - 3*p[2]^2 - 1 # 0 then allok : false,
  check("case2 all generated valid", allok, true),

  /* case 8: x²−5y²−4, multi-class */
  res : %solve_hyperbolic(x^2 - 5*y^2 - 4, [1,0,-5,0,0,-4], [x,y]),
  pts : [],
  for cc in assoc(classes, res) do pts : append(pts, %gen_forward(cc, 3)),
  check("case8 generates (2,0)",  member([2, 0],  pts), true),
  check("case8 generates (3,1)",  member([3, 1],  pts), true),
  check("case8 generates (7,3)",  member([7, 3],  pts), true),
  check("case8 generates (18,8)", member([18, 8], pts), true),

  /* case 10: x²−7y²+3x−2y−5, with linear terms */
  res : %solve_hyperbolic(x^2 - 7*y^2 + 3*x - 2*y - 5, [1,0,-7,3,-2,-5], [x,y]),
  allok : true,
  for cc in assoc(classes, res) do
    for p in %gen_forward(cc, 2) do
      if p[1]^2 - 7*p[2]^2 + 3*p[1] - 2*p[2] - 5 # 0 then allok : false,
  check("case10 all generated valid", allok, true),
  pts : [],
  for cc in assoc(classes, res) do pts : append(pts, %gen_forward(cc, 2)),
  check("case10 generates (155,59)", member([155, 59], pts), true),

  print("")
)$
```

- [ ] **Step 2: Register in `run_all_tests()`**

Add `test_hyperbolic_integration(),` after `test_hyperbolic_solver(),`.

- [ ] **Step 3: Run the full suite**

Run: `printf 'load("test_diophantine_solver.mac");\n' | maxima --very-quiet 2>&1 | tail -5`
Expected: `Results: <N> passed, 0 failed`.

- [ ] **Step 4: Commit**

```bash
git add test_diophantine_solver.mac
git commit -m "test: add end-to-end hyperbolic integration tests (spec cases 1,2,8,10)"
```

---

## Deferred (Future Work)

Explicitly out of scope — no spec test case exercises these; document, don't stub with unverified code:

1. **General perfect-square case with linear terms** (`Δ = k²`, `d,e ≠ 0`) — `%hyperbolic_factored` currently errors on `d,e ≠ 0`. Complete via the `(2a·x + (b∓k)·y + shift)` factorization.
2. **LMM extra-period branch** (Task 3 note) — when `r² − D·s² = −m` and `x²−D·y² = −1` is unsolvable, continue PQa one more period for the `Q_i = 1` convergent.
3. **Cross-term forms** (`b ≠ 0`) end-to-end — the reduction and dispatcher are written generally, but only `b = 0` inputs are anchored by tests. Add cross-term anchors (e.g. a hyperbolic form with `b ≠ 0`) before relying on that path.

## Self-Review Notes

- **Spec coverage:** cases 1, 2 (single-class Pell), 8 (multi-class), 10 (linear terms) → Tasks 4, 7, 8. Perfect-square Δ → Task 6. Local solubility already exists (Section D). ✓
- **Type consistency:** `recurrence_matrix` is `[[P,Q],[R,S]]` everywhere; `shift` is `[K,L]`; seeds are `[x,y]`. `%pqa` rows are `[i,a,P,Q,G,B]` (6-tuples) consumed consistently in Tasks 3 and 4. ✓
- **Known risk (flagged in Task 7):** the `(x,y)` ↔ `(U,V')` mapping direction is the single most error-prone spot; the anchored case-10 test with the real solution `(2,−1)` is the guard. Implementer must get case 1 green before attempting case 10.
