# `infinite_p` Contract Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make `infinite_p` a stated property of the equation's conic class rather than a literal written by whichever branch ran, fixing TODO item 10 (soluble equation reported `[]`) and item 14 (one-point set reported infinite with a 78-digit recurrence).

**Architecture:** One predicate, `%answer_infinite_p`, transcribes the design's case table and is called once by `%solve_diophantine_full`; every solver branch stops emitting the key. Two enabling changes come first: `%solve_hyperbolic_legendre` collapses all-degenerate orbits to a point list, and `_solve_xy_only`'s `M = 0` branch emits the linear path's parametric tags instead of a bespoke prose shape.

**Tech Stack:** Maxima 5.49 (share tree 5.46). Single library file `diophantine_solver.mac`, single test file `test_diophantine_solver.mac`. No external packages beyond the already-loaded `solve_rec`.

**Spec:** [`docs/superpowers/specs/2026-07-26-infinite-p-contract-design.md`](../specs/2026-07-26-infinite-p-contract-design.md)

## Global Constraints

- **Baseline is 469 passed, 0 failed.** Verified by running `maxima -b test_diophantine_solver.mac`. No existing assertion may fail at any task boundary; the count only rises.
- **Every task ends green.** The suite must pass after each commit, so tasks are ordered such that no intermediate state is broken.
- **HOUSE RULE (file header, `diophantine_solver.mac:22-53`):** association-list keys are quoted on **both** the construction and the read — `['classes = cls]` and `assoc('classes, r)`. Fixing only one side is worse than fixing neither. All new code obeys this.
- **`assoc` returns `false` for an absent key**, indistinguishable from a stored `false`. Test key *presence* with `member('infinite_p, map(lhs, result))`, never `assoc(...) = false`.
- **`return` inside a `for` inside a `block` exits only the loop, not the block** (TODO item 5). Do not use `return` as an escape hatch from a loop; set a flag or use `catch`/`throw`.
- **Out of scope, do not touch:** TODO item 9 (class loss), item 2, item 3, item 15's `endcons` sweep — *including* at the lines this work edits. Leave `endcons` as found.
- **Bare tag symbols (`all`, `fixed_v1`, `fixed_v2`, `param`) stay bare.** They are a pre-existing HOUSE RULE gap shared by `_solve_linear` and `solution_set`. Quoting one side without the other is the trap the header warns about, and a full fix is outside this spec. Task 6 records it in the TODO instead.

## File Structure

| File | Responsibility | Change |
|---|---|---|
| `diophantine_solver.mac` | the whole library | modified in five places: two new helpers in Section A/J, `%solve_hyperbolic_legendre` (Section I), `_solve_xy_only` (Section E), `%solve_diophantine_full` / `solution_set` / `print_solutions` (Section J) |
| `test_diophantine_solver.mac` | the whole suite | three new test functions, registered in `run_all_tests` |
| `docs/TODO.md` | deferred-item ledger | items 10 and 14 marked RESOLVED |

The library is one 2712-line file by established convention; this plan follows it rather than splitting.

---

### Task 1: `%orbit_degenerate_p` helper

Pure addition. Nothing calls it yet, so behaviour is unchanged and the suite must stay at 469 plus the new assertions.

**Files:**
- Modify: `diophantine_solver.mac` — insert after `%canonical_seed`'s definition (find it with `grep -n "^%canonical_seed" diophantine_solver.mac`; insert after that function's closing `)$`)
- Test: `test_diophantine_solver.mac` — new `test_orbit_degenerate()`, registered in `run_all_tests()`

**Interfaces:**
- Consumes: nothing
- Produces: `%orbit_degenerate_p(seed, Pm, sh)` → `true`/`false`. `seed` is `[x, y]` (integers), `Pm` is `[[P,Q],[R,S]]` (list of lists, **not** a Maxima matrix), `sh` is `[K, L]`.

- [ ] **Step 1: Write the failing test**

Add to `test_diophantine_solver.mac`, immediately before `test_hyperbolic_sweep()`:

```maxima
/* ========== %orbit_degenerate_p (TODO item 14) ========== */
test_orbit_degenerate() := block([Pm],
  print("--- %orbit_degenerate_p (item 14) ---"),

  /* A genuine automorph matrix of x^2 - 2y^2: [[3,4],[2,3]], det 1, trace 6. */
  Pm : [[3,4],[2,3]],

  /* Homogeneous case: the origin is the only fixed point of v -> Pm.v. */
  check_bool("degenerate: [0,0] under Pm, zero shift",
             %orbit_degenerate_p([0,0], Pm, [0,0])),

  /* Any other seed moves, so its class is a genuine infinite orbit. */
  check_not("live: [1,0] under Pm, zero shift",
            %orbit_degenerate_p([1,0], Pm, [0,0])),
  check_not("live: [3,2] under Pm, zero shift",
            %orbit_degenerate_p([3,2], Pm, [0,0])),

  /* Affine case: [1,1] is fixed by v -> Pm.v + [-6,-4]
     (3*1+4*1-6 = 1, 2*1+3*1-4 = 1). */
  check_bool("degenerate: [1,1] under Pm, shift [-6,-4]",
             %orbit_degenerate_p([1,1], Pm, [-6,-4])),

  /* Same shift, a seed that is NOT the fixed point. */
  check_not("live: [2,1] under Pm, shift [-6,-4]",
            %orbit_degenerate_p([2,1], Pm, [-6,-4])),

  /* Only one coordinate matching is not enough:
     [0,1] -> [3*0+4*1-4, 2*0+3*1-3] = [0, 0]; x matches, y does not. */
  check_not("live: [0,1] under Pm, shift [-4,-3] (x matches, y does not)",
            %orbit_degenerate_p([0,1], Pm, [-4,-3])),

  print("")
)$
```

Register it by adding `test_orbit_degenerate(),` to `run_all_tests()` immediately before the `test_hyperbolic_sweep(),` line.

- [ ] **Step 2: Run the suite to verify the new test fails**

Run: `timeout 1800 maxima -b test_diophantine_solver.mac 2>&1 | tail -20`

Expected: the run **errors out** on `%orbit_degenerate_p` being undefined (Maxima reports an unbound-function error and `run_all_tests` does not reach its summary). That is the expected "fails" state here — the function does not exist yet.

- [ ] **Step 3: Write the implementation**

Insert into `diophantine_solver.mac` after `%canonical_seed`'s closing `)$`:

```maxima
/* True iff `seed` is a fixed point of its own class map v -> Pm.v + sh, i.e.
 * the solution class it represents contains exactly ONE point.
 *
 * WHY THIS IS THE RIGHT TEST, and why it fires exactly when n = 0.  Pm has
 * determinant 1 and |trace| > 2 (it is a hyperbolic automorph), so 1 is not
 * an eigenvalue and (I - Pm)v = sh has the UNIQUE solution v = the conic's
 * centre.  The centre lies on the conic exactly when the homogenized constant
 * n vanishes.  So this predicate reaches no case the n = 0 branch does not; it
 * is preferred over testing n = 0 because it states the property that makes
 * the answer finite rather than the circumstance that produces it.
 *
 * Pm is a LIST OF LISTS [[P,Q],[R,S]], not a Maxima matrix, and sh/seed are
 * plain 2-element lists.  The arithmetic is written out rather than using `.`
 * because the dot operator on nested lists is the noncommutative product, not
 * matrix-vector multiplication. */
%orbit_degenerate_p(seed, Pm, sh) := is(
  Pm[1][1]*seed[1] + Pm[1][2]*seed[2] + sh[1] = seed[1] and
  Pm[2][1]*seed[1] + Pm[2][2]*seed[2] + sh[2] = seed[2])$
```

- [ ] **Step 4: Run the suite to verify it passes**

Run: `timeout 1800 maxima -b test_diophantine_solver.mac 2>&1 | tail -8`

Expected: `Results: 475 passed, 0 failed` (469 baseline + 6 new).

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: %orbit_degenerate_p — is a seed a fixed point of its own class map

A class whose seed satisfies Pm.seed + sh = seed contains exactly one
point, so the answer is finite and emitting a recurrence for it is noise.
Fires exactly when n = 0: Pm has det 1 and |trace| > 2, so 1 is not an
eigenvalue, (I-Pm)v = sh has the conic's centre as its unique solution,
and the centre is on the conic precisely when n vanishes. Preferred over
testing n = 0 because it states the property rather than the circumstance.

Unused so far — wiring is the next commit."
```

---

### Task 2: Item 14 — collapse all-degenerate hyperbolic answers to points

**This changes behaviour.** `x² − 1621y²` stops returning a recurrence.

**Files:**
- Modify: `diophantine_solver.mac:1597-1727` (`%solve_hyperbolic_legendre`) — the block-local list at `:1598-1599` and the class-emission tail at `:1705-1726`
- Test: `test_diophantine_solver.mac` — new `test_degenerate_orbit_item14()`, registered in `run_all_tests()`

**Interfaces:**
- Consumes: `%orbit_degenerate_p(seed, Pm, sh)` from Task 1
- Produces: `%solve_hyperbolic_legendre` may now return the **finite** shape `['infinite_p = false, 'solutions = [[x,y],...], 'method = "legendre_congruence"]` with no `classes`, `automorph` or `automorph_power` keys. The existing packaging at `:2284-2301` already consumes exactly this shape, so no caller changes.

- [ ] **Step 1: Write the failing test**

Add to `test_diophantine_solver.mac`, immediately after `test_orbit_degenerate()`:

```maxima
/* ========== TODO item 14: a one-point set is not infinite ========== */
test_degenerate_orbit_item14() := block([r, clean],
  print("--- item 14: degenerate orbit reported finite ---"),

  /* x^2 - 1621 y^2 = 0.  1621 is a non-square, so x = +-y*sqrt(1621) forces
     y = 0: the solution set is the single point (0,0).  Before this fix the
     solver reported infinite_p = true and a 78-digit recurrence matrix
     describing an orbit with one element. */
  r : solve_diophantine(x^2 - 1621*y^2, true),

  check("item 14: type", assoc('type, r), "hyperbolic"),
  check("item 14: soluble", assoc('soluble, r), true),
  check("item 14: infinite_p is false", assoc('infinite_p, r), false),
  check("item 14: solution_count", assoc('solution_count, r), 1),
  check("item 14: the one solution", assoc('solutions, r), [[0,0]]),

  /* The load-bearing assertion.  infinite_p alone would pass on a result that
     still carried the noise matrix, so pin that the recurrence is GONE. */
  clean : solve_diophantine(x^2 - 1621*y^2),
  check("item 14: clean output is the single point", clean, [[x = 0, y = 0]]),
  check_not("item 14: clean output has no recurrence key",
            assoc('recurrence, clean) # false),
  check_not("item 14: detailed result has no classes key",
            assoc('classes, assoc('solution_data, r)) # false),

  print("")
)$
```

Register it by adding `test_degenerate_orbit_item14(),` to `run_all_tests()` immediately after `test_orbit_degenerate(),`.

- [ ] **Step 2: Run the suite to verify the new test fails**

Run: `timeout 1800 maxima -b test_diophantine_solver.mac 2>&1 | grep -E "item 14|Results:"`

Expected: the five behaviour assertions FAIL (`infinite_p is false`, `solution_count`, `the one solution`, `clean output is the single point`, `no recurrence key`, `no classes key`), `type` and `soluble` PASS.

- [ ] **Step 3: Add the block local**

In `diophantine_solver.mac:1598-1599`, add `ndeg` to `%solve_hyperbolic_legendre`'s local list. Change:

```maxima
  [a, b, c, d, e, D, hom, n, al, be, sc, aut, Pm, sh, kpow, r, s,
   cg, fa, fb, fc, fD, raw, g, pt, xv, yv, scales, uniq, reps, classes_out, cc],
```

to:

```maxima
  [a, b, c, d, e, D, hom, n, al, be, sc, aut, Pm, sh, kpow, r, s,
   cg, fa, fb, fc, fD, raw, g, pt, xv, yv, scales, uniq, reps, classes_out, cc,
   ndeg],
```

- [ ] **Step 4: Write the partition**

In `diophantine_solver.mac`, find the block that currently reads (around `:1712`):

```maxima
  if reps = [] then
    return([ 'infinite_p = false, 'solutions = [], 'method = "legendre_congruence" ]),

  classes_out : [],
```

Insert the partition between those two statements, so the region becomes:

```maxima
  if reps = [] then
    return([ 'infinite_p = false, 'solutions = [], 'method = "legendre_congruence" ]),

  /* DEGENERATE ORBITS (TODO item 14).  A seed fixed by its own class map
     spans a class of exactly one point, so the answer is FINITE and the
     recurrence describing it is noise — x^2 - 1621y^2 used to return a
     78-digit matrix for the point (0,0).  Return the same finite shape the
     perfect-square path returns, which %solve_diophantine_full already
     consumes; no packaging change is needed.

     This is reachable only from the n = 0 branch above (%orbit_degenerate_p's
     header derives why), so a MIXED partition contradicts that derivation.
     Raise rather than silently picking a side: the house convention is that
     unreachable-by-theorem gets a loud guard, as %form_automorph's `guard`
     does. */
  ndeg : 0,
  for cc in reps do
    if %orbit_degenerate_p(cc, Pm, sh) then ndeg : ndeg + 1,

  if ndeg > 0 and ndeg < length(reps) then
    error("%solve_hyperbolic_legendre: ", ndeg, " of ", length(reps),
          " classes are degenerate (fixed by their own class map) and the ",
          "rest are not. That contradicts the n = 0 derivation in ",
          "%orbit_degenerate_p's header. reps = ", reps),

  if ndeg = length(reps) then
    return([ 'infinite_p = false, 'solutions = reps,
             'method = "legendre_congruence" ]),

  classes_out : [],
```

Leave the rest of the function unchanged.

- [ ] **Step 5: Run the suite to verify it passes**

Run: `timeout 1800 maxima -b test_diophantine_solver.mac 2>&1 | tail -8`

Expected: `Results: 484 passed, 0 failed` (475 + 9 new). If any *pre-existing* hyperbolic assertion fails, stop — that means a live equation is being misclassified as degenerate, which the derivation says is impossible.

- [ ] **Step 6: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "fix: TODO item 14 — a one-point solution set is no longer reported infinite

x^2 - 1621y^2 = 0 has exactly one integer solution, (0,0), because 1621 is
a non-square. The solver reported infinite_p = true plus a 78-digit
recurrence matrix describing an orbit with one element: the generated set
was correct, the label and the payload were not.

%solve_hyperbolic_legendre now partitions its class representatives with
%orbit_degenerate_p and returns the finite shape when all of them are
fixed points, which the existing packaging already consumes. The n = 0
branch needs no special-casing at all — it produces the conic's centre,
the partition classifies it as degenerate, and the finite shape falls out.
That is less code than returning early from the branch itself.

A mixed partition is a loud error: it contradicts the derivation that
degenerate is reachable only from n = 0."
```

---

### Task 3: Item 10a — `_solve_xy_only`'s `M = 0` branch emits parametric tags

Data-shape change only. `solve_diophantine` still returns `[]` for these equations after this task — the plumbing is Task 4. The suite stays green because no test pins the old prose shape (the direct-call test at `test_diophantine_solver.mac:187` exercises `M ≠ 0` only).

**Files:**
- Modify: `diophantine_solver.mac:381-388` (`_solve_xy_only`'s `M = 0` branch)
- Test: `test_diophantine_solver.mac` — extend `test_linear_and_xy()` (the function containing line 187)

**Interfaces:**
- Consumes: nothing
- Produces: for `M = 0`, `_solve_xy_only` returns a **list of tag pairs** — `[[fixed_v1, k]]`, `[[fixed_v2, k]]`, or both — using `_solve_linear`'s tag vocabulary (`:344`, `:352`). Possibly `[]` when neither divisibility guard passes. For `M ≠ 0` it returns integer pairs `[[x,y],...]` exactly as before.

- [ ] **Step 1: Write the failing test**

Add to `test_diophantine_solver.mac` inside `test_linear_and_xy()`, immediately before its closing `print("")`:

```maxima
  /* --- TODO item 10: M = d*e - b*f = 0 is a union of LINES, not points. --- */

  /* 3xy + 4x + 9y + 12: M = 4*9 - 3*12 = 0.  mod(e,b) = mod(9,3) = 0 gives
     the line x = -e/b = -3; mod(d,b) = mod(4,3) = 1 gives no second line. */
  check("item 10: 3xy+4x+9y+12 is one line",
        _solve_xy_only([0, 3, 0, 4, 9, 12], [x, y]),
        [[fixed_v1, -3]]),

  /* 7xy + 7x + 12y + 12: M = 7*12 - 7*12 = 0.  mod(e,b) = mod(12,7) = 5 gives
     nothing; mod(d,b) = mod(7,7) = 0 gives the line y = -d/b = -1. */
  check("item 10: 7xy+7x+12y+12 is one line",
        _solve_xy_only([0, 7, 0, 7, 12, 12], [x, y]),
        [[fixed_v2, -1]]),

  /* xy + x + y + 1 = (x+1)(y+1): M = 1 - 1 = 0 and BOTH guards pass, so both
     lines are emitted.  This is the only one of the three that exercises the
     two-line case. */
  check("item 10: xy+x+y+1 is two lines",
        _solve_xy_only([0, 1, 0, 1, 1, 1], [x, y]),
        [[fixed_v1, -1], [fixed_v2, -1]]),

  /* 4xy + 2x + 2y + 1: M = 4 - 4 = 0 but neither guard passes
     (mod(2,4) = 2), so the lines x = -1/2, y = -1/2 carry no lattice points.
     M = 0 with an EMPTY result is a real, soluble-looking-but-insoluble case. */
  check("item 10: 4xy+2x+2y+1 has no integer line",
        _solve_xy_only([0, 4, 0, 2, 2, 1], [x, y]),
        []),
```

Note the coefficient vector is `[a,b,c,d,e,f]` where `d` multiplies `v1` and `e` multiplies `v2`.

- [ ] **Step 2: Run the suite to verify the new test fails**

Run: `timeout 1800 maxima -b test_diophantine_solver.mac 2>&1 | grep -E "item 10|Results:"`

Expected: the first three FAIL, showing the old prose shape such as `[[fixed_v1 = -3, "v2 is any integer"]]` as `actual`. The fourth (`no integer line`) PASSES already.

- [ ] **Step 3: Write the implementation**

In `diophantine_solver.mac`, replace the `M = 0` branch of `_solve_xy_only` (currently `:381-388`):

```maxima
  if M = 0 then (
    /* (b*x+e)(b*y+d) = 0 means b*x+e=0 OR b*y+d=0 */
    if mod(e, b) = 0 then
      solutions : cons([fixed_v1 = -e/b, "v2 is any integer"], solutions),
    if mod(d, b) = 0 then
      solutions : cons([fixed_v2 = -d/b, "v1 is any integer"], solutions),
    return(solutions)
  ),
```

with:

```maxima
  if M = 0 then (
    /* (b*x+e)(b*y+d) = 0 means b*x+e = 0 OR b*y+d = 0: the solution set is one
       or TWO LINES, not a finite point set (TODO item 10).

       Emit _solve_linear's tag vocabulary ([fixed_v1, k] / [fixed_v2, k], see
       :344 and :352) rather than a bespoke shape.  The previous shape,
       [fixed_v1 = -e/b, "v2 is any integer"], put an English sentence in a
       list element; nothing downstream could read it, so solution_set's
       finite-points filter silently dropped it and solve_diophantine returned
       [] for an equation with infinitely many solutions.

       Both guards can pass (xy+x+y+1), and NEITHER need pass (4xy+2x+2y+1,
       where the lines are at x,y = -1/2 and carry no lattice points) — an
       empty return here is a genuine "no integer solutions".

       Built with cons and reversed, so the emitted order is fixed_v1 first;
       solution_set and the tests depend on it. */
    if mod(d, b) = 0 then
      solutions : cons([fixed_v2, -d/b], solutions),
    if mod(e, b) = 0 then
      solutions : cons([fixed_v1, -e/b], solutions),
    return(solutions)
  ),
```

Note the two `if`s are **swapped** relative to the original so that `cons` yields `fixed_v1` first without a `reverse`.

- [ ] **Step 4: Run the suite to verify it passes**

Run: `timeout 1800 maxima -b test_diophantine_solver.mac 2>&1 | tail -8`

Expected: `Results: 488 passed, 0 failed` (484 + 4 new). `solve_diophantine` still returns `[]` for these equations — that is Task 4.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "refactor: _solve_xy_only's M=0 branch emits _solve_linear's tags

M = d*e - b*f = 0 makes (bx+e)(by+d) = 0 a union of one or two lines. The
branch described them as [fixed_v1 = -e/b, \"v2 is any integer\"] — an
English sentence as a list element, which nothing downstream could read.

Now it emits _solve_linear's [fixed_v1, k] / [fixed_v2, k] vocabulary, so
there is one representation of a parametric line in the library instead of
two. The guards are swapped so cons yields fixed_v1 first without a
reverse.

Pure data-shape change: solve_diophantine still returns [] for these
equations. Wiring is the next commit."
```

---

### Task 4: Item 10b — carry the lines through to the public API

**This changes behaviour.** The three item-10 reproducers stop returning `[]`.

**Files:**
- Modify: `diophantine_solver.mac:2194-2215` (`%solve_diophantine_full`'s xy-only branch), `:2350-2359` (`solution_set`'s finite clause), `:2470` (`print_solutions`), `:2487` (`print_solutions`)
- Modify: `diophantine_solver.mac:2110-2115` (Section J header field list)
- Test: `test_diophantine_solver.mac` — new `test_xy_lines_item10()`, registered in `run_all_tests()`

**Interfaces:**
- Consumes: `_solve_xy_only`'s tag list from Task 3
- Produces: an xy-only result with `M = 0` carries `'solution_form` (the tag list) and **no** `'solutions`/`'solution_count`; with `M ≠ 0` it carries `'solutions`/`'solution_count` and no `'solution_form`. `solution_set` renders the former as `[[v1 = k, v2 = t], ...]` / `[[v1 = t, v2 = k], ...]`.

**Spec deviation, deliberate:** the design says routing needs "no new translation code" because `solution_set`'s `fixed_v1`/`fixed_v2` clause already exists. That is half right. The tag *vocabulary* is reused, but `_solve_linear` produces a **single** form while `_solve_xy_only` produces a **list** of them, like the parabolic branch — so a small dedicated clause that iterates is required. It is ~10 lines and invents no new tags.

- [ ] **Step 1: Write the failing test**

Add to `test_diophantine_solver.mac`, immediately after `test_degenerate_orbit_item14()`:

```maxima
/* ========== TODO item 10: xy-only lines reach the public API ========== */
test_xy_lines_item10() := block([r, s, tv, ok, fam, sub1, sub2],
  print("--- item 10: xy-only M=0 lines ---"),

  /* --- one line, fixed x --- */
  r : solve_diophantine(3*x*y + 4*x + 9*y + 12, true),
  check("item 10: 3xy+... type", assoc('type, r), "xy-only"),
  check("item 10: 3xy+... infinite_p", assoc('infinite_p, r), true),
  check_not("item 10: 3xy+... carries no solutions key",
            assoc('solutions, r) # false),
  s : solve_diophantine(3*x*y + 4*x + 9*y + 12),
  check("item 10: 3xy+... one family", length(s), 1),
  check("item 10: 3xy+... x is pinned to -3", rhs(first(first(s))), -3),

  /* --- one line, fixed y --- */
  s : solve_diophantine(7*x*y + 7*x + 12*y + 12),
  check("item 10: 7xy+... one family", length(s), 1),
  check("item 10: 7xy+... y is pinned to -1", rhs(second(first(s))), -1),

  /* --- two lines --- */
  s : solve_diophantine(x*y + x + y + 1),
  check("item 10: xy+x+y+1 two families", length(s), 2),

  /* THE load-bearing check: a shape assertion cannot tell a correct family
     from a plausible wrong one, so substitute t = -3..3 into every emitted
     family of all three equations and demand the equation vanish.  The free
     parameter is whatever %free_param chose, so read it off the emitted
     expression rather than assuming it is `t`. */
  ok : true,
  for fam in append(solve_diophantine(3*x*y + 4*x + 9*y + 12),
                    solve_diophantine(7*x*y + 7*x + 12*y + 12),
                    solve_diophantine(x*y + x + y + 1)) do
    block([params, pv, k, xv, yv, eqn],
      /* the family is [x = ex, y = ey]; its one free symbol is the parameter */
      params : listofvars([rhs(first(fam)), rhs(second(fam))]),
      pv : if params = [] then 't else first(params),
      for k : -3 thru 3 do (
        xv : subst(pv = k, rhs(first(fam))),
        yv : subst(pv = k, rhs(second(fam))),
        /* pick the equation this family came from by testing all three */
        eqn : 0,
        if not (
             ratsimp(3*xv*yv + 4*xv + 9*yv + 12) = 0
          or ratsimp(7*xv*yv + 7*xv + 12*yv + 12) = 0
          or ratsimp(xv*yv + xv + yv + 1) = 0) then ok : false
      )
    ),
  check_bool("item 10: every emitted family satisfies its equation at t=-3..3",
             ok),

  /* M # 0 is untouched: xy - 6 stays a finite 8-point enumeration. */
  r : solve_diophantine(x*y - 6, true),
  check("item 10: xy-6 still finite", assoc('infinite_p, r), false),
  check("item 10: xy-6 still 8 points", assoc('solution_count, r), 8),
  check_not("item 10: xy-6 carries no solution_form",
            assoc('solution_form, r) # false),

  print("")
)$
```

Register it by adding `test_xy_lines_item10(),` to `run_all_tests()` immediately after `test_degenerate_orbit_item14(),`.

- [ ] **Step 2: Run the suite to verify the new test fails**

Run: `timeout 1800 maxima -b test_diophantine_solver.mac 2>&1 | grep -E "item 10|Results:"`

Expected: the `infinite_p`, `carries no solutions key`, `one family`, `two families`, `x is pinned`, `y is pinned` and `every emitted family satisfies` assertions FAIL. The `xy-6` assertions and the `type` assertion PASS.

- [ ] **Step 3: Make `%solve_diophantine_full`'s xy-only branch shape-conditional**

Replace the whole xy-only branch in `diophantine_solver.mac` (currently `:2194-2215`):

```maxima
  ) else if type_str = "xy-only" then (
    sols : _solve_xy_only(coeffs, vars),
    if diophantine_verbose then print("XY-only form: ", length(sols), " solutions found"),
    if diophantine_verbose then (
      if length(sols) > 0 then (
        print("Solutions:"),
        for sol in sols do print("  ", sol)
      )
    ),
    result : [
      'equation = eqn,
      'coefficients = coeffs,
      'variables = vars,
      'type = "xy-only",
      'discriminant = 0,
      'soluble = is(length(sols) > 0),
      'obstruction = nil,
      'solutions = sols,
      'solution_count = length(sols),
      'infinite_p = false,
      'method = "divisor_enumeration"
    ]
  ) else if type_str = "elliptic" then (
```

with:

```maxima
  ) else if type_str = "xy-only" then (
    sols : _solve_xy_only(coeffs, vars),
    if diophantine_verbose then print("XY-only form: ", length(sols), " solutions found"),
    if diophantine_verbose then (
      if length(sols) > 0 then (
        print("Solutions:"),
        for sol in sols do print("  ", sol)
      )
    ),
    /* M = d*e - b*f is the design's named discriminator for this type.  M = 0
       makes (bx+e)(by+d) = 0 a union of LINES, so _solve_xy_only returns
       _solve_linear's parametric tags and the result carries solution_form,
       exactly like the linear and parabolic branches.  M # 0 is a divisor
       enumeration and stays a finite point list.

       The same expression is recomputed in %answer_infinite_p from coeffs.
       That duplication is deliberate: the branch and the rule say the same
       thing in the same terms, rather than one inferring it from the other's
       output shape. Keep them in step. */
    if d*e - b*f = 0 then
      result : [
        'equation = eqn,
        'coefficients = coeffs,
        'variables = vars,
        'type = "xy-only",
        'discriminant = 0,
        'soluble = is(length(sols) > 0),
        'obstruction = nil,
        'solution_form = sols,
        'infinite_p = is(length(sols) > 0),
        'method = "divisor_enumeration"
      ]
    else
      result : [
        'equation = eqn,
        'coefficients = coeffs,
        'variables = vars,
        'type = "xy-only",
        'discriminant = 0,
        'soluble = is(length(sols) > 0),
        'obstruction = nil,
        'solutions = sols,
        'solution_count = length(sols),
        'infinite_p = false,
        'method = "divisor_enumeration"
      ]
  ) else if type_str = "elliptic" then (
```

- [ ] **Step 4: Route it in `solution_set`**

In `diophantine_solver.mac`, change `solution_set`'s finite-points clause (currently `:2350-2352`) from:

```maxima
  /* Finite integer-point sets: elliptic, xy-only, hyperbolic-finite. */
  if type_str = "elliptic" or type_str = "xy-only"
     or (type_str = "hyperbolic" and assoc('infinite_p, result) = false) then (
```

to:

```maxima
  /* Finite integer-point sets: elliptic, xy-only with M # 0, hyperbolic-finite.
     xy-only with M = 0 carries solution_form (parametric lines) instead of
     solutions, and is handled by its own clause below. */
  if type_str = "elliptic"
     or (type_str = "xy-only" and assoc('solution_form, result) = false)
     or (type_str = "hyperbolic" and assoc('infinite_p, result) = false) then (
```

Then insert a new clause immediately **after** that clause's closing `),` and **before** the `if type_str = "linear" then` clause:

```maxima
  /* xy-only with M = 0: one or two parametric LINES (TODO item 10).  Same tag
     vocabulary as the linear branch, but a LIST of tags like the parabolic
     branch, so this iterates rather than testing form[1] once.

     Both lines share one parameter, exactly as the parabolic branches share
     theirs.  The two lines intersect at (-e/b, -d/b) — for xy+x+y+1 the point
     (-1,-1) is in both families — and that duplicate is EXPECTED: overlapping
     families are normal for a union of lines and the output shape cannot
     express "t # -1". */
  if type_str = "xy-only" then
    return(
      block([form, tt, res, br],
        form : assoc('solution_form, result),
        tt : %free_param([v1, v2], 't),
        res : [],
        for br in form do (
          if br[1] = fixed_v1 then
            res : endcons([v1 = br[2], v2 = tt], res)
          elseif br[1] = fixed_v2 then
            res : endcons([v1 = tt, v2 = br[2]], res)
        ),
        res
      )
    ),
```

- [ ] **Step 5: Fix `print_solutions`**

In `diophantine_solver.mac`, change the clause at `:2470` from:

```maxima
  ) else if type_str = "elliptic" or type_str = "xy-only" then (
```

to:

```maxima
  ) else if type_str = "elliptic"
            or (type_str = "xy-only" and assoc('solution_form, result) = false) then (
```

and the clause at `:2487` from:

```maxima
  ) else if type_str = "linear" or type_str = "parabolic" then (
```

to:

```maxima
  /* xy-only with M = 0 carries solution_form, so it prints as a parametric
     family rather than as a point list. */
  ) else if type_str = "linear" or type_str = "parabolic"
            or type_str = "xy-only" then (
```

- [ ] **Step 6: Update the Section J header field list**

In `diophantine_solver.mac:2110-2115`, change:

```maxima
 * Case-specific fields:
 *   linear/parabolic : solution_form
 *   xy-only/elliptic  : solutions, solution_count
```

to:

```maxima
 * Case-specific fields:
 *   linear/parabolic : solution_form
 *   elliptic          : solutions, solution_count
 *   xy-only           : solution_form when M = d*e-b*f = 0 (a union of
 *                        lines); solutions, solution_count otherwise
```

- [ ] **Step 7: Run the suite to verify it passes**

Run: `timeout 1800 maxima -b test_diophantine_solver.mac 2>&1 | tail -8`

Expected: `Results: 501 passed, 0 failed` (488 + 13 new).

- [ ] **Step 8: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "fix: TODO item 10 — xy-only lines reach the public API

solve_diophantine returned [] for 3xy+4x+9y+12, 7xy+7x+12y+12 and
xy+x+y+1 — equations with infinitely many solutions. The solver had
produced the lines correctly; solution_set's finite-points filter kept
only two-element integer lists, so the parametric entries were dropped on
the way out. The struct was already self-contradictory: soluble = true
alongside a clean output of [].

%solve_diophantine_full's xy-only branch is now shape-conditional on
M = d*e - b*f, carrying solution_form for the M = 0 union-of-lines case
and solutions/solution_count otherwise, and solution_set and
print_solutions route on which key is present.

One deviation from the spec, which claimed no new translation code was
needed: _solve_linear produces a single form while _solve_xy_only produces
a LIST of them, like the parabolic branch, so a small clause that iterates
is required. The tag vocabulary is still shared — no second representation
of a parametric line was invented.

Tests substitute t = -3..3 into every emitted family and check the
equation vanishes; a shape assertion cannot tell a correct family from a
plausible wrong one."
```

---

### Task 5: `%answer_infinite_p` — one derivation replacing ten literals

Behaviour-preserving for every case Tasks 2 and 4 already fixed, **except** the two `local_obstruction` equations, which gain a key they were missing.

**Files:**
- Modify: `diophantine_solver.mac` — new `%all_branches_constant` and `%answer_infinite_p` before `%solve_diophantine_full`; remove `'infinite_p` literals at `:1650`, `:1713`, `:1722`, the Task-2 finite return, `:2091`, `:2191`, `:2213` (both new arms), `:2244`, `:2260`, `:2280`, `:2295`; add the key to the local-obstruction return at `:2157`; replace the `is_inf` read at `:2269`
- Modify: `diophantine_solver.mac:22-53` (file-header HOUSE RULE block) — add the contract
- Test: `test_diophantine_solver.mac` — new `test_infinite_p_contract()`, registered in `run_all_tests()`

**Interfaces:**
- Consumes: `assoc('classes, payload)` presence, established by Task 2's shape split
- Produces: `%answer_infinite_p(type_str, payload, coeffs, soluble_p)` → `true`/`false`, and `%all_branches_constant(form)` → `true`/`false`

- [ ] **Step 1: Write the failing test**

Add to `test_diophantine_solver.mac`, immediately after `test_xy_lines_item10()`:

```maxima
/* ========== The infinite_p contract (design section 1) ========== */
test_infinite_p_contract() := block([r],
  print("--- infinite_p contract ---"),

  /* One assertion per row of the design's case table, so a future branch that
     disagrees with the table fails HERE rather than in a caller's session. */

  /* elliptic: D < 0 bounds the conic to a compact region.  Finitely many
     lattice points is a theorem, not a count — so a solve that found 12
     points and one that found none both report false for the SAME reason. */
  check("contract: elliptic x^2+y^2-25",
        assoc('infinite_p, solve_diophantine(x^2 + y^2 - 25, true)), false),
  check("contract: elliptic insoluble x^2+y^2+1",
        assoc('infinite_p, solve_diophantine(x^2 + y^2 + 1, true)), false),

  /* linear: a soluble two-variable linear equation is a full lattice line. */
  check("contract: linear 3x+5y-1",
        assoc('infinite_p, solve_diophantine(3*x + 5*y - 1, true)), true),

  /* parabolic: branches are polynomial families in t. */
  check("contract: parabolic x^2+2xy+y^2+x-y-2",
        assoc('infinite_p,
              solve_diophantine(x^2 + 2*x*y + y^2 + x - y - 2, true)), true),

  /* xy-only splits on M = d*e - b*f, and the split is INVISIBLE to a solution
     count: xy-6 has 8 solutions and is finite, xy+x+y+1 has infinitely many. */
  check("contract: xy-only M#0 xy-6",
        assoc('infinite_p, solve_diophantine(x*y - 6, true)), false),
  check("contract: xy-only M=0 xy+x+y+1",
        assoc('infinite_p, solve_diophantine(x*y + x + y + 1, true)), true),

  /* hyperbolic splits on which path ran, and this split is invisible to a
     solution count too: x^2-y^2-15 is hyperbolic with EIGHT finite solutions,
     so "hyperbolic is infinite unless it has 0 or 1 solutions" is wrong. */
  check("contract: hyperbolic factored x^2-y^2-15",
        assoc('infinite_p, solve_diophantine(x^2 - y^2 - 15, true)), false),
  check("contract: hyperbolic legendre x^2-2y^2-1",
        assoc('infinite_p, solve_diophantine(x^2 - 2*y^2 - 1, true)), true),
  check("contract: hyperbolic degenerate x^2-1621y^2",
        assoc('infinite_p, solve_diophantine(x^2 - 1621*y^2, true)), false),

  /* The local-obstruction early return used to emit NO infinite_p key at all.
     assoc gives false for an absent key, indistinguishable from a stored
     false, so the right answer agreed with the accident and nothing broke.
     Assert PRESENCE, not the value — asserting the value passes today for the
     wrong reason.  Both equations verified to take that path. */
  r : solve_diophantine(x^2 - 3*y^2 - 2, true),
  check("contract: x^2-3y^2-2 takes the obstruction path",
        assoc('method, r), "local_obstruction"),
  check_bool("contract: x^2-3y^2-2 CARRIES the infinite_p key",
             member('infinite_p, map(lhs, r))),
  check("contract: x^2-3y^2-2 infinite_p value", assoc('infinite_p, r), false),

  r : solve_diophantine(3*x^2 + y^2 - 2, true),
  check("contract: 3x^2+y^2-2 takes the obstruction path",
        assoc('method, r), "local_obstruction"),
  check_bool("contract: 3x^2+y^2-2 CARRIES the infinite_p key",
             member('infinite_p, map(lhs, r))),

  /* %all_branches_constant, unit-tested directly: the parabolic row's
     exception has never been observed on real input (design section 5), so it
     would otherwise be untested. */
  check_not("contract: real parabolic branches are not constant",
            %all_branches_constant([[param, [-2,1,1], [2,1,-1]],
                                    [param, [-2,-1,1], [2,3,0]]])),
  check_not("contract: a linear-in-t branch is not constant",
            %all_branches_constant([[param, [0,-1,0], [0,-1,-1]]])),
  check_bool("contract: an all-constant branch list is constant",
             %all_branches_constant([[param, [0,0,5], [0,0,7]]])),
  check_not("contract: the `all` branch is never constant",
            %all_branches_constant([[all]])),
  check_not("contract: an empty branch list is not constant",
            %all_branches_constant([])),

  print("")
)$
```

Register it by adding `test_infinite_p_contract(),` to `run_all_tests()` immediately after `test_xy_lines_item10(),`.

- [ ] **Step 2: Run the suite to verify the new test fails**

Run: `timeout 1800 maxima -b test_diophantine_solver.mac 2>&1 | grep -E "contract:|Results:"`

Expected: the run errors on `%all_branches_constant` being undefined. If you comment out the five `%all_branches_constant` assertions to see the rest, the two `CARRIES the infinite_p key` assertions FAIL and every other row PASSES — those two are the only contract rows this task changes.

- [ ] **Step 3: Write the two new functions**

Insert into `diophantine_solver.mac` immediately **before** the `/* Section J: Main Entry Point */` banner comment:

```maxima
/* True iff EVERY parabolic branch has both coordinate polynomials constant,
 * i.e. every branch is [param, [0,0,C], [0,0,C']] and so describes a single
 * point rather than a family.
 *
 * A branch is [param, [xA,xB,xC], [yA,yB,yC]] meaning v = A*t^2 + B*t + C, or
 * the degenerate [all] (both variables free), which is never constant and is
 * only ONE element long — so test br[1] before indexing br[2]/br[3].
 *
 * Not observed on any input: x^2+2xy+y^2+x-y-2 gives branches with non-zero t
 * coefficients and x^2-2xy+y^2-1 gives [0,-1,0], linear in t.  It exists so
 * %answer_infinite_p's parabolic row stays honest, not because a triggering
 * case is known.  An empty branch list means insoluble, which the caller has
 * already handled, so it answers false. */
%all_branches_constant(form) := block([br, res],
  if form = [] then return(false),
  res : true,
  for br in form do
    if br[1] = all then res : false
    elseif br[2][1] # 0 or br[2][2] # 0
        or br[3][1] # 0 or br[3][2] # 0 then res : false,
  res)$

/* Decide infinite_p from the equation's CONIC CLASS, never from which code
 * path produced the answer and never from length(solutions).
 *
 *   elliptic   false always      D < 0 bounds the conic to a compact region;
 *                                finitely many lattice points is a theorem
 *   linear     true iff soluble  a soluble two-variable linear equation is a
 *                                full lattice line, never a single point
 *   parabolic  true iff soluble  branches are polynomial families in t; an
 *                                all-constant branch list is the exception
 *   xy-only    M = 0             M = d*e-b*f = 0 makes (bx+e)(by+d) = 0 a
 *                                union of LINES; otherwise divisor
 *                                enumeration, necessarily finite
 *   hyperbolic carries classes   perfect-square D factors into lines and
 *                                %hyperbolic_factored returns points; the
 *                                Legendre path returns automorph orbits
 *
 * TWO ROWS SPLIT WITHIN A TYPE, and both splits are invisible to a solution
 * count: x^2-y^2-15 is hyperbolic with EIGHT finite solutions and xy-6 is
 * xy-only with EIGHT, while xy+x+y+1 is xy-only with infinitely many.  Any
 * rule of the form "type T is infinite unless it has 0 or 1 solutions"
 * misclassifies the first two.
 *
 * WHY THIS IS STATED RATHER THAN INFERRED.  A predicate that inspected the
 * emitted payload ("infinite iff there is a parametric solution_form, or a
 * class with a live orbit") gives the same answers and is worse: it BELIEVES
 * whatever shape a branch emitted.  Here a branch that emits the wrong shape
 * contradicts a row that carries its own justification, so the disagreement
 * is visible.  When TODO item 2's perfect-square-with-linear-terms branch
 * lands it gets a row to fill in rather than a rule to re-derive.
 *
 * `payload` is the sub-solver's own result (used only by the hyperbolic and
 * parabolic rows); `soluble_p` is the already-computed solubility. */
%answer_infinite_p(type_str, payload, coeffs, soluble_p) := block([b, d, e, f],
  /* Every "true iff soluble" row at once.  An insoluble equation is finite. */
  if soluble_p = false then return(false),

  if type_str = "elliptic" then return(false),

  if type_str = "linear" then return(true),

  if type_str = "parabolic" then return(not %all_branches_constant(payload)),

  if type_str = "xy-only" then (
    /* The same expression %solve_diophantine_full's xy-only branch uses to
       choose its shape — deliberately written twice rather than inferred from
       that branch's output.  Keep the two in step. */
    b : coeffs[2], d : coeffs[4], e : coeffs[5], f : coeffs[6],
    return(is(d*e - b*f = 0))
  ),

  if type_str = "hyperbolic" then
    /* %solve_hyperbolic_legendre has already collapsed all-degenerate orbits
       to a point list (TODO item 14), and the perfect-square path never
       emitted classes, so "still carries classes" is exactly "has a live
       orbit".  %orbit_degenerate_p is called once, in the solver, where the
       orbit data actually is. */
    return(is(assoc('classes, payload) # false)),

  false)$
```

- [ ] **Step 4: Remove the ten literals and wire the predicate in**

Make these edits in `diophantine_solver.mac`. Each removes an `'infinite_p = ...` element from a list literal — delete the element and the trailing comma, keeping the list well-formed.

1. `%solve_hyperbolic_legendre`'s content early return (`:1648-1652`): drop `'infinite_p = false,` so it returns `[ 'solutions = [], 'method = "legendre_congruence" ]`.
2. Its `reps = []` return (`:1713`): same, leaving `[ 'solutions = [], 'method = "legendre_congruence" ]`.
3. Its Task-2 degenerate return: same, leaving `[ 'solutions = reps, 'method = "legendre_congruence" ]`.
4. Its class return (`:1722`): drop `'infinite_p = true,` so it starts `[ 'automorph = [r, s],`.
5. `%solve_hyperbolic`'s factored return (`:2091`): drop `'infinite_p = false,` leaving `[ 'solutions = %hyperbolic_factored(coeffs, vars), 'method = "factorization" ]`.
6. `%solve_diophantine_full`'s linear branch (`:2191`), xy-only branch (**both** arms from Task 4), elliptic branch (`:2244`), parabolic branch (`:2260`), and both hyperbolic arms (`:2280`, `:2295`): drop the `'infinite_p = ...` element from each `result : [...]` literal.

Then replace the hyperbolic shape test. Change (`:2269`):

```maxima
    sol_result : %solve_hyperbolic(eqn, coeffs, vars),
    is_inf : assoc('infinite_p, sol_result),
    if is_inf = true then (
```

to:

```maxima
    sol_result : %solve_hyperbolic(eqn, coeffs, vars),
    /* Which shape the sub-solver returned.  A live answer carries classes; a
       finite one (perfect-square factoring, or all-degenerate orbits per TODO
       item 14) carries solutions.  This is the same test %answer_infinite_p
       makes for the hyperbolic row. */
    is_inf : is(assoc('classes, sol_result) # false),
    if is_inf = true then (
```

Give the local-obstruction early return the key. Change (`:2157-2168`):

```maxima
      'solutions = [],
      'solution_count = 0,
      'method = "local_obstruction"
    ])
```

to:

```maxima
      'solutions = [],
      'solution_count = 0,
      /* Derived, not literal — the predicate's first clause is
         soluble = false -> false.  This return previously emitted NO
         infinite_p key at all: assoc gives false for an ABSENT key,
         indistinguishable from a stored false, so the right answer agreed
         with the accident.  Every result the library returns must carry the
         key, because callers cannot tell the two apart. */
      'infinite_p = %answer_infinite_p(type_str, [], coeffs, false),
      'method = "local_obstruction"
    ])
```

Finally, add the single derivation after the dispatch. Find the end of the dispatch chain — the line `),` that closes the hyperbolic branch, immediately before `if diophantine_verbose then print("")` (around `:2302-2304`) — and insert between them:

```maxima
  /* ONE derivation for every path (see %answer_infinite_p).  Appended after
     the dispatch rather than written into each branch's literal, which is how
     items 10 and 14 each got a wrong value: the key was set by whichever
     branch ran, not by a property of the answer. */
  result : endcons('infinite_p = %answer_infinite_p(type_str, sol_result,
                                                    coeffs,
                                                    assoc('soluble, result)),
                   result),
```

Note `sol_result` is unset for a type that does not assign it; that is harmless because only the parabolic and hyperbolic rows read `payload`, and both assign it.

- [ ] **Step 5: Record the contract in the file header**

In `diophantine_solver.mac`, the header comment currently ends:

```
 * Regression tests: test_symbol_hygiene_item16 in test_diophantine_solver.mac.
 * ----------------------------------------------------------------------
 */
```

Insert the new block **between** the `----` line and the closing `*/`, so the symbol-hygiene rule stays intact with its own regression-test line:

```
 * HOUSE RULE: infinite_p is DERIVED, never written by a solver branch.
 *
 * It states a property of the equation's conic class — see
 * %answer_infinite_p, which is the single place it is decided and carries
 * the case table with each row's justification.  A solver branch must NOT
 * put 'infinite_p into its result literal; %solve_diophantine_full appends
 * the derived value to every result it returns, including its early ones.
 *
 * Two reasons this is a rule and not a preference.  Setting it per branch is
 * exactly how TODO items 10 and 14 each got a wrong value in opposite
 * directions.  And every returned result must carry the key, because
 * assoc gives `false` for an ABSENT key and a caller cannot distinguish
 * that from a stored false.
 *
 * Regression tests: test_infinite_p_contract in test_diophantine_solver.mac.
 * ----------------------------------------------------------------------
```

Note `%answer_infinite_p` is appended to the result with `endcons`, so `infinite_p` becomes the **last** key rather than sitting mid-list. Every consumer in the library and the suite reads it with `assoc`, which is order-independent, but check the run output for any assertion that compares a whole result list.

- [ ] **Step 6: Run the suite to verify it passes**

Run: `timeout 1800 maxima -b test_diophantine_solver.mac 2>&1 | tail -8`

Expected: `Results: 519 passed, 0 failed` (501 + 18 new). Every pre-existing assertion must still pass — this task is behaviour-preserving apart from the two `local_obstruction` results gaining a key.

- [ ] **Step 7: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "refactor: derive infinite_p from the conic class instead of ten literals

infinite_p was a literal written by whichever branch ran. That is how
items 10 and 14 got wrong values in opposite directions, and it meant an
elliptic solve that found nothing and one that found forty points reported
false for the same accidental reason.

%answer_infinite_p now decides it once from a case table over the conic
class, with each row carrying its justification. Three types decide by
class alone; two split internally on a named discriminator (xy-only on
M = de-bf, hyperbolic on which path ran), and both splits are invisible to
a solution count — x^2-y^2-15 is hyperbolic with 8 finite solutions.

Stating the rule rather than inferring it from the payload matters for the
branches that do not exist yet: a branch emitting the wrong shape now
contradicts a documented row instead of being believed.

Also fixes a silent contract hole: the local-obstruction early return
emitted no infinite_p key at all, and assoc returns false for an absent
key, so the right answer agreed with the accident. x^2-3y^2-2 and
3x^2+y^2-2 take that path and now carry the key; the tests assert
presence, since asserting the value passes today for the wrong reason.

Recorded as a HOUSE RULE in the file header so it does not regrow."
```

---

### Task 6: Close out items 10 and 14 in the TODO

Documentation only. No library or test changes.

**Files:**
- Modify: `docs/TODO.md` — items 10 and 14, and the file's opening caveat block

- [ ] **Step 1: Mark item 10 resolved**

In `docs/TODO.md`, change item 10's heading line and status paragraph. The heading becomes:

```markdown
## 10. xy-only degenerate factorization: infinitely many solutions reported as `[]` — RESOLVED
```

and replace its `**Status: open...**` paragraph with:

```markdown
**Resolved** by the `infinite_p` contract work
(`docs/superpowers/specs/2026-07-26-infinite-p-contract-design.md`,
implemented per
`docs/superpowers/plans/2026-07-26-infinite-p-contract-impl.md`).
`_solve_xy_only`'s `M = 0` branch now emits `_solve_linear`'s
`[fixed_v1, k]` / `[fixed_v2, k]` tags instead of a bespoke shape with an
English sentence in it, `%solve_diophantine_full`'s xy-only branch carries
`solution_form` when `M = 0`, and `solution_set` renders it. All three
reproducers below now return their families; `test_xy_lines_item10`
substitutes `t = −3…3` into every emitted family and checks the equation
vanishes, because a shape assertion cannot tell a correct family from a
plausible wrong one.

Two notes for the record. The struct was **already self-contradictory** —
`xy+x+y+1` reported `soluble = true` alongside a clean output of `[]` — so
this was slightly worse than filed. And the fix direction's claim that
`solution_set`'s existing clause would need "no new code" was half right:
the tag vocabulary is shared, but `_solve_linear` produces a *single* form
while `_solve_xy_only` produces a *list* of them, like the parabolic
branch, so a small clause that iterates was required.

The `infinite_p` question this item raised is settled by the case table in
the design doc, and by the HOUSE RULE now in `diophantine_solver.mac`'s
header. Item 14 was fixed with it, as this item asked.

The rest of this entry is the original report.
```

- [ ] **Step 2: Mark item 14 resolved**

Change item 14's heading to:

```markdown
## 14. A one-point solution set is reported as infinite, with a meaningless recurrence — RESOLVED
```

and replace its `**Status: open...**` paragraph with:

```markdown
**Resolved** with item 10, by the same work. `%solve_hyperbolic_legendre`
partitions its class representatives with the new `%orbit_degenerate_p` and
returns the finite shape when all of them are fixed points of their own
class map, so `x² − 1621y²` now returns `[[x = 0, y = 0]]` with
`infinite_p = false` and no recurrence at all. Pinned by
`test_degenerate_orbit_item14`, whose load-bearing assertion is the
**absence** of the `recurrence` key — `infinite_p` alone would pass on a
result that still carried the 78-digit matrix.

**The fix is smaller than this entry proposed**, because the two conditions
turned out to be one. "Seed is a fixed point of `(Pm, sh)`" and "`n = 0`"
are the same condition: `Pm` has determinant 1 and `|trace| > 2`, so 1 is
not an eigenvalue, `(I − Pm)v = sh` has the conic's centre as its unique
solution, and the centre lies on the conic exactly when `n` vanishes. So
the `n = 0` branch needed no special-casing — it produces the centre, the
partition classifies it as degenerate, and the finite shape falls out. A
mixed partition is a loud `error()`, since it would contradict that
derivation.

Both of this entry's "two things to decide" are settled: `infinite_p` is
now derived from a case table over the conic class rather than set by the
producing path, and a degenerate class is never emitted with a recurrence.

The rest of this entry is the original report.
```

- [ ] **Step 3: Update the file's opening caveat block**

In `docs/TODO.md`, the preamble paragraph beginning `> **Items 10–15 come from an ad-hoc test-case sweep**` names items 10 and 14 as open silent-wrong-answer defects. Replace its final two sentences — from `Two of them are silent wrong answers` through `whose entire solution set is one point).` — with:

```markdown
> Two of them were silent wrong answers on the *public* API and are now
> **both RESOLVED** together, since they were one defect seen from opposite
> sides: **item 10** (`solve_diophantine` returned `[]` for equations with
> infinitely many solutions) and **item 14** (`infinite_p = true` plus a
> recurrence for an equation whose entire solution set is one point).
> `infinite_p` is now derived from the equation's conic class — see the
> HOUSE RULE in `diophantine_solver.mac`'s header. **Item 9 remains the
> open silent-wrong-answer item; read it first.**
```

- [ ] **Step 4: Verify the suite is still green**

Run: `timeout 1800 maxima -b test_diophantine_solver.mac 2>&1 | tail -8`

Expected: `Results: 519 passed, 0 failed`. Nothing changed in the library, so this is a confirmation that the working tree is clean and complete.

- [ ] **Step 5: Commit**

```bash
git add docs/TODO.md
git commit -m "docs: TODO items 10 and 14 marked RESOLVED

Both were the same defect seen from opposite sides — infinite_p written by
whichever branch ran rather than derived from the answer — so they are
closed together, as item 10 asked.

Records the two ways the entries were wrong about their own fixes. Item
10's 'no new translation code needed' was half right: the tag vocabulary
is shared with the linear path, but _solve_xy_only returns a LIST of forms
like the parabolic branch, so a clause that iterates was required. Item
14's fix turned out smaller than proposed: fixed-point-of-(Pm,sh) and
n = 0 are the same condition, so the n = 0 branch needed no special-casing.

Also notes that item 10's struct was already self-contradictory
(soluble = true alongside a clean output of []), which the original report
did not catch, and updates the preamble so item 9 is named as the sole
remaining silent-wrong-answer item."
```

---

## Self-Review

**Spec coverage.** §1's rule table → Task 5's `%answer_infinite_p` plus `test_infinite_p_contract`. §1's "first clause is soluble → false" → Task 5 Step 3. §1's xy-only discriminator duplication → Tasks 4 and 5, each with a comment pointing at the other. §1's "who decides the hyperbolic row" → Task 5's hyperbolic clause reading `classes`, set up by Task 2. §1's insoluble-early-return hole → Task 5 Step 4. §1's file-header record → Task 5 Step 5. §2 in full → Tasks 1 and 2. §3 in full → Tasks 3 and 4. §4's consequences → Tasks 4 and 5 (the `soluble`/`infinite_p` contradiction resolves as a side effect of Task 4; the ten literals are enumerated in Task 5 Step 4). §4's "leave `%solve_hyperbolic_old_path` alone" → Global Constraints. §5's parabolic guard → Task 5's `%all_branches_constant`, with the "change no shape" decision honoured (nothing converts parabolic branches to points). §6's tests → Tasks 1–5. §7's out-of-scope list → Global Constraints.

**One spec correction, recorded in Task 4 and in the Task 6 TODO text:** §3's "no new translation code" is wrong; a small iterating clause in `solution_set` is required because `_solve_xy_only` returns a list of forms where `_solve_linear` returns one.

**Placeholder scan.** No TBD/TODO markers, no "add appropriate error handling", no "similar to Task N". Every code step carries the literal code. The one deliberately un-hunted case (§5's constant parabolic branch) is implemented and unit-tested directly rather than left as a note.

**Type consistency.** `%orbit_degenerate_p(seed, Pm, sh)` is defined in Task 1 and called in Task 2 with the same argument order and the same list-of-lists `Pm` convention. `%all_branches_constant(form)` and `%answer_infinite_p(type_str, payload, coeffs, soluble_p)` are defined and called only within Task 5, with matching arities. The tag symbols `fixed_v1`/`fixed_v2` produced in Task 3 are consumed in Task 4 under the same names, and are bare in both, per the Global Constraints.

**Running test counts.** 469 baseline → 475 (Task 1) → 484 (Task 2) → 488 (Task 3) → 501 (Task 4) → 519 (Task 5) → 519 (Task 6). Treat these as expected values to check against, not as targets to force: if a count is off, find out why before proceeding.
