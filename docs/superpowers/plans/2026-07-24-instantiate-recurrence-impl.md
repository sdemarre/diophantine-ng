# Instantiate Functions Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add two public functions to `diophantine_solver.mac` that materialise concrete integer points over an index range `i..j` from an infinite hyperbolic solution — one from the recurrence+seeds form, one from the closed form.

**Architecture:** Both live in a new "Section L" of `diophantine_solver.mac`, after the Section K closed-form generator. `diophantine_instantiate_recurrence` iterates the recurrence by repeated `subst` (Maxima does all arithmetic); `diophantine_instantiate_closed_form` substitutes concrete indices into the per-seed closed forms and `ratsimp`s each point. Both return one nested sublist per seed, points shaped `[v1 = a, v2 = b]`.

**Tech Stack:** Maxima (`branch_5_49_base`), tested via `test_diophantine_solver.mac`.

## Global Constraints

- `display2d : false` is already set at the top of the file; do not change it.
- Public functions take no `%` prefix; internal helpers take a leading `%` (existing convention). No new helpers are needed for this work.
- Point shape is `[v1 = a, v2 = b]` using the base variable symbols — matches the existing clean `solve_diophantine` output.
- Output is one nested sublist **per seed**, in seed order, mirroring `diophantine_closed_form`.
- Confirmed during design prototyping: `ratsimp` alone collapses the `sqrt(D)` terms in the closed form to plain integers — no `radcan` fallback is required.
- Reference equation for all tests: `x^2 - 3*y^2 - 1`. `solve_diophantine` returns recurrence `[x[n+1] = 12*y[n]+7*x[n], y[n+1] = 7*y[n]+4*x[n]]` and seeds `[[x=1,y=0],[x=-1,y=0],[x=2,y=1],[x=-2,y=-1]]` (this exact order).
- Run the full suite with: `maxima --very-quiet -b test_diophantine_solver.mac` (must end with `0 failed`).

---

### Task 1: `diophantine_instantiate_recurrence`

**Files:**
- Modify: `diophantine_solver.mac` — append Section L after Section K (after the `diophantine_closed_form` definition, currently ending near line 1606).
- Modify: `test_diophantine_solver.mac` — add a `test_instantiation()` function (near the other hyperbolic tests) and register it in `run_all_tests()`.

**Interfaces:**
- Consumes: the clean `solve_diophantine(eqn)` output for the infinite hyperbolic case, i.e. `[recurrence = [x[n+1] = ..., y[n+1] = ...], seeds = [[v1=a, v2=b], ...]]`.
- Produces: `diophantine_instantiate_recurrence(rec_sol, n, i, j)` → list with one sublist per seed; each sublist is `[[v1=a, v2=b], ...]` for indices `i..j` inclusive. Requires `0 <= i <= j` semantics (negative `i` raises an error). Seed is the index-0 point.

- [ ] **Step 1: Write the failing test**

Add this function to `test_diophantine_solver.mac` (place it just before `test_anchor_case()`):

```maxima
test_instantiation() := block([rec_sol, cf_sol, r, s, ok, orbit],
  print("--- Instantiation: recurrence + closed form ---"),

  rec_sol : solve_diophantine(x^2 - 3*y^2 - 1),

  /* full nested output, all 4 seeds, indices 0..2 — pins seed order and values */
  r : diophantine_instantiate_recurrence(rec_sol, n, 0, 2),
  check("instantiate_recurrence 0..2 (all seeds)",
        r,
        [[[x=1,y=0],[x=7,y=4],[x=97,y=56]],
         [[x=-1,y=0],[x=-7,y=-4],[x=-97,y=-56]],
         [[x=2,y=1],[x=26,y=15],[x=362,y=209]],
         [[x=-2,y=-1],[x=-26,y=-15],[x=-362,y=-209]]]),

  /* subrange 1..2 excludes the index-0 seed */
  r : diophantine_instantiate_recurrence(rec_sol, n, 1, 2),
  check("instantiate_recurrence 1..2 drops seed (first orbit)",
        r[1], [[x=7,y=4],[x=97,y=56]]),

  /* i > j -> empty sublist per seed */
  r : diophantine_instantiate_recurrence(rec_sol, n, 2, 1),
  check_bool("instantiate_recurrence i>j -> empty orbits",
             is(r[1] = []) and is(r[3] = [])),

  /* negative start index errors (backward iteration deferred) */
  check_bool("instantiate_recurrence negative i errors",
             errcatch(diophantine_instantiate_recurrence(rec_sol, n, -1, 2)) = []),

  /* bad input (not a recurrence result) errors */
  check_bool("instantiate_recurrence bad input errors",
             errcatch(diophantine_instantiate_recurrence([[x=1,y=0]], n, 0, 2)) = []),

  /* every produced point satisfies x^2 - 3y^2 = 1 */
  r : diophantine_instantiate_recurrence(rec_sol, n, 0, 3),
  ok : true,
  for orbit in r do
    for s in orbit do
      if rhs(s[1])^2 - 3*rhs(s[2])^2 # 1 then ok : false,
  check_bool("instantiate_recurrence: all points satisfy equation", ok),

  print("")
)$
```

Register it in `run_all_tests()` by adding `test_instantiation(),` to the call list (e.g. immediately after `test_clean_output(),`).

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E 'instantiate_recurrence|failed'`
Expected: FAILs / errors because `diophantine_instantiate_recurrence` is undefined.

- [ ] **Step 3: Write minimal implementation**

Append to `diophantine_solver.mac` after the `diophantine_closed_form` definition:

```maxima
/* ================================================================ */
/* Section L: Instantiation of infinite hyperbolic solutions        */
/* ================================================================ */
/*
 * diophantine_instantiate_recurrence(rec_sol, n, i, j) walks the
 * recurrence+seeds description of an infinite hyperbolic family and
 * returns the concrete integer points for indices i..j (inclusive),
 * one nested sublist per seed. The seed is the index-0 point.
 *
 * Arithmetic is delegated to Maxima's substitution engine: at index k
 * we compute the next point as subst(current, subst(n = k, recurrence)),
 * where `current` holds [v1[k] = a, v2[k] = b].
 *
 * Positive-only this iteration: requires 0 <= i <= j. Negative i (the
 * backward orbit, obtained by inverting the unit matrix) is deferred.
 */
diophantine_instantiate_recurrence(rec_sol, n, i, j) := block(
  [rec, seeds, v1, v2, out, sd, seed0, cur, k, pts],
  rec   : assoc(recurrence, rec_sol),
  seeds : assoc(seeds, rec_sol),
  if rec = false or seeds = false then
    error("diophantine_instantiate_recurrence: expected an infinite hyperbolic ",
          "result with `recurrence` and `seeds` fields; got: ", rec_sol),
  if not integerp(i) or not integerp(j) then
    error("diophantine_instantiate_recurrence: i and j must be integers; got: ",
          i, " ", j),
  if i < 0 then
    error("diophantine_instantiate_recurrence: negative start index not supported ",
          "(backward iteration deferred); got i = ", i),
  v1 : op(lhs(rec[1])),  v2 : op(lhs(rec[2])),
  out : [],
  for sd in seeds do (
    seed0 : subst([v1 = v1[0], v2 = v2[0]], sd),  /* [x=2,y=1] -> [x[0]=2,y[0]=1] */
    cur : seed0,
    pts : [],
    if 0 >= i and 0 <= j then
      pts : endcons([v1 = rhs(cur[1]), v2 = rhs(cur[2])], pts),
    for k : 0 thru j - 1 do (
      cur : subst(cur, subst(n = k, rec)),        /* -> [x[k+1]=.., y[k+1]=..] */
      if k + 1 >= i and k + 1 <= j then
        pts : endcons([v1 = rhs(cur[1]), v2 = rhs(cur[2])], pts)
    ),
    out : endcons(pts, out)
  ),
  out
)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E 'instantiate_recurrence|failed'`
Expected: all `instantiate_recurrence` checks PASS; suite still ends with `0 failed`.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: diophantine_instantiate_recurrence — iterate recurrence over i..j per seed"
```

---

### Task 2: `diophantine_instantiate_closed_form`

**Files:**
- Modify: `diophantine_solver.mac` — append to Section L, after `diophantine_instantiate_recurrence`.
- Modify: `test_diophantine_solver.mac` — extend `test_instantiation()` with the closed-form checks.

**Interfaces:**
- Consumes: the `diophantine_closed_form(rec_sol)` output — a list of per-seed `[v1 = f(n), v2 = g(n)]`.
- Produces: `diophantine_instantiate_closed_form(cf_sol, n, i, j)` → list with one sublist per seed; each sublist is `[[v1=a, v2=b], ...]` for indices `i..j` inclusive, each value `ratsimp`'d to a plain integer. Negative indices are allowed (backward orbit).

- [ ] **Step 1: Write the failing test**

Extend `test_instantiation()` — insert these checks just before its final `print("")`:

```maxima
  /* closed form */
  cf_sol : diophantine_closed_form(rec_sol),

  /* closed form 0..2 matches recurrence 0..2 exactly (ratsimp collapses radicals) */
  check("instantiate_closed_form 0..2 == recurrence 0..2",
        diophantine_instantiate_closed_form(cf_sol, n, 0, 2),
        diophantine_instantiate_recurrence(rec_sol, n, 0, 2)),

  /* negative indices supported for the closed form (backward orbit) */
  r : diophantine_instantiate_closed_form(cf_sol, n, -2, 2),
  check("instantiate_closed_form -2..2 (first orbit)",
        r[1],
        [[x=97,y=-56],[x=7,y=-4],[x=1,y=0],[x=7,y=4],[x=97,y=56]]),

  /* bad input (not a list of closed forms) errors */
  check_bool("instantiate_closed_form bad input errors",
             errcatch(diophantine_instantiate_closed_form([], n, 0, 2)) = []),

  /* every closed-form point satisfies the equation, including n<0 */
  ok : true,
  for orbit in r do
    for s in orbit do
      if rhs(s[1])^2 - 3*rhs(s[2])^2 # 1 then ok : false,
  check_bool("instantiate_closed_form: all points (incl n<0) satisfy equation", ok),
```

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E 'instantiate_closed_form|failed'`
Expected: FAILs / errors because `diophantine_instantiate_closed_form` is undefined.

- [ ] **Step 3: Write minimal implementation**

Append to Section L in `diophantine_solver.mac`, after `diophantine_instantiate_recurrence`:

```maxima
/*
 * diophantine_instantiate_closed_form(cf_sol, n, i, j) substitutes each
 * concrete index k in i..j into the per-seed closed forms produced by
 * diophantine_closed_form, ratsimp-ing every value to a plain integer.
 * Returns one nested sublist per seed. `n` is the index symbol appearing
 * in the closed form (n by default). Negative indices are allowed and
 * walk the backward orbit.
 */
diophantine_instantiate_closed_form(cf_sol, n, i, j) := block(
  [out, entry, pts, k, xe, ye],
  if not listp(cf_sol) or cf_sol = [] then
    error("diophantine_instantiate_closed_form: expected a non-empty list of ",
          "per-seed [v1 = f(n), v2 = g(n)] closed forms; got: ", cf_sol),
  if not integerp(i) or not integerp(j) then
    error("diophantine_instantiate_closed_form: i and j must be integers; got: ",
          i, " ", j),
  out : [],
  for entry in cf_sol do (
    pts : [],
    for k : i thru j do (
      xe : ratsimp(subst(n = k, rhs(entry[1]))),
      ye : ratsimp(subst(n = k, rhs(entry[2]))),
      pts : endcons([lhs(entry[1]) = xe, lhs(entry[2]) = ye], pts)
    ),
    out : endcons(pts, out)
  ),
  out
)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E 'instantiate_closed_form|Results'`
Expected: all `instantiate_closed_form` checks PASS; final line reports `0 failed`.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: diophantine_instantiate_closed_form — evaluate closed form over i..j per seed"
```

---

### Task 3: Documentation

**Files:**
- Modify: `diophantine_solver.mac` — the Public API comment block at the top (currently lines 5–13).
- Modify: `README.md` — the public-API table and the hyperbolic examples section.

**Interfaces:**
- Consumes: the two functions from Tasks 1–2 (final signatures and behavior).
- Produces: no code; documentation only.

- [ ] **Step 1: Update the API comment block in `diophantine_solver.mac`**

In the header comment's `Public API:` list, add two lines after the `diophantine_closed_form(sol)` line:

```
 *   diophantine_instantiate_recurrence(rec_sol,n,i,j) — points x,y for index i..j per seed
 *   diophantine_instantiate_closed_form(cf_sol,n,i,j) — same, from the closed form (allows n<0)
```

- [ ] **Step 2: Update `README.md` public-API table**

Add two rows to the API table, after the `diophantine_closed_form(sol)` row:

```markdown
| `diophantine_instantiate_recurrence(rec_sol, n, i, j)` | Concrete points for indices `i..j`, one list per seed, by iterating the recurrence (`0 ≤ i ≤ j`). |
| `diophantine_instantiate_closed_form(cf_sol, n, i, j)` | Same, evaluated from the closed form; negative indices allowed (backward orbit). |
```

- [ ] **Step 3: Add a README example subsection**

After the "Explicit closed form for the infinite case" example, add:

````markdown
### Materialising concrete points

Turn an infinite hyperbolic family into actual solutions over an index range.
Both functions return one sublist per seed; the seed is the index-0 point.

```maxima
sol : solve_diophantine(x^2 - 3*y^2 - 1)$

/* iterate the recurrence for indices 0..2 (first seed's orbit shown) */
diophantine_instantiate_recurrence(sol, n, 0, 2);
  =>  [ [[x=1, y=0], [x=7, y=4], [x=97, y=56]], ... one list per seed ... ]

/* the closed form gives the same points, and also accepts negative indices */
cf : diophantine_closed_form(sol)$
diophantine_instantiate_closed_form(cf, n, -2, 2);
  =>  [ [[x=97, y=-56], [x=7, y=-4], [x=1, y=0], [x=7, y=4], [x=97, y=56]], ... ]
```

`diophantine_instantiate_recurrence` requires `0 ≤ i ≤ j` (backward iteration is
not yet supported); `diophantine_instantiate_closed_form` accepts negative
indices, walking the orbit backward.
````

- [ ] **Step 4: Verify docs match behavior**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -3`
Expected: `0 failed` (docs change nothing, but confirm the suite is still green). Manually confirm the README example outputs match the pinned values above.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac README.md
git commit -m "docs: document diophantine_instantiate_recurrence/closed_form"
```

---

## Self-Review

**Spec coverage:**
- `diophantine_instantiate_recurrence` (subst-driven, positive-only guard, per-seed) → Task 1. ✓
- `diophantine_instantiate_closed_form` (subst + ratsimp, negatives allowed, per-seed) → Task 2. ✓
- Output shape `[v1=a, v2=b]`, nested per seed → both tasks. ✓
- Error handling (bad input, negative i) → Tasks 1 & 2 tests + implementations. ✓
- Tests driven off `x^2 - 3*y^2 - 1` with pinned values, subrange, i>j, negatives, equation-satisfaction → Tasks 1 & 2. ✓
- Documentation (README + API comment) → Task 3. ✓
- `ratsimp` sufficiency verified during design → encoded as Global Constraint and the `0..2 == recurrence` cross-check test. ✓

**Placeholder scan:** No TBD/TODO; all code and expected values are concrete and were produced by a verified prototype run.

**Type consistency:** `diophantine_instantiate_recurrence` / `diophantine_instantiate_closed_form` names and their `(sol, n, i, j)` signatures are identical across plan, tests, docs, and implementations. Output is `[[[v1=a,v2=b],...], ...]` everywhere.
