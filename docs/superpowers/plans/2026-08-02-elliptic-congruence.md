# Congruence-Based Elliptic Solver Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the `Θ(√n)` elliptic scan with a congruence solve whose cost follows the factorisation of `n`, making `x²+xy+y² = 20081234831514625951` (24,576 solutions) tractable.

**Architecture:** `%solve_elliptic_congruence` mirrors `%solve_hyperbolic_legendre` stage for stage, reusing `%legendre_homogenize`, `%form_square_scales`, `%form_class_roots`, `%form_norm1_params` and `%form_unimodular_sub` unchanged. Exactly one algorithm is new: `%form_norm1_seeds_definite`, which Gauss-reduces the positive-definite norm-1 form `(P,Q,R)` while tracking the unimodular matrix, filters on `Pr = 1`, and enumerates the unit group by bounded search. The existing scan is retained as `%solve_elliptic_scan_path` and becomes the differential oracle.

**Tech Stack:** Maxima 5.49 on SBCL. Library is `diophantine_solver.mac`; the compiled scan is `dio_elliptic.lisp` (untouched by this plan). Full design: [`../specs/2026-08-02-elliptic-congruence-design.md`](../specs/2026-08-02-elliptic-congruence-design.md).

## Global Constraints

- **The default branch is `master`. There is no `main`.** Work happens on branch `item27-elliptic-congruence`, which already exists and holds the design doc. There is no remote; `git push` has nothing to push to.
- **No `Co-Authored-By` trailers in commit messages.** End each with `Claude-Session: https://claude.ai/code/session_01Pc6vDx7iMwbN5qEbnRRNTs`.
- **The gate for every change is the whole suite:** `maxima --very-quiet -b test_diophantine_solver.mac`. It ends with `Results: <n> passed, <m> failed` — read that line. A run can die mid-way with a Maxima error and print no `Results:` line at all; that is a failure, not a pass. **Baseline before this plan: 859 passed, 0 failed.** The count only ever goes up.
- **Maxima function names in this project are prefixed `%`.** Every new function below follows that.
- **Do not consult the web for Maxima builtins.** The manual is in the running Maxima: `maxima --very-quiet --batch-string='? round;'` for exact lookup, `?? sqrt` for inexact search. `?` and `??` swallow the rest of the line, so put one on a line by itself; `describe("round", exact)` has no such quirk.
- **`%form_class_roots_maxroots : 4096` is out of scope.** It caps roots per prime power inside `%form_class_roots_pp`'s `p | 2a` branch, not the CRT product across primes. Do not change it.
- **Do not touch the hyperbolic path**, including retrofitting hashed dedup there. File it as a follow-up instead.
- **Do not compile anything new to Lisp.** Item 13's lesson is that compilation answers a *measured* interpreter bottleneck; the prototype is already two orders of magnitude ahead in the interpreter.

## File Structure

| File | Responsibility | Change |
|---|---|---|
| `diophantine_solver.mac` | the library; Section G holds all elliptic code | Modify: rename scan body, add 4 functions + 1 constant, rewrite dispatcher |
| `test_diophantine_solver.mac` | the whole suite, one batch run | Modify: add 3 test functions, register them, retarget 2 existing pins |
| `docs/TODO.md` | item 27 | Modify: record resolution |
| `dio_elliptic.lisp` | compiled scan | **No change** — still library code, still called by the retained scan path |

All new library code goes in **Section G** (`diophantine_solver.mac:795`), after the retained scan path. It calls helpers that physically live in Section I ("Hyperbolic Solver"); Maxima resolves function names at call time, so definition order does not matter. Task 4 adds a one-line pointer to Section I's banner noting the helpers are now shared. Do not relocate those helpers — that is unrelated refactoring.

---

### Task 1: `%form_reduce_definite` — Gauss reduction with matrix tracking

**Files:**
- Modify: `diophantine_solver.mac` — insert after `%solve_elliptic`'s closing `)$` (currently line 880)
- Test: `test_diophantine_solver.mac` — new `test_form_reduce_definite()`, registered in `run_all_tests()` (line 4796)

**Interfaces:**
- Consumes: nothing from other tasks.
- Produces: `%form_reduce_definite(a, b, c)` → `[[ar, br, cr], U]` where `U` is a 2×2 Maxima `matrix` with `determinant(U) = 1`, `[ar,br,cr]` is reduced (`|br| ≤ ar ≤ cr`, and `br ≥ 0` when `|br| = ar` or `ar = cr`), and substituting `(x,y)ᵀ = U·(X,Y)ᵀ` into `a x² + b x y + c y²` yields `ar X² + br X Y + cr Y²`. Also produces the constant `%form_reduce_maxsteps`.

- [ ] **Step 1: Write the failing test**

Insert this immediately before `test_form_automorph()` in `test_diophantine_solver.mac` (line 1022):

```maxima
/* Gauss reduction of a positive definite form, with the transforming matrix.
 *
 * TODO item 27.  This is the O(log) step that replaces the O(sqrt n) scan: the
 * norm-1 form (P,Q,R) built from each congruence root is positive definite, and
 * reducing it decides in logarithmically many steps whether that root's class is
 * the principal one.  The MATRIX is the point -- an equivalence verdict alone
 * would say a solution exists without saying where it is. */
test_form_reduce_definite() := block([r, ok, a, b, c, U, ar, br, cr, X, Y, lhs_e, rhs_e],
  print("--- %form_reduce_definite (item 27) ---"),

  /* already reduced: the identity transform */
  r : %form_reduce_definite(1, 1, 1),
  check("reduce: (1,1,1) is already reduced", r[1], [1, 1, 1]),
  check("reduce: (1,1,1) transform is the identity", r[2], matrix([1,0],[0,1])),

  /* needs a swap: c < a */
  r : %form_reduce_definite(5, 0, 1),
  check("reduce: (5,0,1) -> (1,0,5)", r[1], [1, 0, 5]),

  /* needs translation: |b| > a */
  r : %form_reduce_definite(1, 4, 5),
  check("reduce: (1,4,5) -> (1,0,1)", r[1], [1, 0, 1]),

  /* discriminant is invariant under reduction */
  ok : true,
  for a : 1 thru 6 do for b : -8 thru 8 do for c : 1 thru 8 do
    if b^2 - 4*a*c < 0 then block([rr, d0, d1],
      rr : %form_reduce_definite(a, b, c),
      d0 : b^2 - 4*a*c,
      d1 : rr[1][2]^2 - 4*rr[1][1]*rr[1][3],
      if d0 # d1 then ok : false),
  check_bool("reduce: discriminant invariant over the sweep", ok),

  /* the output really is reduced, and canonically so */
  ok : true,
  for a : 1 thru 6 do for b : -8 thru 8 do for c : 1 thru 8 do
    if b^2 - 4*a*c < 0 then block([rr, ra, rb, rc],
      rr : %form_reduce_definite(a, b, c),
      ra : rr[1][1], rb : rr[1][2], rc : rr[1][3],
      if not (abs(rb) <= ra and ra <= rc) then ok : false,
      if (abs(rb) = ra or ra = rc) and rb < 0 then ok : false),
  check_bool("reduce: output satisfies the reduction inequalities", ok),

  /* U is unimodular */
  ok : true,
  for a : 1 thru 6 do for b : -8 thru 8 do for c : 1 thru 8 do
    if b^2 - 4*a*c < 0 then
      if determinant(%form_reduce_definite(a, b, c)[2]) # 1 then ok : false,
  check_bool("reduce: det U = 1 over the sweep", ok),

  /* THE fidelity test: substituting U into the original form must give the
     reduced form identically, as polynomials.  This is what makes the matrix
     usable for pulling representations back. */
  ok : true,
  for a : 1 thru 6 do for b : -8 thru 8 do for c : 1 thru 8 do
    if b^2 - 4*a*c < 0 then block([rr, UU, xs, ys],
      rr : %form_reduce_definite(a, b, c),  UU : rr[2],
      xs : UU[1][1]*X + UU[1][2]*Y,
      ys : UU[2][1]*X + UU[2][2]*Y,
      lhs_e : expand(a*xs^2 + b*xs*ys + c*ys^2),
      rhs_e : expand(rr[1][1]*X^2 + rr[1][2]*X*Y + rr[1][3]*Y^2),
      if expand(lhs_e - rhs_e) # 0 then ok : false),
  check_bool("reduce: U carries the original form onto the reduced form", ok),

  /* bignum coefficients, the case the item exists for */
  r : %form_reduce_definite(20081234831514625951, 20081234831514625949,
                            5020308707878656493),
  check_bool("reduce: bignum input stays reduced",
             abs(r[1][2]) <= r[1][1] and r[1][1] <= r[1][3]),
  check("reduce: bignum input preserves the discriminant",
        r[1][2]^2 - 4*r[1][1]*r[1][3],
        20081234831514625949^2 - 4*20081234831514625951*5020308707878656493),

  /* guards */
  check_bool("reduce: rejects a <= 0",
             errcatch(%form_reduce_definite(-1, 0, -1)) = []),
  check_bool("reduce: rejects an indefinite form",
             errcatch(%form_reduce_definite(1, 5, 1)) = []),

  print("")
)$
```

Register it in `run_all_tests()` immediately after the `test_form_class_roots(),` line:

```maxima
  test_form_reduce_definite(),
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E "form_reduce|Results:"`

Expected: FAILs referencing `%form_reduce_definite`, because the function does not exist. Maxima leaves an undefined function as a noun rather than erroring, so expect `FAIL` lines with noun-form actuals, not a crashed run. The `Results:` line must still print.

- [ ] **Step 3: Write the implementation**

Insert in `diophantine_solver.mac` after `%solve_elliptic`'s closing `)$` (line 880):

```maxima
/* Termination guard for %form_reduce_definite's reduction loop.
 *
 * Gauss reduction is logarithmic: each swap at least halves the leading
 * coefficient, so even a bignum input finishes in a few hundred steps.  1000 is
 * far above anything a real form needs and exists so that a bug in the loop
 * fails loudly instead of hanging the suite -- the same posture as
 * %automorph_kbound and %form_class_roots_maxroots.  Exceeding it is an error,
 * not a fallback. */
%form_reduce_maxsteps : 1000$

/* Gauss reduction of a POSITIVE DEFINITE form, with its transforming matrix.
 *
 * TODO item 27, spec §4.1.  Returns [[ar,br,cr], U] where U is unimodular and
 * (x,y)^T = U.(X,Y)^T carries a·x²+b·x·y+c·y² onto ar·X²+br·X·Y+cr·Y² exactly.
 *
 * WHY THE MATRIX.  An equivalence verdict alone would tell us a representation
 * exists without telling us what it is.  The whole congruence path works by
 * finding the reduced form's representations of 1 -- which are trivial to
 * enumerate -- and carrying them BACK through U.  U is the deliverable; the
 * reduced coefficients are just how we know when to stop.
 *
 * Two generators, applied alternately:
 *   translate  (a,b,c) -> (a, 2aq+b, aq²+bq+c)   with q = -round(b/(2a)),
 *              matrix [[1,q],[0,1]] -- brings b into (-a, a];
 *   swap       (a,b,c) -> (c, -b, a),
 *              matrix [[0,-1],[1,0]] -- fires when c < a.
 * Each swap at least halves a, so the loop is O(log) in the coefficient size.
 * That is the entire asymptotic argument of item 27: O(log n) here replaces
 * O(sqrt n) in the scan.
 *
 * THE BOUNDARY NORMALISATION IS LOAD-BEARING, not cosmetic.  Forcing b >= 0
 * when |b| = a or a = c is what makes the reduced form CANONICAL, and the
 * caller's class filter (%form_norm1_seeds_definite) depends on it: reduction
 * gives |br| <= ar, so ar = 1 forces br in {-1,0,1}, and br = D mod 2 leaves
 * br = 0 for even D and br = ±1 for odd D.  Only the normalisation rules out
 * br = -1 and pins the reduced form to (1,0,-D/4) or (1,1,(1-D)/4) -- the
 * principal form.  Without it, "ar = 1" would still mean "represents 1" but
 * would no longer identify WHICH form, and a separate equivalence test would
 * have to be added back.  Do not drop these two `if`s as tidy-up.
 *
 * ROUNDING TIES do not matter, and Maxima's `round` is banker's -- measured,
 * round(-5/2) = -2, round(-1/2) = 0, round(5/2) = 2, NOT half-away-from-zero.
 * It makes no difference here.  |b/(2a) − round(b/(2a))| <= 1/2 under either
 * convention, so |new b| <= a always; at an exact tie the two conventions give
 * b = +a and b = -a respectively, and the boundary normalisation below maps
 * both to +a.  Do not "fix" the rounding to match a textbook that assumes
 * half-away-from-zero.
 *
 * Positive definiteness is REQUIRED, not merely assumed -- `while c < a` would
 * not terminate on an indefinite form.  Both preconditions are checked loudly,
 * because reaching this with a bad form means a CALLER is wrong. */
%form_reduce_definite(a, b, c) := block([U, q, tmp, steps],
  if a <= 0 then
    error("%form_reduce_definite: a must be positive (the form must be ",
          "positive definite); got a=", a, " b=", b, " c=", c),
  if b^2 - 4*a*c >= 0 then
    error("%form_reduce_definite: discriminant must be negative; got ",
          b^2 - 4*a*c, " for a=", a, " b=", b, " c=", c),

  U : matrix([1, 0], [0, 1]),
  steps : 0,
  while true do (
    steps : steps + 1,
    if steps > %form_reduce_maxsteps then
      error("%form_reduce_definite: exceeded ", %form_reduce_maxsteps,
            " reduction steps; the loop is not converging. a=", a, " b=", b,
            " c=", c),
    /* translate b into (-a, a] */
    q : -round(b / (2*a)),
    if q # 0 then (
      /* c must be computed from the OLD b, so this order is not negotiable */
      c : a*q^2 + b*q + c,
      b : 2*a*q + b,
      U : U . matrix([1, q], [0, 1])
    ),
    if c < a then (
      tmp : a,  a : c,  c : tmp,  b : -b,
      U : U . matrix([0, -1], [1, 0])
    ) else return('reduced)
  ),

  /* canonical boundary: b >= 0 when |b| = a, or when a = c */
  if b < 0 and -b = a then (
    c : a + b + c,  b : -b,
    U : U . matrix([1, 1], [0, 1])
  ),
  if b < 0 and a = c then (
    b : -b,
    U : U . matrix([0, -1], [1, 0])
  ),

  [[a, b, c], U]
)$
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`

Expected: no `FAIL` lines, and `Results:` shows 859 + the new assertions passed, 0 failed.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -F - <<'EOF'
feat: %form_reduce_definite -- Gauss reduction with the transforming matrix (item 27)

The O(log) step that replaces the elliptic scan's O(sqrt n).  Two generators --
translate b into (-a, a], swap when c < a -- applied alternately until
|b| <= a <= c, accumulating the unimodular U as it goes.

The MATRIX is the deliverable, not the reduced coefficients.  An equivalence
verdict alone would say a representation exists without saying what it is; the
congruence path works by enumerating the reduced form's representations of 1 and
carrying them back through U.

The boundary normalisation (b >= 0 when |b| = a or a = c) is recorded as
load-bearing rather than cosmetic: it is what lets the caller's class filter be
the single comparison ar = 1.  Reduction gives |br| <= ar, so ar = 1 forces
br in {-1,0,1} and br = D mod 2 narrows that to 0 or +-1; only the normalisation
rules out -1 and pins the form to (1,0,-D/4) or (1,1,(1-D)/4) -- principal.
Drop those two lines and a separate equivalence test has to come back.

Guards are loud on both preconditions: a <= 0 and non-negative discriminant both
error, because `while c < a` does not terminate on an indefinite form and
reaching it with one means a CALLER is wrong.  %form_reduce_maxsteps = 1000
bounds the loop so a bug fails loudly instead of hanging the suite.

Tested over every positive definite (a,b,c) with a<=6, |b|<=8, c<=8 for four
invariants -- discriminant preserved, output reduced, det U = 1, and the
polynomial identity that U carries the original form onto the reduced one --
plus a bignum input and both guards.

Claude-Session: https://claude.ai/code/session_01Pc6vDx7iMwbN5qEbnRRNTs
EOF
```

---

### Task 2: `%definite_rep_ones` — the unit group, derived not hardcoded

**Files:**
- Modify: `diophantine_solver.mac` — insert after `%form_reduce_definite`
- Test: `test_diophantine_solver.mac` — new `test_definite_rep_ones()`, registered after `test_form_reduce_definite()`

**Interfaces:**
- Consumes: nothing (takes an already-reduced form; does not call Task 1).
- Produces: `%definite_rep_ones(a, b, c)` → list of `[s, t]` with `a s² + b s t + c t² = 1`, for a **reduced** positive definite `(a,b,c)`. Returns `[]` when `a ≠ 1`. Order is `t` ascending then `s` ascending within `t`.

- [ ] **Step 1: Write the failing test**

Insert immediately after `test_form_reduce_definite()`:

```maxima
/* Representations of 1 by a reduced positive definite form -- i.e. the unit
 * group of the order.
 *
 * TODO item 27.  The counts 6 / 4 / 2 for D = -3 / -4 / anything else are the
 * thing item 27 warned must NOT be hardcoded, and they are not: they fall out
 * of the bounded search.  The 6-vs-4 ratio is why the hexagonal form beats the
 * circle by exactly 3/2. */
test_definite_rep_ones() := block([r, ok, a, b, c],
  print("--- %definite_rep_ones (item 27) ---"),

  /* D = -3: the Eisenstein units, six of them */
  r : %definite_rep_ones(1, 1, 1),
  check("rep_ones: D=-3 has 6 units", length(r), 6),

  /* D = -4: the Gaussian units, four */
  r : %definite_rep_ones(1, 0, 1),
  check("rep_ones: D=-4 has 4 units", length(r), 4),
  check("rep_ones: D=-4 exact set", sort(r), sort([[1,0],[-1,0],[0,1],[0,-1]])),

  /* generic D: just +-1 */
  check("rep_ones: D=-20 has 2 units", length(%definite_rep_ones(1, 0, 5)), 2),
  check("rep_ones: D=-8 has 2 units",  length(%definite_rep_ones(1, 0, 2)), 2),
  check("rep_ones: D=-7 has 2 units",  length(%definite_rep_ones(1, 1, 2)), 2),

  /* a # 1 cannot represent 1: the minimum of a reduced form is its leading
     coefficient.  This IS the class filter. */
  check("rep_ones: non-principal reduced form represents nothing",
        %definite_rep_ones(2, 2, 3), []),
  check("rep_ones: (3,0,5) represents nothing", %definite_rep_ones(3, 0, 5), []),

  /* every returned pair really is a representation of 1, and the count is
     exactly 6/4/2 by discriminant, across every reduced form in a sweep */
  ok : true,
  for a : 1 thru 6 do for b : -6 thru 6 do for c : 1 thru 8 do
    if b^2 - 4*a*c < 0 and abs(b) <= a and a <= c
       and not ((abs(b) = a or a = c) and b < 0) then
      block([rr, p, D, want],
        rr : %definite_rep_ones(a, b, c),
        D : b^2 - 4*a*c,
        for p in rr do
          if a*p[1]^2 + b*p[1]*p[2] + c*p[2]^2 # 1 then ok : false,
        want : if a # 1 then 0 elseif D = -3 then 6 elseif D = -4 then 4 else 2,
        if length(rr) # want then ok : false),
  check_bool("rep_ones: every pair represents 1, counts are 6/4/2 by D", ok),

  /* closed under negation, which is what makes the caller's negation append
     unnecessary (unlike the hyperbolic %form_norm1_seeds) */
  ok : true,
  for a : 1 thru 4 do for b : -4 thru 4 do for c : 1 thru 6 do
    if b^2 - 4*a*c < 0 and abs(b) <= a and a <= c
       and not ((abs(b) = a or a = c) and b < 0) then
      block([rr, p],
        rr : %definite_rep_ones(a, b, c),
        for p in rr do
          if not member([-p[1], -p[2]], rr) then ok : false),
  check_bool("rep_ones: closed under negation", ok),

  print("")
)$
```

Register in `run_all_tests()` after `test_form_reduce_definite(),`:

```maxima
  test_definite_rep_ones(),
```

- [ ] **Step 2: Run the test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E "rep_ones|Results:"`

Expected: `FAIL` lines for every `rep_ones` assertion; `Results:` still prints.

- [ ] **Step 3: Write the implementation**

Insert in `diophantine_solver.mac` after `%form_reduce_definite`:

```maxima
/* All [s,t] with a·s² + b·s·t + c·t² = 1, for a REDUCED positive definite form.
 * This set is the unit group of the order of discriminant D = b²−4ac.
 *
 * TODO item 27, spec §4.3.  Item 27's explicit warning was that "any per-class
 * count must not hardcode ±1" -- D = -3 has 6 units and D = -4 has 4, which is
 * exactly why the hexagonal form beats the circle by 3/2.  Nothing is hardcoded
 * here; the counts fall out of the search bound.
 *
 * WHY a # 1 SHORT-CIRCUITS TO [].  The minimum of a reduced positive definite
 * form over nonzero integer pairs is its LEADING COEFFICIENT, so a form with
 * a > 1 cannot take the value 1 at all.  That single test is the whole class
 * filter of the congruence path: a congruence root whose norm-1 form reduces to
 * something with a > 1 belongs to a different class of the same discriminant
 * and contributes no solutions.  Measured on D = -20 (class number 2): n = 3
 * gives 2 congruence roots of which 0 survive here, matching the scan's [];
 * n = 21 gives 4 roots of which all 4 survive.
 *
 * WHY t IS BOUNDED BY 1.  Completing the square on the LEADING coefficient,
 *   4a·(a s² + b s t + c t²) = (2a s + b t)² − D·t²,
 * so a representation of 1 satisfies (2a s + b t)² = 4a − D·t²... and with
 * a = 1 that is (2s + b t)² = 4 + D·t².  D < 0 forces |D|·t² <= 4, and a
 * definite form has |D| >= 3, so t is in {-1,0,1}.  s then follows exactly from
 * the square root -- no search over s, and no floating point anywhere.
 *
 * ORDER is t ascending, then s ascending within t.  Callers must not depend on
 * it; %solve_elliptic_congruence sorts its final output regardless.
 *
 * The rt = 0 case would emit the same pair twice through the ± loop, so the
 * sign loop skips the negative branch there.  The `member` guard afterwards is
 * belt-and-braces on a list of at most 6 entries, not a performance concern. */
%definite_rep_ones(a, b, c) := block([D, out, t, val, rt, s, sgn],
  if a <= 0 then
    error("%definite_rep_ones: a must be positive; got a=", a, " b=", b,
          " c=", c),
  D : b^2 - 4*a*c,
  if D >= 0 then
    error("%definite_rep_ones: discriminant must be negative; got ", D),
  /* the class filter -- see the header */
  if a # 1 then return([]),

  out : [],
  for t : -1 thru 1 do (
    val : 4 + D*t^2,
    if val >= 0 then (
      rt : %integer_sqrt(val),
      /* isqrt truncates, so squaring back is the exact perfect-square test */
      if rt^2 = val then
        for sgn in [1, -1] do
          if not (rt = 0 and sgn = -1) then (
            s : (sgn*rt - b*t)/2,
            if integerp(s) and s^2 + b*s*t + c*t^2 = 1
               and not member([s, t], out) then
              out : endcons([s, t], out)
          )
    )
  ),
  out
)$
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`

Expected: no `FAIL` lines; `Results:` count risen again, 0 failed.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -F - <<'EOF'
feat: %definite_rep_ones -- the unit group, derived rather than hardcoded (item 27)

All [s,t] with a s^2 + b s t + c t^2 = 1 for a reduced positive definite form.
That set IS the unit group of the order: 6 for D = -3, 4 for D = -4, 2
otherwise.  Item 27's explicit warning was that a per-class count must not
hardcode +-1, and nothing here does -- the counts fall out of the search bound.

Completing the square on the LEADING coefficient gives (2s + bt)^2 = 4 + D t^2
when a = 1, so D < 0 and |D| >= 3 confine t to {-1,0,1} and s then follows
exactly from an isqrt.  No search over s, no floating point.

a # 1 short-circuits to [], and that single test is the entire class filter of
the congruence path: the minimum of a reduced positive definite form is its
leading coefficient, so a > 1 cannot represent 1, and the congruence root that
produced it belongs to another class of the same discriminant.  Measured on
D = -20 (class number 2): n = 3 gives 2 roots of which 0 survive, matching the
scan's []; n = 21 gives 4 roots of which all 4 survive.

Also pinned: closure under negation.  That is what makes the hyperbolic path's
negation append unnecessary here -- this enumeration is complete where the PQa
scan's is partial.

Claude-Session: https://claude.ai/code/session_01Pc6vDx7iMwbN5qEbnRRNTs
EOF
```

---

### Task 3: `%form_norm1_seeds_definite` — the definite replacement for the PQa scan

**Files:**
- Modify: `diophantine_solver.mac` — insert after `%definite_rep_ones`
- Test: `test_diophantine_solver.mac` — new `test_form_norm1_seeds_definite()`, registered after `test_definite_rep_ones()`

**Interfaces:**
- Consumes: `%form_reduce_definite(a,b,c)` → `[[ar,br,cr], U]` (Task 1); `%definite_rep_ones(a,b,c)` → list of `[s,t]` (Task 2); the existing `%form_norm1_params(a, b, c, np, T)` → `[P, Q, R]` with `P=(aT²+bT+c)/np`, `Q=−(2aT+b)`, `R=a·np`.
- Produces: `%form_norm1_seeds_definite(a, b, c, np, T, D)` → list of `[X, Y]` with `a X² + b X Y + c Y² = np`. Contract matches the hyperbolic `%form_norm1_seeds`, but the returned set is **complete** under the form's automorph group rather than partial. `D` is the *content-reduced* discriminant `fD`, not `Δ`. Requires `a > 0` and `np > 0`.

- [ ] **Step 1: Write the failing test**

Insert immediately after `test_definite_rep_ones()`:

```maxima
/* The definite replacement for %form_norm1_seeds' PQa convergent scan.
 *
 * TODO item 27.  Same contract as the hyperbolic version -- integer points
 * [X,Y] with a X² + b X Y + c Y² = n' -- but the returned set is COMPLETE under
 * the form's automorph group, where the PQa scan's is partial.  That completeness
 * is why the elliptic driver needs no %form_coset_closure and no negation
 * append; it is asserted directly below. */
test_form_norm1_seeds_definite() := block([r, ok, n, T, pts],
  print("--- %form_norm1_seeds_definite (item 27) ---"),

  /* x²+y² = 5, D = -4.  Roots of T²+1 = 0 mod 5 are T = 2 and T = 3. */
  r : %form_norm1_seeds_definite(1, 0, 1, 5, 2, -4),
  ok : true,
  for pts in r do if pts[1]^2 + pts[2]^2 # 5 then ok : false,
  check_bool("norm1_def: every emitted point represents n'", ok),
  check("norm1_def: D=-4 root gives 4 points", length(r), 4),

  /* the two roots together give all 8 representations of 5 */
  r : append(%form_norm1_seeds_definite(1, 0, 1, 5, 2, -4),
             %form_norm1_seeds_definite(1, 0, 1, 5, 3, -4)),
  check("norm1_def: both roots give all 8 representations",
        length(listify(setify(r))), 8),

  /* D = -3, the hexagonal form: 6 points per root */
  check("norm1_def: D=-3 root gives 6 points",
        length(%form_norm1_seeds_definite(1, 1, 1, 7, 2, -3)), 6),

  /* class number 2: a root whose class is NOT principal yields nothing.
     D = -20, n' = 3.  3 is represented by 2x²+2xy+3y², not by x²+5y². */
  ok : true,
  for T in %form_class_roots(1, 0, 5, 3) do
    if %form_norm1_seeds_definite(1, 0, 5, 3, T, -20) # [] then ok : false,
  check_bool("norm1_def: non-principal class contributes nothing", ok),

  /* ... while n' = 21 is represented, by all four of its roots */
  ok : true,
  for T in %form_class_roots(1, 0, 5, 21) do
    if length(%form_norm1_seeds_definite(1, 0, 5, 21, T, -20)) # 2 then ok : false,
  check_bool("norm1_def: principal class contributes 2 points per root", ok),

  /* NOTE: the completeness sweep against the scan lives in Task 5's
     test_elliptic_congruence_item27, not here -- it needs
     %solve_elliptic_scan_path, which Task 4 creates.  Everything in THIS
     function is self-contained, so this task ends at 0 failed like every
     other. */

  /* guards */
  check_bool("norm1_def: rejects non-positive n'",
             errcatch(%form_norm1_seeds_definite(1, 0, 1, -5, 2, -4)) = []),
  check_bool("norm1_def: rejects a T that is not a congruence root",
             errcatch(%form_norm1_seeds_definite(1, 0, 1, 5, 1, -4)) = []),
  check_bool("norm1_def: rejects a mismatched discriminant",
             errcatch(%form_norm1_seeds_definite(1, 0, 1, 5, 2, -8)) = []),

  print("")
)$
```

Register in `run_all_tests()` after `test_definite_rep_ones(),`:

```maxima
  test_form_norm1_seeds_definite(),
```

Everything in this test is self-contained — it calls no function that a later task creates — so this task ends at `0 failed` like every other. The completeness-against-the-scan sweep lives in Task 5.

- [ ] **Step 2: Run the test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E "norm1_def|Results:"`

Expected: `FAIL` on every `norm1_def` assertion.

- [ ] **Step 3: Write the implementation**

Insert in `diophantine_solver.mac` after `%definite_rep_ones`:

```maxima
/* Integer points [X,Y] with a·X² + b·X·Y + c·Y² = n', for a POSITIVE DEFINITE
 * form.  The definite counterpart of %form_norm1_seeds, and the function that
 * makes TODO item 27's asymptotic claim true.
 *
 * Same substitution as the hyperbolic version and the same %form_norm1_params:
 * X = T·Y − n'·k turns the equation into P·Y² + Q·Y·k + R·k² = 1 with
 * P = (aT²+bT+c)/n', Q = −(2aT+b), R = a·n', and Q²−4PR = D.  What changes is
 * how that norm-1 equation is SOLVED.  The hyperbolic version scans PQa
 * convergents, which is right for an indefinite form with an infinite unit
 * group.  Here the form is positive definite -- a > 0 and n' > 0 give R > 0,
 * and P > 0 because aT²+bT+c is a value of a definite form and can only vanish
 * if D >= 0 -- so it is Gauss reduction in O(log) steps instead.
 *
 * Three lines of actual algorithm:
 *   1. reduce (P,Q,R), keeping the unimodular U;
 *   2. the reduced form represents 1 iff its leading coefficient is 1
 *      (%definite_rep_ones enforces this and returns the unit group);
 *   3. carry each representation back: (Y,k)^T = U.(s,t)^T, X = T·Y − n'·k.
 *
 * D IS fD, NOT Delta.  The caller passes the CONTENT-REDUCED discriminant, as
 * %solve_hyperbolic_legendre does.  fD is what the unit group must be taken
 * over; passing Delta for an imprimitive form would get the 6/4/2 count wrong.
 *
 * COMPLETENESS, and why no coset closure is needed.  %form_norm1_seeds returns
 * whichever representatives its PQa expansion happens to reach, which is why
 * %solve_hyperbolic_legendre must afterwards close the result under M0^j
 * (TODO item 9) and why that function appends negations by hand.  Step 2 here
 * enumerates ALL representations of 1, so the seed set is complete before the
 * caller's integrality gate and there are no cosets left to close.  Do not add
 * a closure step to the elliptic driver on the analogy of the hyperbolic one.
 * The evidence is the exact counts: 2048 roots × 6 units = 12288 and 4096 × 6 =
 * 24576 for item 27's two large acceptance rows, both matching 6·2^k exactly.
 *
 * NO EARLY EXIT -- every representation contributes, so the loop runs to
 * completion.  The guards mirror %form_norm1_seeds' three, plus n' > 0 and
 * D < 0, both of which are the caller's responsibility to arrange and neither
 * of which can be recovered from here. */
%form_norm1_seeds_definite(a, b, c, np, T, D) := block(
  [prm, P, Q, R, red, U, out, p, Yk, Y, kk],
  if np <= 0 then
    error("%form_norm1_seeds_definite: n' must be positive for a positive ",
          "definite form; got n'=", np, ". The caller must return [] for ",
          "n' < 0 rather than call here."),
  if D >= 0 then
    error("%form_norm1_seeds_definite: D must be negative; got ", D),

  prm : %form_norm1_params(a, b, c, np, T),
  P : prm[1],  Q : prm[2],  R : prm[3],
  if R = 0 then
    error("%form_norm1_seeds_definite: R = a·n' = 0, the norm-1 form has ",
          "collapsed; the caller must use the dual or unimodular rung of the ",
          "T-reduction ladder. a=", a, " n'=", np),
  if not integerp(P) then
    error("%form_norm1_seeds_definite: P = (aT²+bT+c)/n' is not an integer (P=",
          P, "); T=", T, " is not a root mod ", np,
          " — %form_class_roots is wrong"),
  if Q^2 - 4*P*R # D then
    error("%form_norm1_seeds_definite: Q²−4PR = ", Q^2 - 4*P*R, " but D = ", D),

  red : %form_reduce_definite(P, Q, R),
  U : red[2],
  out : [],
  for p in %definite_rep_ones(red[1][1], red[1][2], red[1][3]) do (
    Yk : U . matrix([p[1]], [p[2]]),
    Y : Yk[1][1],  kk : Yk[2][1],
    out : endcons([T*Y - np*kk, Y], out)
  ),
  out
)$
```

- [ ] **Step 4: Run the test**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`

Expected: no `FAIL` lines; `Results:` count risen again, 0 failed.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -F - <<'EOF'
feat: %form_norm1_seeds_definite -- Gauss reduction replaces the PQa scan (item 27)

The definite counterpart of %form_norm1_seeds, and the function that makes item
27's asymptotic claim true.  Same substitution X = T*Y - n'*k and the same
%form_norm1_params; what changes is how P*Y^2 + Q*Y*k + R*k^2 = 1 is SOLVED.
The hyperbolic version scans PQa convergents, right for an indefinite form with
an infinite unit group.  Here a > 0 and n' > 0 make R > 0, and P > 0 because
a*T^2+b*T+c is a value of a definite form and can only vanish if D >= 0 -- so
the form is positive definite and Gauss reduction settles it in O(log) steps.

Three lines of algorithm: reduce keeping U, take the reduced form's
representations of 1, carry them back through U.

D is fD, the CONTENT-REDUCED discriminant, as in %solve_hyperbolic_legendre.
Passing Delta would get the 6/4/2 unit count wrong for every imprimitive form,
so the header says so and a guard rejects D >= 0.

Recorded prominently: this enumeration is COMPLETE, where the PQa scan's is
partial.  That is why the elliptic driver needs no %form_coset_closure (item 9)
and no negation append, and the header says not to add them on the analogy of
the hyperbolic path.  The evidence is the exact counts -- 2048 roots x 6 units =
12288 and 4096 x 6 = 24576 for item 27's two large rows, both matching 6*2^k.

One assertion in the new test is expected to fail until the next task lands: the
completeness sweep compares against %solve_elliptic_scan_path, which does not
exist yet.  Every other assertion passes.

Claude-Session: https://claude.ai/code/session_01Pc6vDx7iMwbN5qEbnRRNTs
EOF
```

---

### Task 4: The driver, the rename, and the dispatcher

**Files:**
- Modify: `diophantine_solver.mac:831` — rename `%solve_elliptic` to `%solve_elliptic_scan_path`
- Modify: `diophantine_solver.mac` — add `%elliptic_sort` and `%solve_elliptic_congruence` after `%form_norm1_seeds_definite`; add the new `%solve_elliptic` dispatcher
- Modify: `diophantine_solver.mac:1111` — one-line note on Section I's banner
- Test: `test_diophantine_solver.mac` — no new test function; the existing suite is the gate

**Interfaces:**
- Consumes: `%form_norm1_seeds_definite(a,b,c,np,T,D)` → list of `[X,Y]` (Task 3); the existing `%legendre_homogenize(coeffs)` → `[n, α, β, sc]`, `%form_square_scales(n)` → ascending list of `g`, `%form_class_roots(a,b,c,m)` → ascending roots, `%form_unimodular_sub(a,b,c,np)` → `[i,j,m,q,a2,b2,c2]`.
- Produces: `%solve_elliptic_scan_path(eqn, coeffs, vars)` (the old body, unchanged behaviour); `%solve_elliptic_congruence(coeffs, vars)` → sorted list of `[x,y]`; `%solve_elliptic(eqn, coeffs, vars)` → same list, now dispatching to the congruence path; `%elliptic_sort(pts, csign)`.

- [ ] **Step 1: Rename the scan path**

In `diophantine_solver.mac:831`, change the definition line only:

```maxima
%solve_elliptic_scan_path(eqn, coeffs, vars) := block([
```

Then insert this paragraph into that function's existing header comment, immediately after the `Algorithm (Alpertron):` block:

```
 * RETAINED, NOT DISPATCHED (TODO item 27).  This is the Theta(sqrt n) scan.
 * %solve_elliptic now dispatches to %solve_elliptic_congruence instead, and
 * this function survives as the differential oracle for it -- exactly as item 6
 * retained %solve_hyperbolic_old_path.  It is only fast enough to serve as one
 * because item 13 compiled its inner loop; when item 13 was filed it was not.
 * Its output ORDER is the published contract that the congruence path sorts
 * itself into, so changing the order here breaks that path's tests too.
```

- [ ] **Step 2: Run the suite to confirm the rename is the only change**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`

Expected: FAILs wherever tests still call `%solve_elliptic` (which is now undefined), including `test_elliptic_solver`. This confirms the rename took effect. Do not fix the tests yet — Step 3 restores `%solve_elliptic` as a dispatcher.

- [ ] **Step 3: Write the sort helper, the driver, and the dispatcher**

Insert in `diophantine_solver.mac` after `%form_norm1_seeds_definite`:

```maxima
/* Sort points into the scan's emitted order: x ascending, and within one x the
 * +sqrt(Delta_y) root before the −sqrt(Delta_y) root.
 *
 * TODO item 27.  `csign` is the ORIGINAL c, before %solve_elliptic_congruence's
 * negate-if-negative-definite step, because the order is a property of the
 * equation the caller asked about.  For c > 0 the +sqrt root is the LARGER y,
 * so the tie-break is descending; for c < 0 it is ascending.  Both measured
 * against the scan on x²+y²=25 and −x²−y²+25=0:
 *
 *   c > 0:  [-5,0], [-4,3], [-4,-3], [-3,4], [-3,-4], [0,5], [0,-5], ...
 *   c < 0:  [-5,0], [-4,-3], [-4,3], [-3,-4], [-3,4], [0,-5], [0,5], ...
 *
 * WHY SORTING IS ALLOWED HERE.  dio_elliptic.lisp's ORDER note says "do not
 * tidy this into a sort", and that instruction is about THE SCAN, whose emitted
 * order is the published contract.  It does not forbid sorting a DIFFERENT
 * implementation into that same contract -- which is the only way the two paths
 * can be compared element by element rather than as sets.  Measured at 0.014 s
 * for 24,576 points, so it is free next to the solve.
 *
 * c = 0 cannot reach here: Delta = b²−4ac would be b² >= 0, not elliptic. */
%elliptic_sort(pts, csign) := block([],
  if csign = 0 then
    error("%elliptic_sort: c = 0 is not an elliptic form"),
  if csign > 0 then
    sort(pts, lambda([p, q],
      if p[1] # q[1] then p[1] < q[1] else p[2] > q[2]))
  else
    sort(pts, lambda([p, q],
      if p[1] # q[1] then p[1] < q[1] else p[2] < q[2]))
)$

/* Solve a·x²+b·x·y+c·y²+d·x+e·y+f = 0 for Delta < 0 by congruence roots and
 * definite-form reduction.  Returns ALL integer solutions as [[x1,y1], ...].
 *
 * TODO item 27, spec §1.  Replaces the Theta(sqrt n) scan
 * (%solve_elliptic_scan_path), which is retained as this function's differential
 * oracle.  Measured on item 27's two large acceptance rows:
 *
 *   n = 194963444966161417    12,288 points   0.878 s   (scan 18.4 s)
 *   n = 20081234831514625951  24,576 points   2.167 s   (scan ~5 min)
 *
 * the second being the row item 27 called "currently intractable".
 *
 * SIX STAGES, mirroring %solve_hyperbolic_legendre stage for stage.  Only
 * stage 4 and the dedup/sort are new code; 1b, 1c, 2, 3 and 5 are that
 * function's helpers called unchanged:
 *   1a. negate when a < 0                        (definite sign, below)
 *   1b. content cg = gcd(a,b,c), fD = Delta/cg²
 *   1c. %legendre_homogenize    D·x = X+alpha, D·y = Y+beta  ⇒  aX²+bXY+cY² = n
 *   2.  %form_square_scales     per g with g²|n, solve n/g² primitively
 *   3.  %form_class_roots       roots of a·T²+b·T+c ≡ 0 (mod n')
 *   4.  %form_norm1_seeds_definite   reduce, filter on leading coeff 1, pull back
 *   5.  integrality gate        x = (X+alpha)/sc, y = (Y+beta)/sc
 *   6.  hashed dedup, then %elliptic_sort
 *
 * Reusing 1b–3 and 5 is why item 27's three listed hazards need no new work:
 * d,e ≠ 0 landing on a coset is handled by the Legendre transform plus the
 * stage-5 gate, non-primitive n by %form_square_scales, imprimitive forms by
 * the content reduction.
 *
 * STAGE 1a.  Delta < 0 gives a definite form, but possibly NEGATIVE definite
 * (a < 0, c < 0).  Gauss reduction assumes positive definite and stage 4
 * requires R = a·n' > 0, so negating all six coefficients -- which preserves the
 * solution set exactly -- runs unconditionally when a < 0 and nothing downstream
 * needs a sign branch.  a = 0 cannot occur: Delta = b² >= 0 would not be
 * elliptic, so a and c are both nonzero and share a sign.  The ORIGINAL c is
 * kept in `csign` for stage 6, because the emitted order belongs to the
 * equation the caller asked about, not to the negated one.
 *
 * DEGENERATE n, all three finite rather than erroneous:
 *   cg ∤ n   -- genuine no-solution;
 *   n < 0    -- a positive definite form takes no negative values;
 *   n = 0    -- aX²+bXY+cY² = 0 with Delta < 0 forces X = Y = 0, so there is
 *               exactly one candidate, which then faces the stage-5 gate like
 *               any other.  Same degenerate-FINITE reasoning as
 *               %solve_hyperbolic_legendre's n = 0 branch, reached by a
 *               different route (there, Delta non-square).
 *
 * NO COSET CLOSURE AND NO NEGATION APPEND, unlike %solve_hyperbolic_legendre.
 * Those exist because the PQa scan leaves the seed set partial before the gate;
 * stage 4 here is complete.  See %form_norm1_seeds_definite's header.
 *
 * DEDUP IS HASHED, not `member` against a list.  Measured on the 24,576-point
 * row, a member-based dedup costs 4.244 s -- twice the entire solve -- and
 * removes nothing.  The hashed array follows %pqa_periods' precedent, including
 * the `local(seen)` that stops the table persisting between calls; an unset
 * entry evaluates to the noun seen[x,y], which is not `true`, so no
 * initialisation pass is needed.  Dedup is kept rather than dropped because
 * "removed nothing" is one measurement, not a proof that no g pass can collide
 * with another.
 *
 * EARLY EXIT: one, a top-level `return` for the cg ∤ n no-solution case.  A
 * `return` at the top level of a `block` exits the block, which that line
 * relies on; a `return` inside any `for` below would exit only the loop, and
 * every loop must run to completion anyway. */
%solve_elliptic_congruence(coeffs, vars) := block(
  [a, b, c, d, e, f, D, csign, cg, fa, fb, fc, fD, hom, n, al, be, sc,
   raw, g, out, p, xv, yv],
  a : coeffs[1], b : coeffs[2], c : coeffs[3],
  d : coeffs[4], e : coeffs[5], f : coeffs[6],
  D : b^2 - 4*a*c,
  if D >= 0 then
    error("%solve_elliptic_congruence: expected Δ < 0, got ", D),

  csign : c,

  /* stage 1a */
  if a < 0 then (
    a : -a,  b : -b,  c : -c,  d : -d,  e : -e,  f : -f
  ),

  /* stage 1b */
  cg : gcd(gcd(a, b), c),
  fa : a/cg,  fb : b/cg,  fc : c/cg,  fD : D/cg^2,

  /* stage 1c */
  hom : %legendre_homogenize([a, b, c, d, e, f]),
  n : hom[1],  al : hom[2],  be : hom[3],  sc : hom[4],
  if cg > 1 then (
    if not integerp(n/cg) then return([]),
    n : n/cg
  ),

  raw : [],
  if n = 0 then raw : [[0, 0]]
  elseif n > 0 then
    /* stage 2 */
    for g in %form_square_scales(n) do block([npr, T, sd],
      npr : n/g^2,
      /* stage 3, on the T-reduction ladder; stage 4 inside */
      if gcd(fa, npr) = 1 then (
        for T in %form_class_roots(fa, fb, fc, npr) do
          for sd in %form_norm1_seeds_definite(fa, fb, fc, npr, T, fD) do
            raw : endcons([g*sd[1], g*sd[2]], raw)
      ) elseif gcd(fc, npr) = 1 then (
        /* dual rung: solve with (c,b,a) and swap the coordinates back */
        for T in %form_class_roots(fc, fb, fa, npr) do
          for sd in %form_norm1_seeds_definite(fc, fb, fa, npr, T, fD) do
            raw : endcons([g*sd[2], g*sd[1]], raw)
      ) else block([sub, i2, j2, m2, q2, a2, b2, c2],
        sub : %form_unimodular_sub(fa, fb, fc, npr),
        i2 : sub[1], j2 : sub[2], m2 : sub[3], q2 : sub[4],
        a2 : sub[5], b2 : sub[6], c2 : sub[7],
        for T in %form_class_roots(a2, b2, c2, npr) do
          for sd in %form_norm1_seeds_definite(a2, b2, c2, npr, T, fD) do
            raw : endcons([g*(i2*sd[1] + j2*sd[2]),
                           g*(m2*sd[1] + q2*sd[2])], raw)
      )
    ),

  /* stages 5 and 6 */
  block([seen],
    local(seen),
    out : [],
    for p in raw do (
      xv : (p[1] + al)/sc,
      yv : (p[2] + be)/sc,
      if integerp(xv) and integerp(yv) and seen[xv, yv] # true then (
        seen[xv, yv] : true,
        out : endcons([xv, yv], out)
      )
    )
  ),

  %elliptic_sort(out, csign)
)$

/* Solve a·x²+b·x·y+c·y²+d·x+e·y+f = 0 for Delta < 0 (definite form).
 * Returns ALL integer solutions as [[x1,y1], [x2,y2], ...].
 *
 * TODO item 27.  A dispatcher since the congruence rewrite: the Theta(sqrt n)
 * scan that used to be this function's body is %solve_elliptic_scan_path, which
 * is retained, still tested, and no longer dispatched to.  Item 6 set that
 * precedent with %solve_hyperbolic_old_path, and the reason is the same -- one
 * live path means one correctness surface, and the retired path becomes a
 * differential oracle worth more than a second dispatch target.
 *
 * NO THRESHOLD.  Choosing the scan for narrow ranges and the congruence path
 * above some width was considered and rejected: it keeps two live paths and a
 * tuning constant, and it hides congruence-path bugs behind exactly the small
 * cases the suite covers most heavily.
 *
 * `eqn` is unused, and `vars` is passed through unused as well.  Both are kept
 * because %solve_diophantine_full calls this as
 * %solve_elliptic(eqn, coeffs, vars) and %solve_elliptic_scan_path takes the
 * same three arguments; changing the signature would desynchronise the two
 * paths for no gain. */
%solve_elliptic(eqn, coeffs, vars) := %solve_elliptic_congruence(coeffs, vars)$
```

- [ ] **Step 4: Note the shared helpers on Section I's banner**

At `diophantine_solver.mac:1111`, immediately after the Section I banner comment block, add:

```maxima
/* NOTE (TODO item 27): %legendre_homogenize, %form_square_scales,
 * %form_class_roots, %form_norm1_params and %form_unimodular_sub below are
 * SHARED with Section G's %solve_elliptic_congruence, not hyperbolic-only.
 * They live here for history, not because the elliptic path is a guest. */
```

- [ ] **Step 5: Run the whole suite**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`

Expected: **no FAIL lines**, `Results:` at 0 failed, with a count above the Task 3 total. In particular `test_elliptic_solver` (the four legacy assertions at line 355) now exercises the congruence path and must still pass unchanged — that is the order contract holding.

If `test_elliptic_solver` fails on point ORDER rather than on the set of points, the bug is in `%elliptic_sort`'s tie-break direction, not in the solve. Compare directly:

```sh
maxima --very-quiet --batch-string='load("diophantine_solver.mac")$
print(%solve_elliptic_scan_path(x^2+y^2-25,[1,0,1,0,0,-25],[x,y]))$
print(%solve_elliptic(x^2+y^2-25,[1,0,1,0,0,-25],[x,y]))$'
```

- [ ] **Step 6: Commit**

```bash
git add diophantine_solver.mac
git commit -F - <<'EOF'
feat: dispatch the elliptic path to the congruence solve (item 27)

%solve_elliptic's Theta(sqrt n) body becomes %solve_elliptic_scan_path --
retained, still tested, no longer dispatched -- and %solve_elliptic becomes a
thin dispatcher onto the new %solve_elliptic_congruence.  Item 6 set the
precedent with %solve_hyperbolic_old_path: one live path is one correctness
surface, and the retired path is worth more as a differential oracle than as a
second dispatch target.  It is only fast enough to BE one because item 13
compiled its inner loop.

No threshold and no tuning constant.  Picking the scan for narrow ranges was
considered and rejected in the header: it keeps two live paths and hides
congruence-path bugs behind exactly the small cases the suite covers most.

Six stages, mirroring %solve_hyperbolic_legendre; only stage 4 and the dedup and
sort are new code.  Stages 1b-3 and 5 are that function's helpers called
unchanged, which is why item 27's three listed hazards needed no new work:
d,e != 0 landing on a coset is the Legendre transform plus the integrality gate,
non-primitive n is %form_square_scales, imprimitive forms are the content
reduction.  Section I's banner now says those five helpers are shared rather
than hyperbolic-only.

Stage 1a negates all six coefficients when a < 0, so the negative definite case
needs no sign branch anywhere downstream; the ORIGINAL c is kept for the sort,
since the emitted order belongs to the equation the caller asked about.  All
three degenerate n cases are finite rather than erroneous and the header derives
each: cg not dividing n, n < 0, and n = 0.

Dedup is hashed, following %pqa_periods including the load-bearing local(seen).
Measured on the 24,576-point row a member-based dedup costs 4.244 s -- twice the
entire solve -- and removes nothing.  It is kept anyway, because "removed
nothing" is one measurement rather than a proof about g-pass collisions.

%elliptic_sort restores the scan's published order: x ascending, +sqrt root
first, which is descending y for c > 0 and ascending for c < 0, both measured.
The header records why sorting is allowed here at all -- dio_elliptic.lisp's
"do not tidy this into a sort" governs THE SCAN, whose order is the contract,
and does not forbid sorting a different implementation into that contract.

test_elliptic_solver's four legacy assertions now run against the congruence
path unchanged, which is the order contract holding.

Claude-Session: https://claude.ai/code/session_01Pc6vDx7iMwbN5qEbnRRNTs
EOF
```

---

### Task 5: Differential sweep and the acceptance set

**Files:**
- Modify: `test_diophantine_solver.mac` — new `test_elliptic_congruence_item27()`, registered near the end of `run_all_tests()` beside the other item tests

**Interfaces:**
- Consumes: `%solve_elliptic_congruence(coeffs, vars)` and `%solve_elliptic_scan_path(eqn, coeffs, vars)` (Task 4).
- Produces: nothing consumed by later tasks.

- [ ] **Step 1: Write the test**

Insert immediately before `test_elliptic_scan_item13()` in `test_diophantine_solver.mac` (line 4611):

```maxima
/* ========== item 27: the congruence elliptic solver ========================
 *
 * The scan is Theta(sqrt n) while the output is O(n^eps): 1,019,708,311 scan
 * steps for 12,288 answers.  %solve_elliptic_congruence replaces it with a
 * congruence solve whose cost follows the factorisation of n.
 *
 * TWO KINDS OF ASSERTION HERE, and they are doing different jobs.  The
 * differential sweep is the CORRECTNESS gate -- the retained scan is an
 * independent implementation and the two must agree element for element,
 * including order.  The acceptance set is the ASYMPTOTIC gate: its counts come
 * from the closed form 6*2^k for squarefree n with k primes = 1 mod 3, so they
 * are known independently of both implementations, and the last row is one the
 * scan cannot deliver at all in reasonable time.
 *
 * ELEMENT-BY-ELEMENT, not set comparison.  %elliptic_sort exists precisely so
 * this can be `=` on two lists; weakening it to setify() would stop testing the
 * published order and would let an ordering regression through. */
test_elliptic_congruence_item27() := block(
  [ok, cnt, t0, elapsed, r, p, cf, a, b, c, d, e, f],
  print("--- %solve_elliptic_congruence (item 27) ---"),

  /* ---- differential sweep against the retained scan ---- */
  ok : true,  cnt : 0,
  t0 : elapsed_real_time(),
  for a : 1 thru 3 do for b : -2 thru 2 do for c : 1 thru 3 do
    if b^2 - 4*a*c < 0 then
      for d : -1 thru 1 do for e : -1 thru 1 do for f : -20 thru 0 do
        block([eqn, sgn, aa, bb, cc, dd, ee, ff, got, want],
          /* both definiteness signs: sgn = -1 negates the whole equation, which
             preserves the solution set and exercises stage 1a */
          for sgn in [1, -1] do (
            aa : sgn*a, bb : sgn*b, cc : sgn*c,
            dd : sgn*d, ee : sgn*e, ff : sgn*f,
            eqn : aa*x^2 + bb*x*y + cc*y^2 + dd*x + ee*y + ff,
            want : %solve_elliptic_scan_path(eqn, [aa,bb,cc,dd,ee,ff], [x, y]),
            got  : %solve_elliptic_congruence([aa,bb,cc,dd,ee,ff], [x, y]),
            cnt : cnt + 1,
            if got # want then (
              ok : false,
              if cnt < 2000 then (
                print("    DIFFERENTIAL MISMATCH for ",
                      [aa,bb,cc,dd,ee,ff]),
                print("      congruence: ", got),
                print("      scan      : ", want))))),
  elapsed : elapsed_real_time() - t0,
  print("    (differential sweep: ", cnt, " equations in ", elapsed, " s)"),
  check_bool("item27: congruence matches the scan element-for-element", ok),

  /* ---- structured cases the sweep's small coefficients cannot reach ---- */
  ok : true,
  for cf in [ [1, 0, 1, 0, 0, -25],         /* square scale g = 5        */
             [1, 0, 1, 0, 0, -1105],        /* four prime factors        */
             [2, 2, 2, 0, 0, -42],          /* content cg = 2            */
             [3, 0, 3, 6, 9, -30],          /* content cg = 3, d,e != 0  */
             [1, 0, 5, 0, 0, -21],          /* class number 2, soluble   */
             [1, 0, 5, 0, 0, -3],           /* class number 2, insoluble */
             [5, 0, 1, 0, 0, -21],          /* dual ladder rung          */
             [1, 1, 1, 7, -3, -100],        /* hexagonal, d,e != 0       */
             [4, 2, 3, 0, 0, -44],
             [6, 3, 2, 1, 1, -60],
             [1, 0, 1, 0, 0, 1],            /* insoluble, n < 0          */
             [1, 0, 1, 0, 0, 0],            /* degenerate, n = 0         */
             [1, 0, 1, -4, -6, 4] ] do
    block([eqn, got, want],
      eqn : cf[1]*x^2 + cf[2]*x*y + cf[3]*y^2 + cf[4]*x + cf[5]*y + cf[6],
      want : %solve_elliptic_scan_path(eqn, cf, [x, y]),
      got  : %solve_elliptic_congruence(cf, [x, y]),
      if got # want then (
        ok : false,
        print("    STRUCTURED MISMATCH for ", cf),
        print("      congruence: ", got),
        print("      scan      : ", want))),
  check_bool("item27: congruence matches the scan on the structured cases", ok),

  /* ---- %form_norm1_seeds_definite is COMPLETE, which is the claim that
         replaces %form_coset_closure (spec §4).  The union over all congruence
         roots must be the entire PRIMITIVE solution set of the homogeneous
         equation -- imprimitive representations are the driver's g-scaling
         pass, not this function's job.  Lives here rather than in
         test_form_norm1_seeds_definite because it needs the scan. ---- */
  ok : true,
  for cnt : 1 thru 60 do block([got, want, T],
    got : [],
    for T in %form_class_roots(1, 1, 1, cnt) do
      got : append(got, %form_norm1_seeds_definite(1, 1, 1, cnt, T, -3)),
    got  : sort(listify(setify(got))),
    want : sort(sublist(%solve_elliptic_scan_path(x^2 + x*y + y^2 - cnt,
                                                  [1,1,1,0,0,-cnt], [x, y]),
                        lambda([p], gcd(p[1], p[2]) = 1))),
    if got # want then (
      ok : false,
      print("    INCOMPLETE at n = ", cnt),
      print("      got : ", got),
      print("      want: ", want))),
  check_bool("item27: seeds are complete -- union over roots = all primitive reps, n<=60",
             ok),

  /* ---- acceptance set: counts from 6*2^k, independent of both paths ---- */
  check("item27: x²+xy+y²=53599 has 96 solutions",
        length(%solve_elliptic_congruence([1,1,1,0,0,-53599], [x, y])), 96),
  check("item27: x²+xy+y²=1983163 has 192 solutions",
        length(%solve_elliptic_congruence([1,1,1,0,0,-1983163], [x, y])), 192),
  check("item27: x²+xy+y²=85276009 has 384 solutions",
        length(%solve_elliptic_congruence([1,1,1,0,0,-85276009], [x, y])), 384),

  /* k = 11.  The scan needs 1,019,708,311 steps and 18.4 s for this. */
  t0 : elapsed_real_time(),
  r : %solve_elliptic_congruence([1,1,1,0,0,-194963444966161417], [x, y]),
  elapsed : elapsed_real_time() - t0,
  check("item27: k=11 has 12288 solutions", length(r), 12288),
  print("    (k=11: ", elapsed, " s; the scan takes 18.4 s)"),
  check_bool("item27: k=11 completes in under 30 s", elapsed < 30.0),

  /* the sheared version -- same n, same solution set under y -> y+5x */
  check("item27: 31x²+11xy+y²=k11 also has 12288 solutions",
        length(%solve_elliptic_congruence([31,11,1,0,0,-194963444966161417],
                                          [x, y])), 12288),

  /* k = 12.  THE TARGET: item 27 filed this row as currently intractable --
     10,348,909,077 scan steps, ~5 minutes, with Delta_y crossing into bignum. */
  t0 : elapsed_real_time(),
  r : %solve_elliptic_congruence([1,1,1,0,0,-20081234831514625951], [x, y]),
  elapsed : elapsed_real_time() - t0,
  check("item27: k=12 has 24576 solutions", length(r), 24576),
  print("    (k=12: ", elapsed, " s; the scan is ~5 min)"),
  check_bool("item27: k=12 completes in under 60 s", elapsed < 60.0),

  /* verify the k=12 points rather than trusting the count.  `p` is a distinct
     loop variable -- `for r in r` would rebind the list it is iterating. */
  ok : true,
  for p in r do
    if p[1]^2 + p[1]*p[2] + p[2]^2 # 20081234831514625951 then ok : false,
  check_bool("item27: every k=12 point satisfies the equation", ok),

  print("")
)$
```

Register in `run_all_tests()` immediately before `test_elliptic_scan_item13(),`:

```maxima
  test_elliptic_congruence_item27(),
```

- [ ] **Step 2: Run the new test alone first**

The sweep is ~16,000 equations, so check it in isolation before the full suite:

```sh
maxima --very-quiet --batch-string='load("diophantine_solver.mac")$
load("dio_oracle.lisp")$
batchload("test_diophantine_solver.mac")$' 2>&1 | tail -5
```

If that is awkward, just run the full suite — it is the gate either way.

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E "item27|FAIL|Results:"`

Expected: every `item27` assertion PASSes. The printed sweep timing should be single-digit seconds (the scan alone covers 8,127 tuples in 0.18 s; the congruence path is slower per tuple because it factors `n`).

- [ ] **Step 3: If the sweep is slower than ~60 s, trim it — do not weaken it**

If the sweep dominates suite runtime, reduce the `f` range from `-20 thru 0` to `-12 thru 0` and re-measure. Do **not** switch the comparison to `setify` and do **not** drop the `sgn` loop; those are the two things the sweep exists to test. Record the final tuple count and timing in the commit message.

- [ ] **Step 4: Commit**

```bash
git add test_diophantine_solver.mac
git commit -F - <<'EOF'
test: differential sweep and acceptance set for the congruence solver (item 27)

Two kinds of assertion doing two different jobs.

The differential sweep is the CORRECTNESS gate: ~16,000 equations compared
element for element against the retained %solve_elliptic_scan_path, an
independent implementation.  Every tuple is run at both definiteness signs, so
stage 1a's negation is exercised on every one of them.  Comparison is `=` on two
lists, not setify -- %elliptic_sort exists precisely so that works, and
weakening it to a set comparison would stop testing the published order.

Thirteen structured cases cover what small sweep coefficients cannot reach:
square scale g=5, content cg=2 and cg=3, the class-number-2 pair (21 soluble, 3
not), the dual ladder rung, d,e != 0 with a hexagonal form, and both degenerate
n cases.

The acceptance set is the ASYMPTOTIC gate.  Its counts come from the closed form
6*2^k for squarefree n with k primes = 1 mod 3, so they are known independently
of BOTH implementations -- 96, 192, 384, 12288, 12288 sheared, 24576.  The last
row is the one item 27 filed as currently intractable (10,348,909,077 scan steps,
~5 min, Delta_y crossing into bignum), and its 24,576 points are verified
individually against the equation rather than trusted by count.

Wall-clock pins are deliberately loose -- 30 s for k=11 against a measured 0.878,
60 s for k=12 against 2.167 -- in the style of item 13's "under 2 s".  They exist
to catch an asymptotic regression, not to police the constant.

Claude-Session: https://claude.ai/code/session_01Pc6vDx7iMwbN5qEbnRRNTs
EOF
```

---

### Task 6: The third ladder rung

**Files:**
- Modify: `test_diophantine_solver.mac` — extend `test_elliptic_congruence_item27()`
- Modify: `diophantine_solver.mac` — record the finding in `%solve_elliptic_congruence`'s header

**Interfaces:**
- Consumes: everything from Tasks 1–5.
- Produces: nothing.

The spec's §5 records this as the one open gap: none of the 17 prototype cases reached the T-reduction ladder's third rung (`%form_unimodular_sub`), which fires only when `gcd(fa,n') > 1` **and** `gcd(fc,n') > 1`. Positive-definiteness is preserved by both the dual swap and any unimodular substitution, so it should carry — but that is reasoning, not measurement.

- [ ] **Step 1: Search for an input that reaches the third rung**

Write a throwaway script in the scratchpad (not the repo) that instruments the ladder:

```maxima
load("diophantine_solver.mac")$
block([hits, a, b, c, f, D, cg, fa, fc, hom, n, g, npr],
  hits : [],
  for a : 1 thru 12 do for b : -12 thru 12 do for c : 1 thru 12 do (
    D : b^2 - 4*a*c,
    if D < 0 then
      for f : -200 thru -1 do block([],
        cg : gcd(gcd(a,b),c),
        fa : a/cg, fc : c/cg,
        hom : %legendre_homogenize([a,b,c,0,0,f]),
        n : hom[1],
        if cg = 1 or integerp(n/cg) then (
          if cg > 1 then n : n/cg,
          if n > 0 then
            for g in %form_square_scales(n) do (
              npr : n/g^2,
              if gcd(fa, npr) # 1 and gcd(fc, npr) # 1 then
                hits : endcons([a,b,c,0,0,f], hits))))),
  print("third-rung hits: ", length(hits)),
  if hits # [] then print("first few: ", rest(hits, -(length(hits) - 5))))$
```

Run it. There are two possible outcomes and both are acceptable — record whichever happens.

- [ ] **Step 2a: If hits are found — pin one against the scan**

Add to `test_elliptic_congruence_item27()`, immediately before its closing `print("")`:

```maxima
  /* THE THIRD LADDER RUNG (spec §5).  This fires only when gcd(fa,n') > 1 AND
     gcd(fc,n') > 1, so %form_unimodular_sub must change basis before the
     congruence roots mean anything.  The tuple below was found by instrumenting
     the ladder; without it the rung is dead code on the elliptic path. */
  block([r, eqn, got, want],
    r : [FOUND_TUPLE_HERE],
    eqn : r[1]*x^2 + r[2]*x*y + r[3]*y^2 + r[4]*x + r[5]*y + r[6],
    want : %solve_elliptic_scan_path(eqn, r, [x, y]),
    got  : %solve_elliptic_congruence(r, [x, y]),
    check("item27: third ladder rung matches the scan", got, want)),
```

Replace `FOUND_TUPLE_HERE` with the actual six coefficients from Step 1. If the congruence path errors or mismatches there, that is a real bug in the unimodular rung's seed mapping — fix it in `%solve_elliptic_congruence` before proceeding.

- [ ] **Step 2b: If no hits are found — record that instead**

Add to `%solve_elliptic_congruence`'s header, at the end of the stage list:

```
 * THE THIRD LADDER RUNG IS UNREACHED, not untested (spec §5).  It fires only
 * when gcd(fa,n') > 1 AND gcd(fc,n') > 1.  An exhaustive search over
 * 1 <= a,c <= 12, |b| <= 12, -200 <= f <= -1 with Delta < 0 found no such
 * input, so the rung is retained for structural parity with
 * %solve_hyperbolic_legendre rather than because a definite form is known to
 * need it.  It is NOT removed: the search is a bound on what was looked for,
 * not a proof, and %form_unimodular_sub raises loudly rather than returning a
 * wrong answer if it ever does fire.
```

And add the negative result as an assertion so it cannot silently change:

```maxima
  /* The third ladder rung is unreached on this path (spec §5).  Not a proof --
     a bound on what was searched.  Pinned so that if some future change makes
     it reachable, this fails and someone looks. */
  block([reached, a, b, c, f, D, cg, fa, fc, hom, n, g, npr],
    reached : false,
    for a : 1 thru 6 do for b : -6 thru 6 do for c : 1 thru 6 do (
      D : b^2 - 4*a*c,
      if D < 0 then
        for f : -60 thru -1 do block([],
          cg : gcd(gcd(a,b),c),  fa : a/cg,  fc : c/cg,
          hom : %legendre_homogenize([a,b,c,0,0,f]),
          n : hom[1],
          if cg = 1 or integerp(n/cg) then (
            if cg > 1 then n : n/cg,
            if n > 0 then
              for g in %form_square_scales(n) do (
                npr : n/g^2,
                if gcd(fa, npr) # 1 and gcd(fc, npr) # 1 then
                  reached : true)))),
    check_bool("item27: third ladder rung stays unreached in the search box",
               not reached)),
```

- [ ] **Step 3: Run the suite**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`

Expected: no FAILs, 0 failed.

- [ ] **Step 4: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -F - <<'EOF'
test: settle the T-ladder's third rung on the elliptic path (item 27)

The design doc recorded one open gap: none of the 17 prototype cases reached
%form_unimodular_sub, which fires only when gcd(fa,n') > 1 AND gcd(fc,n') > 1.
Positive-definiteness is preserved by both the dual swap and any unimodular
substitution so the rung should carry, but that was reasoning, not measurement.

Settled by instrumenting the ladder over a search box rather than by assuming
either way, and the result is recorded as what it is -- a bound on what was
searched, not a proof.

Claude-Session: https://claude.ai/code/session_01Pc6vDx7iMwbN5qEbnRRNTs
EOF
```

Adjust that message to state which outcome actually occurred before committing.

---

### Task 7: Record the resolution in `docs/TODO.md`

**Files:**
- Modify: `docs/TODO.md:3652` — item 27

**Interfaces:**
- Consumes: the measured timings from Task 5's test output.
- Produces: nothing.

- [ ] **Step 1: Rewrite item 27's heading and add a resolution block**

Change the heading at `docs/TODO.md:3652` to:

```markdown
## 27. RESOLVED — the elliptic scan replaced by a congruence solve
```

Then insert a resolution block immediately after the heading, **above** the existing text (which stays as the filed evidence). Fill the bracketed timings from the actual test output rather than from the plan:

```markdown
**Resolved** by `%solve_elliptic_congruence`, per
[`superpowers/specs/2026-08-02-elliptic-congruence-design.md`](superpowers/specs/2026-08-02-elliptic-congruence-design.md).
The scan is retained as `%solve_elliptic_scan_path` and is now the differential
oracle for the path that replaced it, exactly as item 6 kept
`%solve_hyperbolic_old_path`.

| equation | solutions | scan | congruence |
|---|---|---|---|
| `x²+xy+y² = 194963444966161417` | 12,288 | 18.4 s | [MEASURED] |
| `x²+xy+y² = 20081234831514625951` | 24,576 | ~5 min | [MEASURED] |

Every row of the acceptance set below now passes, including the last one, which
this entry filed as intractable.

**What the item got right:** the diagnosis, the fix direction, and the projected
arithmetic. `2048 roots × 6 units = 12288` is exactly what the implementation
does.

**What it got wrong, and worth recording:** the warning that
`%form_class_roots_maxroots = 4096` would bind. It does not — the guard caps
roots *per prime power* inside `%form_class_roots_pp`'s `p | 2a` branch, while
`%form_class_roots` CRT-combines across primes uncapped, and each of the twelve
primes in the k=12 row contributes 2 roots. The constant was left alone.

**What the item did not anticipate:** the `member`-based dedup inherited from the
hyperbolic path costs 4.244 s on the 24,576-point row and removes nothing —
twice the entire solve. It is hashed here. **The hyperbolic path still has the
`O(n²)` version and should get the same treatment; that is a separate item.**

**Also settled:** no `%form_coset_closure` analogue is needed. Item 9 exists
because the PQa scan leaves the seed set partial before the integrality gate;
the definite enumeration is complete, so there are no cosets to close.
```

- [ ] **Step 2: File the hyperbolic dedup follow-up**

Append a new item at the end of `docs/TODO.md`, numbered one above the current highest:

```markdown
## 28. `%solve_hyperbolic_legendre`'s dedup is `O(n²)`

**Where:** `%solve_hyperbolic_legendre` (`diophantine_solver.mac`), the
`for pt in raw do ... if not member(cn, uniq)` canonicalise-and-dedup loop.

Item 27 measured the same pattern on the elliptic path: `member` against a
growing list costs 4.244 s on 24,576 points and removed nothing. The elliptic
path now uses a hashed array following `%pqa_periods`' precedent, including the
load-bearing `local(seen)`.

The hyperbolic path still has the list version. It has not been measured as a
bottleneck — hyperbolic class counts are small, so this may well be
theoretical — so **measure before changing it**. The fix is mechanical if the
measurement justifies it; item 27 deliberately did not smuggle it in.

Note one difference that makes this less than a copy-paste: the hyperbolic dedup
keys on `%canonical_seed(pt, Pm, sh)`, not on the raw point, so the hash key is
the canonicalised seed and the canonicalisation cost stays per-point either way.
```

- [ ] **Step 3: Run the suite one final time**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -5`

Expected: `Results: <n> passed, 0 failed` with `<n>` well above the 859 baseline.

- [ ] **Step 4: Commit**

```bash
git add docs/TODO.md
git commit -F - <<'EOF'
docs: item 27 resolved -- the elliptic scan replaced, and what the entry got wrong

Records the resolution above the original filing, which stays as the evidence.

What the item got right: the diagnosis, the fix direction, and the projected
arithmetic -- 2048 roots x 6 units = 12288 is exactly what the implementation
does.  Both large acceptance rows now pass, including the one filed as
intractable.

What it got wrong: the warning that %form_class_roots_maxroots = 4096 would
bind.  It does not.  The guard caps roots per PRIME POWER inside
%form_class_roots_pp's p | 2a branch, while %form_class_roots CRT-combines
across primes uncapped and each of the twelve primes contributes 2 roots.  The
constant was left alone.  Recorded because the flag looked convincing.

What it did not anticipate: the member-based dedup inherited from the hyperbolic
path costs 4.244 s on the 24,576-point row and removes nothing.  Hashed here,
and filed as item 28 for the hyperbolic path rather than smuggled in -- with the
honest caveat that it has NOT been measured as a bottleneck there, since
hyperbolic class counts are small, so item 28 says measure first.

Also settled: no %form_coset_closure analogue is needed, because item 9 exists
to repair a PARTIAL seed set and the definite enumeration is complete.

Claude-Session: https://claude.ai/code/session_01Pc6vDx7iMwbN5qEbnRRNTs
EOF
```

---

## Final Verification

- [ ] Run the full suite one more time and read the `Results:` line, not the exit code:

```sh
maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -5
```

Expected: `Results: <n> passed, 0 failed`, `<n> > 859`. A run that dies mid-way prints **no** `Results:` line — that is a failure.

- [ ] Confirm the branch is clean and review the whole diff:

```sh
git status
git diff master...item27-elliptic-congruence --stat
```

- [ ] Merge to `master` with a merge commit summarising the branch, following the repo's convention (see `git log` for `Merge branch item13-5-elliptic-scan`). Use `superpowers:finishing-a-development-branch` for this step.
