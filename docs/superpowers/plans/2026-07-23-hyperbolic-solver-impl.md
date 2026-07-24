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
| `%reduce_to_pell(coeffs, vars)` | affine reduction: returns `[D, M, Uexpr, Vexpr]` (symbolic `U(x,y)`, `V(x,y)`) |
| `%hyperbolic_factored(...)` | `Δ = k²` perfect-square case via divisor enumeration |
| `%solve_hyperbolic(eqn, coeffs, vars)` | dispatcher → the spec output contract |

**Coordinate recovery uses Maxima's symbolic solver, not hand-rolled matrix algebra.** Given the symbolic reduction forms `U(x,y)`, `V(x,y)` and the unit step in `(U,V)` space, `linsolve` solves directly for the next `(x,y)` as affine expressions; `ratcoeff` + a constant substitution read off `[[P,Q],[R,S]]` and `[K,L]` (the same pattern as `%extract_coeffs`). Recurrence composition (when the one-step map isn't integral) uses Maxima's exact matrix power `^^` on the augmented affine matrix `matrix([P,Q,K],[R,S,L],[0,0,1])`. This removes all manual 2×2 inversion and the coordinate-direction pitfalls.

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
- Consumes: `vars = [v1, v2]` (the actual variable symbols, e.g. `[x, y]`), so the returned expressions are in the caller's variables.
- Produces: `%reduce_to_pell(coeffs, vars)` → `[D, M, Uexpr, Vexpr]` mapping `a·x²+b·xy+c·y²+d·x+e·y+f = 0` (with `Δ = b²−4ac > 0`, non-square) to `U² − D·V'² = M`, where `Uexpr`, `Vexpr` are **symbolic linear expressions in `v1, v2`**:

  ```
  D     = b² − 4·a·c
  Uexpr = 2·D·v2 + 2·(b·d − 2·a·e)
  Vexpr = 4·a·v1 + 2·b·v2 + 2·d
  M     = 4·[ (b·d − 2·a·e)² − D·(d² − 4·a·f) ]
  ```

  Identity: substituting any solution `(v1,v2)` of the original equation into `Uexpr, Vexpr` gives a `(U,V')` with `U² − D·V'² = M`. (Verified on cases 1, 8, 10.) Returning symbolic expressions — rather than a numeric matrix — lets the dispatcher recover `(x,y)` and derive the recurrence with `linsolve`/`ratcoeff` instead of manual inversion.

- [ ] **Step 1: Write the failing test**

Append to `test_hyperbolic_solver()`:

```maxima
  /* case 1: x²−2y²−1 → D=8; substituting (x,y)=(1,0) into U,V satisfies U²−8V²=M */
  block([red, D, M, Ue, Ve, U, V],
    red : %reduce_to_pell([1, 0, -2, 0, 0, -1], [x, y]),
    D : red[1], M : red[2], Ue : red[3], Ve : red[4],
    check("reduce case1 D", D, 8),
    U : subst([x=1, y=0], Ue),  V : subst([x=1, y=0], Ve),
    check("reduce case1 satisfies", U^2 - D*V^2, M)
  ),
  /* case 10: x²−7y²+3x−2y−5 → D=28, M=−3184; (2,−1)→U=−48,V=14 */
  block([red, D, M, Ue, Ve, U, V],
    red : %reduce_to_pell([1, 0, -7, 3, -2, -5], [x, y]),
    D : red[1], M : red[2], Ue : red[3], Ve : red[4],
    check("reduce case10 D", D, 28),
    check("reduce case10 M", M, -3184),
    U : subst([x=2, y=-1], Ue),  V : subst([x=2, y=-1], Ve),
    check("reduce case10 U,V", [U, V], [-48, 14]),
    check("reduce case10 satisfies", U^2 - D*V^2, M)
  ),
```

- [ ] **Step 2: Run to verify it fails** — `%reduce_to_pell` undefined.

- [ ] **Step 3: Implement `%reduce_to_pell`**

```maxima
/* Affine reduction of the general hyperbolic form to U² − D·V'² = M.
 * Returns [D, M, Uexpr, Vexpr] with U,V symbolic in vars = [v1, v2].
 * See docs/pell-algorithms-jetir2202033.md and plan Task 5 header. */
%reduce_to_pell(coeffs, vars) := block([a, b, c, d, e, f, D, M, v1, v2, Ue, Ve],
  a : coeffs[1], b : coeffs[2], c : coeffs[3],
  d : coeffs[4], e : coeffs[5], f : coeffs[6],
  v1 : vars[1], v2 : vars[2],
  D : b^2 - 4*a*c,
  if D <= 0 then error("%reduce_to_pell: expected Δ > 0, got ", D),
  M  : 4 * ((b*d - 2*a*e)^2 - D*(d^2 - 4*a*f)),
  Ue : 2*D*v2 + 2*(b*d - 2*a*e),
  Ve : 4*a*v1 + 2*b*v2 + 2*d,
  [D, M, Ue, Ve]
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

Dispatcher logic (symbolic recovery via `linsolve`):

```
D = b² − 4ac
if %is_perfect_square(D):
    return { method="factorization",
             solutions = %hyperbolic_factored(coeffs, vars), infinite_p = false }
else:
    [D, M, Uexpr, Vexpr] = %reduce_to_pell(coeffs, vars)   /* U,V symbolic in v1,v2 */
    (u1,v1) = _pell_fundamental(D)                          /* unit of x²−D·y²=1 */

    /* (1) DERIVE THE RECURRENCE symbolically, once.
       The unit step in (U,V) space: Unext = u1·U + D·v1·V ;  Vnext = v1·U + u1·V.
       Solve for the next (v1,v2) so that U(v1,v2)=Unext and V(v1,v2)=Vnext: */
    Unext = u1·Uexpr + D·v1·Vexpr ;  Vnext = v1·Uexpr + u1·Vexpr
    sol   = linsolve([ subst v2→n2 in Uexpr = Unext,
                       subst v1→n1 in Vexpr = Vnext ], [n1, n2])    /* affine in v1,v2 */
    read [[P,Q],[R,S]], [K,L] off rhs(sol) with ratcoeff + subst(0,0)
    Aff = matrix([P,Q,K],[R,S,L],[0,0,1])
    find smallest k≥1 with Aff^^k all-integer   /* usually k=1; bounded, see note */
    (recurrence_matrix, shift) = top 2×2 block and last column of Aff^^k

    /* (2) FIND ONE INTEGER SEED per Pell class of U²−D·V'²=M.
       %pell_solve(D,M) gives class seeds (X,Y) that ARE (U,V') coordinates.
       Recover (x,y) by linsolve([Uexpr=X, Vexpr=Y],[v1,v2]); if non-integral, step
       (X,Y) by the (U,V') unit matrix [[u1,D·v1],[v1,u1]] and retry — bounded walk. */
    for each Pell class seed (X,Y):
        (x0,y0) = first integral recover([Uexpr=X,Vexpr=Y]) walking (X,Y) by the unit
        if found: emit { seed=(x0,y0), recurrence_matrix, shift }

    return { infinite_p=true, fundamental_unit=(u1,v1), classes=[...], method="pell_lmm" }
```

Everything is exact: `linsolve`/`ratcoeff` keep rationals symbolic, and `Aff^^k` is Maxima's exact matrix power. The `k`-search and the seed-walk are finite normalizations bounded by `lcm(2·D, 4·a)` (the multiplicative order of the unit modulo that lcm) — not searches of the solution set. In practice the one-step map is already integral (`k=1`) for the spec cases, including case 10.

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

- [ ] **Step 3: Implement `%solve_hyperbolic`** using symbolic recovery. Build incrementally: get the case-1 test (pure Pell, where the recurrence is the unit matrix and `shift=[0,0]`) green before attempting case 10. Two small helpers plus the dispatcher.

```maxima
/* Extract the affine recurrence in (v1,v2) from the reduction.
 * Returns matrix([P,Q,K],[R,S,L],[0,0,1]) — the augmented affine map carrying
 * one solution to the next, derived by linsolve so direction is never in doubt. */
%hyp_recurrence(D, Ue, Ve, u1, v1, vars, kbound) := block(
  [x, y, n1, n2, Un, Vn, sol, xe, ye, P, Q, K, R, S, L, Aff, k, Ak],
  x : vars[1],  y : vars[2],
  Un : u1*Ue + D*v1*Ve,
  Vn : v1*Ue + u1*Ve,
  /* solve U(n1,n2)=Un, V(n1,n2)=Vn for the next point (n1,n2) in terms of (x,y) */
  sol : linsolve([ subst([x=n1, y=n2], Ue) = Un,
                   subst([x=n1, y=n2], Ve) = Vn ], [n1, n2]),
  xe : rhs(sol[1]),  ye : rhs(sol[2]),
  P : ratcoeff(xe, x),  Q : ratcoeff(xe, y),  K : subst([x=0, y=0], xe),
  R : ratcoeff(ye, x),  S : ratcoeff(ye, y),  L : subst([x=0, y=0], ye),
  Aff : matrix([P, Q, K], [R, S, L], [0, 0, 1]),
  /* smallest k ≥ 1 making the composed map all-integer (usually k=1) */
  Ak : Aff,  k : 1,
  while not %mat_all_integer(Ak) and k < kbound do
    (k : k + 1, Ak : Aff^^k),
  Ak
)$

/* true iff every entry of a 3×3 Maxima matrix is an integer */
%mat_all_integer(Mx) := block([r, c, ok],
  ok : true,
  for r : 1 thru 3 do for c : 1 thru 3 do
    if not integerp(Mx[r,c]) then ok : false,
  ok
)$

%solve_hyperbolic(eqn, coeffs, vars) := block(
  [a, b, c, d, e, f, D, x, y, red, M, Ue, Ve, unit, u1, v1,
   Aff, Prec, Qrec, Krec, Rrec, Srec, Lrec, umat, pell, classes_out,
   cl, seedXY, curr, i, rec, xy, found_seed, order_bound],
  a : coeffs[1], b : coeffs[2], c : coeffs[3],
  d : coeffs[4], e : coeffs[5], f : coeffs[6],
  x : vars[1],  y : vars[2],
  D : b^2 - 4*a*c,

  if %is_perfect_square(D) then
    return([ infinite_p = false,
             solutions = %hyperbolic_factored(coeffs, vars),
             method = "factorization" ]),

  red : %reduce_to_pell(coeffs, vars),
  M : red[2], Ue : red[3], Ve : red[4],
  unit : _pell_fundamental(D),  u1 : unit[1], v1 : unit[2],
  order_bound : lcm(2*D, 4*a) + 2,

  /* (1) recurrence in (x,y), as augmented 3×3 affine matrix */
  Aff : %hyp_recurrence(D, Ue, Ve, u1, v1, vars, order_bound),
  Prec : Aff[1,1], Qrec : Aff[1,2], Krec : Aff[1,3],
  Rrec : Aff[2,1], Srec : Aff[2,2], Lrec : Aff[2,3],

  /* (2) one integer seed per Pell class of U²−D·V'²=M.
     %pell_solve returns class seeds (X,Y) that are (U,V') coordinates.
     umat is the unit step in (U,V') space, used to walk to an integral (x,y). */
  umat : matrix([u1, D*v1], [v1, u1]),
  pell : %pell_solve(D, M),
  classes_out : [],
  for cl in assoc(classes, pell) do block([X, Y, cv, j],
    seedXY : assoc(seed, cl),
    cv : matrix([seedXY[1]], [seedXY[2]]),   /* (U,V') column */
    found_seed : false,
    for j : 1 thru order_bound do (
      xy : %recover_from_UV(Ue, Ve, cv[1,1], cv[2,1], vars),
      if xy # false and found_seed = false then found_seed : xy,
      cv : umat . cv
    ),
    if found_seed # false then
      classes_out : endcons(
        [ seed = found_seed,
          recurrence_matrix = [[Prec, Qrec], [Rrec, Srec]],
          shift = [Krec, Lrec] ],
        classes_out)
  ),

  [ infinite_p = true,
    fundamental_unit = unit,
    classes = classes_out,
    method = "pell_lmm" ]
)$

/* recover integer (x,y) from (U,V')=(Uval,Vval) via linsolve; false if non-integral */
%recover_from_UV(Ue, Ve, Uval, Vval, vars) := block([x, y, sol, xv, yv],
  x : vars[1],  y : vars[2],
  sol : linsolve([Ue = Uval, Ve = Vval], [x, y]),
  if sol = [] then return(false),
  xv : rhs(sol[1]),  yv : rhs(sol[2]),
  if integerp(xv) and integerp(yv) then [xv, yv] else false
)$
```

> **Why symbolic recovery removes the previous risk:** the earlier draft inverted a
> numeric 2×2 by hand and had to track which of `(x,y)` / `(U,V')` a seed lived in —
> the single most error-prone spot. Here `linsolve` solves the actual equations, so
> the direction is defined by the math, not by a hand-transcribed inverse. The
> anchored case-10 assertions (`(2,−1) → (155,59)`) still guard it, but the class of
> "inverted transform" bugs is gone. **Define `%mat_all_integer` and
> `%recover_from_UV` before `%solve_hyperbolic`** (Maxima needs them at call time,
> though top-level `:=` order does not matter for loaded files).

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
3. **`%sqrt_mod` performance (O(n) residue scan).** `%sqrt_mod(a,n)` scans all `n` residues; the LMM z-search in `%pell_classes` calls it with `n = |m|` up to `|M|`. For large-coefficient inputs (`|M| ~ 1e6+`) this costs seconds (e.g. `[13,5,-17,7,-3,-19]` ~10s). The spec test cases (small `M`) are unaffected. Fix: factor `n`, solve `z² ≡ a (mod p^e)` per prime power via Tonelli–Shanks + Hensel lifting, and CRT-combine. Deferred by user decision 2026-07-24. (The related `_all_divisors` O(|n|) scan was already fixed to O(√n).)
4. **Cross-term forms** (`b ≠ 0`) end-to-end — the reduction and dispatcher are written generally, but only `b = 0` inputs are anchored by tests. Add cross-term anchors (e.g. a hyperbolic form with `b ≠ 0`) before relying on that path.

## Self-Review Notes

- **Spec coverage:** cases 1, 2 (single-class Pell), 8 (multi-class), 10 (linear terms) → Tasks 4, 7, 8. Perfect-square Δ → Task 6. Local solubility already exists (Section D). ✓
- **Type consistency:** `recurrence_matrix` is `[[P,Q],[R,S]]` everywhere; `shift` is `[K,L]`; seeds are `[x,y]`. `%pqa` rows are `[i,a,P,Q,G,B]` (6-tuples) consumed consistently in Tasks 3 and 4. `%reduce_to_pell` returns `[D, M, Uexpr, Vexpr]` (Task 5), consumed by `%solve_hyperbolic` (Task 7). ✓
- **Recovery approach:** coordinate recovery and recurrence derivation use Maxima's `linsolve` + `ratcoeff` + exact matrix power `^^`, not hand-rolled inversion. Verified during planning: for case 10 the one-step map is `matrix([127,336,237],[48,127,90],[0,0,1])`, integral at `k=1`, and it sends `(2,−1)→(155,59)→(39746,15023)` — all on the variety. This eliminates the coordinate-direction bug class the earlier draft had to guard against.
- **Remaining check to watch in Task 7:** `%pell_solve` seeds are `(U,V')` coordinates (the pure-Pell `X,Y`), fed directly into `%recover_from_UV`; the case-10 assertions (`(2,−1)` reachable, one step stays on the variety) are the guard. Get case 1 green before case 10.
