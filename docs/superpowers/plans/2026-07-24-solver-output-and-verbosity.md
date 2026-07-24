# Clean Solution Output + Verbosity Control Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make `solve_diophantine` silent by default, return a clean directly-usable description of the solution set by default, and keep the detailed struct available via `solve_diophantine(eqn, true)`.

**Architecture:** The existing `solve_diophantine` body is renamed to internal `%solve_diophantine_full` (detailed struct, every trace print gated by a new global `diophantine_verbose`). A new pure transformer `solution_set(result)` converts the detailed struct into the clean form. A thin `solve_diophantine(eqn, [opt])` wrapper returns `solution_set(full)` by default or the full struct when passed `true`. `print_solutions` learns to accept either shape.

**Tech Stack:** Maxima (`.mac`). Single library file `diophantine_solver.mac`, single test file `test_diophantine_solver.mac` run via `maxima --batch-standard-input < test_diophantine_solver.mac`.

## Global Constraints

- **No solving-math changes.** Classification, Pell/LMM, elliptic bounds, parabolic branches stay exactly as they are. This change only reshapes output and gates printing.
- **Maxima idioms (established in this codebase):** use `mod`, never `rem`; read assoc-lists with `assoc(key, list)`, never `list[key]`; equations have `op(eqn) = "="`, split with `lhs`/`rhs`; `display2d:false` is set at the top of both files.
- **Assoc-key hazard:** never bind a local variable to the same bare symbol used as a key in a returned `[key = value, ...]` literal — Maxima evaluates the LHS symbol too, collapsing `key = key` into `value = value` and silently breaking `assoc` lookups. Keep locals distinct from keys (the file already uses `obstr`/`sols` for this reason).
- **Clean output shapes** (`solution_set` returns exactly one):
  - No solutions → `[]`
  - Finite → `[ [v1=a1, v2=b1], [v1=a2, v2=b2], ... ]` (integer RHS)
  - Infinite parametric (linear/parabolic) → same list-of-`[v1=…,v2=…]` shape, RHS contains parameter symbol(s) `t` (and `s`)
  - Infinite recurrence (hyperbolic) → `[ recurrence = [v1[n+1]=…, v2[n+1]=…], seeds = [ [v1=a,v2=b], ... ] ]`
- **Parameter symbols:** parametric uses `t` (then `s`); recurrence index is `n` with subscripted real var names via `subvar(v1, n)` → `v1[n]`. Guard against a detected variable literally named `t`/`s`/`n` (fall back to `t1`/`gensym`).
- **Zero shift:** in the recurrence form omit `+K`/`+L` terms when `K=0`/`L=0` (resolved sub-choice 3).
- **`details` argument:** positional boolean only — `solve_diophantine(eqn, true)` (resolved sub-choice 2). No keyword form.
- **Commits:** no `Co-Authored-By` trailers (repo/user convention).
- **Baseline:** `maxima --batch-standard-input < test_diophantine_solver.mac 2>&1 | grep Results:` currently reports `212 passed, 0 failed`. It must stay green after every task.

## Struct shapes this plan depends on (read before Task 2)

`%solve_diophantine_full` returns an assoc-list. Fields relevant to `solution_set`:

- Every result: `type` (string), `soluble` (bool), and — added in Task 1 — `variables` (`[v1, v2]`, the detected variable symbols).
- Obstruction / no-solution: `soluble = false`.
- `elliptic`, `xy-only`, hyperbolic-finite: `solutions` = list of integer pairs `[a, b]`; `infinite_p = false` (hyperbolic).
- `linear`: `solution_form` = `sol_result[2]`, one of:
  - `[all, "…"]` (whole plane)
  - `[fixed_v1, val]` (v1 fixed at `val`, v2 free)
  - `[fixed_v2, val]` (v2 fixed at `val`, v1 free)
  - `[parametric, xstep, ystep, x0, y0]` → `v1 = x0 + xstep*t`, `v2 = y0 + ystep*t`
- `parabolic`: `solution_form` = list of branches, each one of:
  - `[all]` (whole plane; appears only as the sole branch)
  - `[param, [xA,xB,xC], [yA,yB,yC]]` → `v1 = xA*t^2 + xB*t + xC`, `v2 = yA*t^2 + yB*t + yC`
- hyperbolic-infinite: `solution_data` (an assoc-list) with `classes` = list of per-class assoc-lists, each `[seed = [a,b], recurrence_matrix = [[P,Q],[R,S]], shift = [K,L]]`. **All classes share the same matrix and shift**; multiplicity lives only in `seed`.

**Out of scope (documented pre-existing limitation):** the rare `xy-only` degenerate `M = d*e − b*f = 0` case, where `_solve_xy_only` returns marker entries like `[fixed_v1 = val, "v2 is any integer"]` instead of integer pairs. No existing test exercises it and the spec lists `xy-only` strictly under the finite shape. The finite handler guards with `integerp` so it never emits garbage for this case; handling it as a parametric family is a separate future follow-up.

---

### Task 1: Verbosity flag + rename body to `%solve_diophantine_full`

Introduce the `diophantine_verbose` global (default `false`), gate every trace print, rename the current `solve_diophantine` body to `%solve_diophantine_full`, add a `variables = vars` field to every result branch, and keep a temporary passthrough `solve_diophantine(eqn) := %solve_diophantine_full(eqn)` so the suite stays green.

**Files:**
- Modify: `diophantine_solver.mac:14` (add global after `display2d:false$`)
- Modify: `diophantine_solver.mac:1131-1316` (rename function, gate prints, add `variables` field, add passthrough)
- Test: `test_diophantine_solver.mac` (new `test_verbosity()` function + register in `run_all_tests`)

**Interfaces:**
- Consumes: nothing new.
- Produces:
  - global `diophantine_verbose` (bool, default `false`)
  - `%solve_diophantine_full(eqn)` → detailed assoc-list struct, now including `variables = [v1, v2]`; prints only when `diophantine_verbose = true`
  - `solve_diophantine(eqn)` → temporary passthrough returning the full struct (replaced in Task 5)

- [ ] **Step 1: Write the failing test**

Add to `test_diophantine_solver.mac` (before `run_all_tests`):

```maxima
test_verbosity() := block([rf, rt, saved],
  print("--- Verbosity flag ---"),
  /* default is silent */
  check("diophantine_verbose defaults false", diophantine_verbose, false),
  saved : diophantine_verbose,
  /* return value is unaffected by the flag */
  diophantine_verbose : false,
  rf : %solve_diophantine_full(x^2 + y^2 - 25),
  diophantine_verbose : true,
  rt : %solve_diophantine_full(x^2 + y^2 - 25),
  diophantine_verbose : saved,
  check("full struct unaffected by verbose flag", rf, rt),
  /* new variables field is present */
  check("full struct carries variables", assoc(variables, rf), [x, y]),
  print("")
)$
```

Register it in `run_all_tests()` immediately after `test_utilities(),`:

```maxima
  test_verbosity(),
```

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --batch-standard-input < test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`
Expected: FAIL — `%solve_diophantine_full` is not defined yet (and `diophantine_verbose` unbound / `variables` field absent).

- [ ] **Step 3: Add the global flag**

In `diophantine_solver.mac`, immediately after `display2d : false$` (line 14) add:

```maxima
/* Global verbosity switch. When false (default) solve_diophantine and
 * %solve_diophantine_full emit no trace; set true to see the step-by-step
 * classification/solve trace. print_solutions is a separate explicit
 * pretty-printer and is NOT gated by this flag. */
diophantine_verbose : false $
```

- [ ] **Step 4: Rename the function and gate its prints**

In `diophantine_solver.mac`, rename the definition header at line 1131 from `solve_diophantine(eqn) := block([` to `%solve_diophantine_full(eqn) := block([`.

Then gate **every** `print(...)` inside that body (lines ~1141-1313). Each bare `print(...)` statement becomes `if diophantine_verbose then print(...)`. This includes the multi-print sequences — wrap each `print(...)` individually (they are already comma-separated statements in the block, so each becomes its own guarded statement). For the loop prints (e.g. `for sol in sols do print("  ", sol)`) gate the whole loop:

```maxima
if diophantine_verbose then for sol in sols do print("  ", sol),
```

and for the elliptic first-10 block, gate the whole `if length(sols) <= 20 then (...) else (...)` print block:

```maxima
if diophantine_verbose then (
  if length(sols) <= 20 then (
    print("Solutions:"),
    for sol in sols do print("  (", sol[1], ", ", sol[2], ")")
  ) else (
    print("First 10 solutions:"),
    for i : 1 thru 10 do print("  (", sols[i][1], ", ", sols[i][2], ")"),
    print("  ... and ", length(sols) - 10, " more")
  )
),
```

Leave the elliptic solution-verification loop (the `WARNING` print at ~1230-1234) gated too:

```maxima
for sol in sols do block([check_sol],
  check_sol : is(ratsimp(subst([vars[1]=sol[1], vars[2]=sol[2]], eqn)) = 0),
  if check_sol # true and diophantine_verbose then
    print("  WARNING: solution (", sol[1], ",", sol[2], ") did not verify!")
),
```

- [ ] **Step 5: Add the `variables` field to every result branch**

In each `result : [ ... ]` / `return([ ... ])` assoc-list inside `%solve_diophantine_full` (the obstruction early-return at ~1175, and the `linear`/`xy-only`/`elliptic`/`parabolic`/`hyperbolic-infinite`/`hyperbolic-finite` branches), add a `variables = vars,` entry. Place it right after the `coefficients = coeffs,` line in each. Example for the obstruction return:

```maxima
    return([
      equation = eqn,
      coefficients = coeffs,
      variables = vars,
      type = type_str,
      discriminant = D,
      soluble = false,
      obstruction = obstr,
      solutions = [],
      solution_count = 0,
      method = "local_obstruction"
    ])
```

Note: the obstruction return happens before `vars` is used elsewhere — `vars` is already bound at line 1151 (`vars : classified[4]`) which runs before the solubility test, so it is available. Verify that ordering holds when editing.

- [ ] **Step 6: Add the temporary passthrough wrapper**

Immediately after the closing `)$` of `%solve_diophantine_full` (was line 1316), add:

```maxima
/* Temporary passthrough — replaced by the details-aware wrapper in a later
 * task. Keeps the public name working while solution_set is built. */
solve_diophantine(eqn) := %solve_diophantine_full(eqn) $
```

- [ ] **Step 7: Run the full suite to verify green**

Run: `maxima --batch-standard-input < test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`
Expected: `Results: 215 passed, 0 failed` (212 existing + 3 new `test_verbosity` checks), no FAIL lines.

- [ ] **Step 8: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: diophantine_verbose flag + rename solver body to %solve_diophantine_full"
```

---

### Task 2: `solution_set` — empty and finite point shapes

Create the public transformer `solution_set(result)` handling the two simplest shapes: no solutions → `[]`, and finite integer-point sets (`elliptic`, `xy-only`, hyperbolic-finite) → list of `[v1=a, v2=b]`. Later tasks add the parametric and recurrence clauses.

**Files:**
- Modify: `diophantine_solver.mac` (add `solution_set` after `%solve_diophantine_full`/passthrough, before `print_solutions`)
- Test: `test_diophantine_solver.mac` (new `test_solution_set()` function + register)

**Interfaces:**
- Consumes: detailed struct from `%solve_diophantine_full` (`soluble`, `type`, `variables`, `solutions`, `infinite_p`).
- Produces: `solution_set(result)` → clean form. In this task it returns `[]` for any non-finite soluble type (placeholder fall-through, filled in Tasks 3–4).

- [ ] **Step 1: Write the failing test**

Add to `test_diophantine_solver.mac`:

```maxima
test_solution_set() := block([r, cs, s, ok],
  print("--- solution_set: empty + finite ---"),

  /* empty: local obstruction 3x^2 - 17y^2 - 19 */
  r  : %solve_diophantine_full(3*x^2 - 17*y^2 - 19),
  check("solution_set empty -> []", solution_set(r), []),

  /* finite elliptic: x^2 + y^2 - 25 -> 12 points */
  r  : %solve_diophantine_full(x^2 + y^2 - 25),
  cs : solution_set(r),
  check("solution_set circle: 12 points", length(cs), 12),
  /* every entry is [x = a, y = b] with integer a,b satisfying the equation */
  ok : true,
  for s in cs do
    if not (lhs(s[1]) = x and lhs(s[2]) = y
            and integerp(rhs(s[1])) and integerp(rhs(s[2]))
            and rhs(s[1])^2 + rhs(s[2])^2 = 25) then ok : false,
  check_bool("solution_set circle: all points valid", ok),

  /* finite hyperbolic (perfect-square disc): x^2 - y^2 - 3 -> 4 points */
  r  : %solve_diophantine_full(x^2 - y^2 - 3),
  cs : solution_set(r),
  check("solution_set x^2-y^2-3: 4 points", length(cs), 4),
  ok : true,
  for s in cs do
    if not (integerp(rhs(s[1])) and integerp(rhs(s[2]))
            and rhs(s[1])^2 - rhs(s[2])^2 - 3 = 0) then ok : false,
  check_bool("solution_set x^2-y^2-3: all valid", ok),

  print("")
)$
```

Register in `run_all_tests()` after `test_verbosity(),`:

```maxima
  test_solution_set(),
```

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --batch-standard-input < test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`
Expected: FAIL — `solution_set` not defined.

- [ ] **Step 3: Write the minimal implementation**

Add to `diophantine_solver.mac`, immediately before `print_solutions` (was line 1318):

```maxima
/* Public transformer: detailed struct (from %solve_diophantine_full) -> the
 * clean solution-set form. Returns exactly one of:
 *   []                                        (no solutions)
 *   [[v1=a,v2=b], ...]                         (finite points, integer RHS)
 *   [[v1=f(t),v2=g(t)], ...]                   (infinite parametric family)
 *   [recurrence=[...], seeds=[[v1=a,v2=b],...]] (infinite recurrence)
 * See the plan / spec for the shape contract. Later clauses (parametric,
 * recurrence) are added in subsequent tasks. */
solution_set(result) := block([type_str, vs, v1, v2, sols, pts, s],
  if assoc(soluble, result) = false then return([]),
  vs : assoc(variables, result),
  v1 : vs[1], v2 : vs[2],
  type_str : assoc(type, result),

  /* Finite integer-point sets: elliptic, xy-only, hyperbolic-finite. */
  if type_str = "elliptic" or type_str = "xy-only"
     or (type_str = "hyperbolic" and assoc(infinite_p, result) = false) then (
    sols : assoc(solutions, result),
    pts : [],
    for s in sols do
      if listp(s) and length(s) = 2 and integerp(s[1]) and integerp(s[2]) then
        pts : endcons([v1 = s[1], v2 = s[2]], pts),
    return(pts)
  ),

  /* Parametric (linear/parabolic) and recurrence (hyperbolic-infinite)
   * clauses are added in later tasks; until then fall through to []. */
  []
)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --batch-standard-input < test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`
Expected: `Results: 220 passed, 0 failed` (215 + 5 new checks), no FAIL.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: solution_set clean transformer — empty and finite point shapes"
```

---

### Task 3: `solution_set` — parametric families (linear + parabolic)

Add the `linear` and `parabolic` clauses producing infinite parametric families in free parameter `t` (and `s` for whole-plane). Add a small helper `%free_param` that avoids colliding with a detected variable name.

**Files:**
- Modify: `diophantine_solver.mac` (add `%free_param` helper; add linear/parabolic clauses inside `solution_set`)
- Test: `test_diophantine_solver.mac` (extend `test_solution_set()` with parametric cases)

**Interfaces:**
- Consumes: `solution_form` payloads (linear tags `all`/`fixed_v1`/`fixed_v2`/`parametric`; parabolic branches `[all]` / `[param, [xA,xB,xC], [yA,yB,yC]]`).
- Produces: `%free_param(avoid_list, want_symbol)` → a symbol not in `avoid_list`; `solution_set` now returns list-of-`[v1=…,v2=…]` with parameter-bearing RHS for linear/parabolic.

- [ ] **Step 1: Write the failing test**

Extend `test_solution_set()` — insert before its final `print("")`:

```maxima
  /* parametric linear: 6x + 9y + 3 = 0 -> one [x = .., y = ..] in a parameter */
  r  : %solve_diophantine_full(6*x + 9*y + 3),
  cs : solution_set(r),
  check("solution_set linear: single family", length(cs), 1),
  block([fam, px, py, tt, k, valid],
    fam : cs[1],
    px : rhs(fam[1]), py : rhs(fam[2]),
    /* RHS must actually depend on a free parameter (not a bare integer) */
    check_bool("solution_set linear: x depends on parameter", not integerp(px)),
    tt : first(listofvars([px, py])),
    valid : true,
    for k : -3 thru 3 do
      if 6*subst(tt=k, px) + 9*subst(tt=k, py) + 3 # 0 then valid : false,
    check_bool("solution_set linear: samples satisfy equation", valid)
  ),

  /* parametric parabolic: (x-2y)^2 = 9  (x^2 -4xy +4y^2 -9) */
  r  : %solve_diophantine_full(x^2 - 4*x*y + 4*y^2 - 9),
  cs : solution_set(r),
  check_bool("solution_set parabolic: at least one family", is(length(cs) >= 1)),
  block([fam, px, py, tt, k, valid],
    valid : true,
    for fam in cs do (
      px : rhs(fam[1]), py : rhs(fam[2]),
      tt : first(listofvars([px, py])),
      if tt # false then
        for k : -3 thru 3 do
          if ratsimp(subst(tt=k, px)^2 - 4*subst(tt=k, px)*subst(tt=k, py)
                     + 4*subst(tt=k, py)^2 - 9) # 0 then valid : false
    ),
    check_bool("solution_set parabolic: samples satisfy equation", valid)
  ),
```

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --batch-standard-input < test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`
Expected: FAIL — linear/parabolic currently fall through to `[]`, so `length(cs) = 1`/`>=1` assertions fail.

- [ ] **Step 3: Add the `%free_param` helper**

In `diophantine_solver.mac`, immediately before `solution_set`, add:

```maxima
/* Pick a parameter/index symbol that does not collide with a solution
 * variable. Prefer `want`; if it is one of the detected variables (or an
 * already-chosen symbol) in `avoid`, fall back to want1, want2, else a
 * gensym. */
%free_param(avoid, want) := block([cands, c],
  cands : [want, concat(want, 1), concat(want, 2)],
  for c in cands do if not member(c, avoid) then return(c),
  gensym()
)$
```

- [ ] **Step 4: Add the linear and parabolic clauses**

In `solution_set`, replace the trailing fall-through:

```maxima
  /* Parametric (linear/parabolic) and recurrence (hyperbolic-infinite)
   * clauses are added in later tasks; until then fall through to []. */
  []
```

with the linear and parabolic handling (recurrence still falls through to `[]` until Task 4):

```maxima
  if type_str = "linear" then block([form, tt, ss],
    form : assoc(solution_form, result),
    tt : %free_param([v1, v2], 't),
    if form[1] = all then (
      ss : %free_param([v1, v2, tt], 's),
      return([[v1 = tt, v2 = ss]])
    ),
    if form[1] = fixed_v1 then return([[v1 = form[2], v2 = tt]]),
    if form[1] = fixed_v2 then return([[v1 = tt, v2 = form[2]]]),
    if form[1] = parametric then
      /* form = [parametric, xstep, ystep, x0, y0] */
      return([[v1 = form[4] + form[2]*tt, v2 = form[5] + form[3]*tt]]),
    return([])
  ),

  if type_str = "parabolic" then block([form, tt, ss, res, br],
    form : assoc(solution_form, result),
    tt : %free_param([v1, v2], 't),
    res : [],
    for br in form do (
      if br[1] = all then (
        ss : %free_param([v1, v2, tt], 's),
        res : endcons([v1 = tt, v2 = ss], res)
      ) else
        /* br = [param, [xA,xB,xC], [yA,yB,yC]] : v = A*t^2 + B*t + C */
        res : endcons(
          [v1 = br[2][1]*tt^2 + br[2][2]*tt + br[2][3],
           v2 = br[3][1]*tt^2 + br[3][2]*tt + br[3][3]],
          res)
    ),
    return(res)
  ),

  /* hyperbolic-infinite recurrence clause added in the next task */
  []
```

- [ ] **Step 5: Run test to verify it passes**

Run: `maxima --batch-standard-input < test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`
Expected: `Results: 225 passed, 0 failed` (220 + 5 new checks), no FAIL.

- [ ] **Step 6: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: solution_set parametric families (linear + parabolic)"
```

---

### Task 4: `solution_set` — hyperbolic recurrence family

Add the hyperbolic-infinite clause: one shared recurrence (from the first class's matrix + shift, with zero shift terms omitted) plus the list of seeds.

**Files:**
- Modify: `diophantine_solver.mac` (replace the trailing recurrence fall-through in `solution_set`)
- Test: `test_diophantine_solver.mac` (extend `test_solution_set()` with a Pell recurrence case)

**Interfaces:**
- Consumes: `solution_data` → `classes`, each `[seed=[a,b], recurrence_matrix=[[P,Q],[R,S]], shift=[K,L]]`.
- Produces: `solution_set` now returns `[recurrence = [v1[n+1]=…, v2[n+1]=…], seeds = [[v1=a,v2=b],…]]` for hyperbolic-infinite.

- [ ] **Step 1: Write the failing test**

Extend `test_solution_set()` — insert before its final `print("")`:

```maxima
  /* recurrence hyperbolic: x^2 - 2y^2 - 1 (classic Pell, homogeneous) */
  r  : %solve_diophantine_full(x^2 - 2*y^2 - 1),
  cs : solution_set(r),
  check_bool("solution_set Pell: has recurrence", listp(assoc(recurrence, cs))),
  check_bool("solution_set Pell: has seeds", listp(assoc(seeds, cs))),
  block([rec, sd, k, xr, yr, s0, x0, y0, x1, y1],
    rec : assoc(recurrence, cs),
    sd  : assoc(seeds, cs),
    /* homogeneous: shift is zero, so recurrence RHS has no constant term */
    xr : rhs(rec[1]), yr : rhs(rec[2]),
    check("solution_set Pell: zero shift omitted (x)",
          subst([subvar(x, n) = 0, subvar(y, n) = 0], xr), 0),
    check("solution_set Pell: zero shift omitted (y)",
          subst([subvar(x, n) = 0, subvar(y, n) = 0], yr), 0),
    /* each seed satisfies the equation, and its forward image does too */
    check_bool("solution_set Pell: has >=1 seed", is(length(sd) >= 1)),
    s0 : sd[1], x0 : rhs(s0[1]), y0 : rhs(s0[2]),
    check("solution_set Pell: seed valid", x0^2 - 2*y0^2 - 1, 0),
    x1 : subst([subvar(x, n) = x0, subvar(y, n) = y0], xr),
    y1 : subst([subvar(x, n) = x0, subvar(y, n) = y0], yr),
    check("solution_set Pell: forward image valid", ratsimp(x1^2 - 2*y1^2 - 1), 0)
  ),
```

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --batch-standard-input < test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`
Expected: FAIL — hyperbolic-infinite still falls through to `[]`, so `assoc(recurrence, cs)` is `false`.

- [ ] **Step 3: Write the recurrence clause**

In `solution_set`, replace the final fall-through:

```maxima
  /* hyperbolic-infinite recurrence clause added in the next task */
  []
```

with:

```maxima
  if type_str = "hyperbolic" and assoc(infinite_p, result) = true then
    block([sdata, classes, c0, mat, sh, pp, qq, rr, sss, kk, ll,
           idx, xn, yn, xn1, yn1, rx, ry, seedlist, cl, sd],
      sdata : assoc(solution_data, result),
      classes : assoc(classes, sdata),
      c0  : classes[1],
      mat : assoc(recurrence_matrix, c0),
      sh  : assoc(shift, c0),
      pp : mat[1][1], qq : mat[1][2], rr : mat[2][1], sss : mat[2][2],
      kk : sh[1], ll : sh[2],
      idx : %free_param([v1, v2], 'n),
      xn  : subvar(v1, idx),   yn  : subvar(v2, idx),
      xn1 : subvar(v1, idx+1), yn1 : subvar(v2, idx+1),
      rx : pp*xn + qq*yn,  if kk # 0 then rx : rx + kk,
      ry : rr*xn + sss*yn, if ll # 0 then ry : ry + ll,
      seedlist : [],
      for cl in classes do (
        sd : assoc(seed, cl),
        seedlist : endcons([v1 = sd[1], v2 = sd[2]], seedlist)
      ),
      return([recurrence = [xn1 = rx, yn1 = ry], seeds = seedlist])
    ),

  /* nothing matched */
  []
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --batch-standard-input < test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`
Expected: `Results: 232 passed, 0 failed` (225 + 7 new checks), no FAIL.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: solution_set hyperbolic recurrence family (shared recurrence + seeds)"
```

---

### Task 5: `details`-aware wrapper + `print_solutions` dual-shape + migrate existing tests

Replace the temporary passthrough with the real `solve_diophantine(eqn, [opt])` wrapper (clean by default, struct on `true`), teach `print_solutions` to accept either the clean output or the detailed struct, and migrate the existing struct-asserting integration tests to `details=true` so they stay green. These must land together — the default-return change breaks the struct assertions otherwise.

**Files:**
- Modify: `diophantine_solver.mac` (replace passthrough with `[opt]` wrapper; update `print_solutions`; update the public-API doc comment)
- Modify: `test_diophantine_solver.mac:592-736` (`test_solve_diophantine`, `test_full_integration`, `test_equation_input`)

**Interfaces:**
- Consumes: `%solve_diophantine_full`, `solution_set` (Tasks 1–4).
- Produces:
  - `solve_diophantine(eqn)` → clean output (default)
  - `solve_diophantine(eqn, true)` → full detailed struct
  - `print_solutions(result)` accepts clean output **or** detailed struct

- [ ] **Step 1: Migrate the struct-asserting tests to `details=true`**

In `test_diophantine_solver.mac`, in the three functions `test_solve_diophantine` (592), `test_full_integration` (625), and `test_equation_input` (700), change **every** call that binds a result later read with `assoc(...)` from `solve_diophantine(EXPR)` to `solve_diophantine(EXPR, true)`. Concretely, each of these calls gains a `, true` second argument:

- `test_solve_diophantine`: the 5 calls at lines 596, 605, 610, 615, 620.
- `test_full_integration`: the 11 calls at lines 629, 634, 638, 645, 649, 659, 663, 667, 671, 679, 685.
- `test_equation_input`: the 2 `solve_diophantine` calls at lines 721 and 727 (leave the `classify_form`/`test_solubility` calls untouched).

Example (line 596):

```maxima
  result : solve_diophantine(x^2 - 2*y^2 - 1, true),
```

- [ ] **Step 2: Run the suite to confirm the migration is needed and correct in isolation**

At this point the wrapper is still the Task-1 passthrough `solve_diophantine(eqn)` (single-arg). Calling it with a second arg errors, so:

Run: `maxima --batch-standard-input < test_diophantine_solver.mac 2>&1 | grep -E "FAIL|error|Results:" | head`
Expected: FAIL/error — `solve_diophantine` does not yet accept a second argument. (This confirms the tests now require the new wrapper.)

- [ ] **Step 3: Replace the passthrough with the details-aware wrapper**

In `diophantine_solver.mac`, replace the temporary passthrough:

```maxima
/* Temporary passthrough — replaced by the details-aware wrapper in a later
 * task. Keeps the public name working while solution_set is built. */
solve_diophantine(eqn) := %solve_diophantine_full(eqn) $
```

with:

```maxima
/* Public entry point.
 *   solve_diophantine(eqn)        -> clean solution-set form (see solution_set)
 *   solve_diophantine(eqn, true)  -> full detailed struct (%solve_diophantine_full)
 * Accepts equation form A = B (normalized inside %solve_diophantine_full).
 * Printing is controlled globally by diophantine_verbose (default false). */
solve_diophantine(eqn, [opt]) := block([full, details],
  details : (length(opt) >= 1 and opt[1] = true),
  full : %solve_diophantine_full(eqn),
  if details then full else solution_set(full)
)$
```

- [ ] **Step 4: Update `print_solutions` to accept either shape**

Replace the head of `print_solutions` so it detects the clean shapes before falling back to the existing detailed-struct logic. Change:

```maxima
print_solutions(result) := block([type_str, sols],
  type_str : assoc(type, result),
```

to:

```maxima
print_solutions(result) := block([type_str, sols, fam],
  /* Accept the clean solution_set output as well as the detailed struct. */
  if result = [] then (
    print("No integer solutions"),
    return(true)
  ),
  if assoc(recurrence, result) # false then (
    print("Infinite solutions via recurrence relations:"),
    print("  ", assoc(recurrence, result)[1]),
    print("  ", assoc(recurrence, result)[2]),
    print("Seeds:"),
    for fam in assoc(seeds, result) do print("  ", fam),
    return(true)
  ),
  if listp(first(result)) then (
    /* clean list of point / parametric equations: first entry is itself
     * a [v1=.., v2=..] list (a detailed struct's first entry is the
     * `equation = ...` equation, for which listp is false). */
    print("Solution set:"),
    for fam in result do print("  ", fam),
    return(true)
  ),
  /* Detailed struct path (unchanged below). */
  type_str : assoc(type, result),
```

The rest of `print_solutions` (from `if assoc(soluble, result) = false then ...` onward) stays exactly as-is.

- [ ] **Step 5: Update the public-API doc comment**

In `diophantine_solver.mac`, update the header comment block (lines 5-8) to reflect the new API:

```maxima
 * Public API:
 *   solve_diophantine(eqn)        — clean solution-set form (default)
 *   solve_diophantine(eqn, true)  — full detailed struct
 *   solution_set(result)          — detailed struct -> clean form
 *   classify_form(eqn)            — classification without solving
 *   test_solubility(eqn)          — local solubility test only
 *   print_solutions(result)       — pretty-print either shape
 *   diophantine_verbose           — global trace switch (default false)
```

- [ ] **Step 6: Run the full suite to verify green**

Run: `maxima --batch-standard-input < test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`
Expected: `Results: 232 passed, 0 failed`, no FAIL. (Same count as end of Task 4 — this task migrates existing tests rather than adding checks.)

- [ ] **Step 7: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: solve_diophantine clean default + details=true; print_solutions dual-shape"
```

---

### Task 6: Clean-output integration tests + the anchor case

Add end-to-end tests through the public `solve_diophantine` clean default, plus the anchor regression case that guards the "single shared recurrence" property.

**Files:**
- Test: `test_diophantine_solver.mac` (new `test_clean_output()` and `test_anchor_case()` + register both)

**Interfaces:**
- Consumes: public `solve_diophantine(eqn)` (clean) and `solve_diophantine(eqn, true)` (struct).
- Produces: no new production code — verification only.

- [ ] **Step 1: Write the clean-output integration test**

Add to `test_diophantine_solver.mac`:

```maxima
test_clean_output() := block([e, r, s, ok],
  print("--- Clean default output (public solve_diophantine) ---"),

  /* empty by default */
  check("clean: obstruction -> []", solve_diophantine(3*x^2 - 17*y^2 - 19), []),

  /* finite by default */
  r : solve_diophantine(x^2 + y^2 - 25),
  check("clean: circle 12 points", length(r), 12),
  ok : true,
  for s in r do
    if not (integerp(rhs(s[1])) and integerp(rhs(s[2]))
            and rhs(s[1])^2 + rhs(s[2])^2 = 25) then ok : false,
  check_bool("clean: circle points valid", ok),

  /* parametric linear by default */
  r : solve_diophantine(6*x + 9*y + 3),
  check("clean: linear single family", length(r), 1),

  /* recurrence hyperbolic by default */
  r : solve_diophantine(x^2 - 2*y^2 - 1),
  check_bool("clean: Pell recurrence present", listp(assoc(recurrence, r))),
  check_bool("clean: Pell seeds present", listp(assoc(seeds, r))),

  /* details=true still returns the detailed struct */
  r : solve_diophantine(x^2 + y^2 - 25, true),
  check("clean: details=true is struct", assoc(type, r), "elliptic"),
  check("clean: details=true solution_count", assoc(solution_count, r), 12),

  print("")
)$
```

Register in `run_all_tests()` after `test_equation_input(),`:

```maxima
  test_clean_output(),
```

- [ ] **Step 2: Run to verify it passes (production code already supports it)**

Run: `maxima --batch-standard-input < test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`
Expected: `Results: 240 passed, 0 failed` (232 + 8 new checks), no FAIL. If any FAIL, fix the test to match the actual clean shape (do not change production code — Tasks 1–5 define the contract).

- [ ] **Step 3: Write the anchor-case test**

Add to `test_diophantine_solver.mac`:

```maxima
/* Anchor regression: -3x^2 + xy + y^2 + 2x - y + 1 = 0 (hyperbolic, D=13,
 * infinite). Property under guard: exactly 6 classes ALL sharing ONE
 * recurrence (one matrix, one shift); multiplicity is entirely in the seeds. */
test_anchor_case() := block([F, r, sdata, classes, mats, shifts, cs, sd,
                             rec, xr, yr, ok, a, b, x1, y1],
  print("--- Anchor case: single shared recurrence ---"),
  F(xa, ya) := -3*xa^2 + xa*ya + ya^2 + 2*xa - ya + 1,

  /* details=true: 6 classes, one distinct matrix, one distinct shift */
  r : solve_diophantine(-3*x^2 + x*y + y^2 + 2*x - y + 1, true),
  check("anchor: hyperbolic", assoc(type, r), "hyperbolic"),
  check("anchor: infinite", assoc(infinite_p, r), true),
  sdata : assoc(solution_data, r),
  classes : assoc(classes, sdata),
  check("anchor: 6 classes", length(classes), 6),
  mats   : makelist(assoc(recurrence_matrix, cl), cl, classes),
  shifts : makelist(assoc(shift, cl), cl, classes),
  check("anchor: one distinct matrix", length(setify(mats)), 1),
  check("anchor: one distinct shift",  length(setify(shifts)), 1),

  /* clean output: recurrence + 6 seeds */
  cs : solve_diophantine(-3*x^2 + x*y + y^2 + 2*x - y + 1),
  check_bool("anchor: clean has recurrence", listp(assoc(recurrence, cs))),
  check("anchor: clean 6 seeds", length(assoc(seeds, cs)), 6),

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

  print("")
)$
```

Register in `run_all_tests()` after `test_clean_output(),`:

```maxima
  test_anchor_case(),
```

- [ ] **Step 4: Run the full suite to verify green**

Run: `maxima --batch-standard-input < test_diophantine_solver.mac 2>&1 | grep -E "FAIL|Results:"`
Expected: `Results: 248 passed, 0 failed` (240 + 8 new checks), no FAIL.

If the anchor case reports a different class/seed count than 6, STOP and investigate — this is a regression guard, not a number to adjust to fit. The design confirmed 6 classes; a mismatch means either the solver or an earlier task changed behavior. Use `superpowers:systematic-debugging`.

- [ ] **Step 5: Commit**

```bash
git add test_diophantine_solver.mac
git commit -m "test: clean-output integration + anchor single-shared-recurrence guard"
```

---

## Self-review notes (for the executor)

- **Spec coverage:** Decision 1 (verbose flag) → Task 1. Decision 2 (details arg + clean default) → Tasks 1 (rename) + 5 (wrapper). Decision 3 (`solution_set`) → Tasks 2–4. Clean shapes (a)/(b) → Task 2, (c) → Task 3, (d) → Task 4. `print_solutions` dual-shape → Task 5. Existing-test migration → Task 5. New test cases (verbosity, empty/finite/parametric/recurrence, anchor, details=true back-compat) → Tasks 1, 2, 3, 4, 6.
- **Test-count ladder** (each task ends green): 212 → 215 → 220 → 225 → 232 → 232 → 248. If a task's actual count differs, reconcile before moving on — a smaller-than-expected jump usually means a `check` silently didn't run. The exact totals matter less than **0 failed** — treat them as sanity checks, not contracts.
- **Do not** hand-edit the huge anchor matrix into an assertion; the distinct-count guard (`setify` length = 1) plus `F=0` correctness is the intended, representation-robust check.
