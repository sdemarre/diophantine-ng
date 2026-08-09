# linear_diophantine_conditions Implementation Plan

> **⚠️ THIS PLAN HAS BEEN OVERRULED IN ELEVEN PLACES. It is now a historical
> document — do not treat its code as the specification of what was built.**
>
> The plan was written before the module existed. During execution, eleven of
> its instructions were measured to be wrong — including one that would have
> shipped a wrong answer: the status ladder it prescribes lets `'exhausted`
> collapse into `'none`, so the module would claim "the reals allow it,
> integrality killed it" for systems that merely outran their budget.
>
> **Every ruling, with the measurement behind it, is in
> [`2026-08-09-linear-diophantine-conditions-rulings.md`](2026-08-09-linear-diophantine-conditions-rulings.md).
> Read that file first; where it and this plan disagree, it governs.**
>
> Two of the rulings are project-wide and touch every task below: `ev()` is
> banned in this module, and logical connectives in formulas use `%and` / `%or`
> from `to_poly_solve`, never Maxima's `and` / `or`, which evaluate their
> operands through `is` and collapse to booleans.
>
> The design spec was corrected in place, so it and the code agree. This plan
> was deliberately left as written, to preserve the record of what was intended.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Given a solved linear Diophantine system `xi = <affine expression in free integer parameters %zi>`, report which integer values of the `%zi` make every `xi` satisfy a set of conditions (positivity by default).

**Architecture:** qepcad does real quantifier elimination in k subprocess calls — level `i` projects onto the first `i` free variables, existentially quantifying the rest — yielding a cylindrical stack of quantifier-free formulas. Maxima then walks that stack for integer points using exact rational arithmetic. Integrality is what usually decides the answer and qepcad cannot express it, so the split is essential rather than cosmetic.

**Read this before Task 5.** A single all-free qepcad call is **not** sufficient, though it looks like it should be. The full-region formula for system 2 omits the upper bound on `%z1` because that bound is implied by the two `%z2` atoms being jointly satisfiable. A walk over it enumerates upward until the budget dies and reports `'exhausted`; the correct answer, `'finite` with five candidates, appears only in the level-1 projection. Measured, both:

```
full region (2 free):  v1 - 1811845 > 0 /\ 64 v2 + ... > 0 /\ 31 v2 + ... < 0
level 1 (1 free):      v1 - 1811845 > 0 /\ 21 v1 - 38048867 < 0
```

**Tech Stack:** Maxima 5.49 / SBCL, `stringproc` package, qepcad B 1.74 invoked via `system()`.

## Global Constraints

- Spec: `docs/superpowers/specs/2026-08-09-linear-diophantine-conditions-design.md`. Read it before starting.
- **Default branch is `master`. There is no `main`.** There is no remote; `git push` has nothing to push to.
- `diophantine_solver.mac` and `test_diophantine_solver.mac` are **untouched by every task in this plan**. The existing 48-second gate keeps its exact current cost and gains no dependency on an external binary.
- **House rule — symbols used as DATA are quoted on both sides.** Write `assoc('status, r)` and `['status = s]`, never the bare forms. Maxima block locals are dynamically scoped, so a bare data symbol means whatever the caller last bound it to. This is items 16 and 18 in `docs/TODO.md`.
- Internal helpers are prefixed `%ldc_`, matching the existing `%pqa_`/`%form_` convention.
- **All arithmetic in the integer walk is exact rationals. No floats anywhere.** Coefficients reach `3264047429229` in the test corpus.
- **An error never degrades into `'none`.** "I could not tell" and "there is provably no solution" are different answers.
- Suite gate line is `Results: <n> passed, <m> failed`, matching the existing harness.
- Run the new suite with: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`

## File Structure

| File | Responsibility |
|---|---|
| `linear_diophantine_conditions.mac` | The whole module. One file, matching the project's existing single-file convention. |
| `test_linear_diophantine_conditions.mac` | Its suite. A second gate command, separate from the existing one. |

---

### Task 1: Test harness and qepcad probe

**Files:**
- Create: `linear_diophantine_conditions.mac`
- Create: `test_linear_diophantine_conditions.mac`

**Interfaces:**
- Consumes: nothing.
- Produces: `%ldc_qepcad_available()` → `true`/`false`, memoised in the global `%ldc_qepcad_probe`. Test harness globals `tests_passed`, `tests_failed`, `tests_skipped` and the assertions `check(name, actual, expected)`, `check_bool(name, actual)`, `skip(name)`.

- [ ] **Step 1: Write the failing test**

Create `test_linear_diophantine_conditions.mac`:

```maxima
/* Test harness for linear_diophantine_conditions.mac */
display2d : false$
load("linear_diophantine_conditions.mac")$

tests_passed : 0$
tests_failed : 0$
tests_skipped : 0$

check(test_name, actual, expected) := block(
  if actual = expected then (
    tests_passed : tests_passed + 1,
    print("  PASS: ", test_name)
  ) else (
    tests_failed : tests_failed + 1,
    print("  FAIL: ", test_name),
    print("    expected: ", expected),
    print("    actual:   ", actual)
  ),
  true
)$

/* Three-way dispatch through `is`, per item 19: prederror defaults to false,
   so a bare `if actual then ... else ...` on a non-boolean takes NEITHER
   branch and the assertion vanishes with no PASS, no FAIL and no counter
   movement. */
check_bool(test_name, actual) := block([v],
  v : is(actual),
  if v = true then (
    tests_passed : tests_passed + 1,
    print("  PASS: ", test_name)
  ) elseif v = false then (
    tests_failed : tests_failed + 1,
    print("  FAIL: ", test_name)
  ) else (
    tests_failed : tests_failed + 1,
    print("  FAIL (non-boolean): ", test_name),
    print("    actual:   ", actual)
  ),
  true
)$

skip(test_name) := block(
  tests_skipped : tests_skipped + 1,
  print("  SKIP: ", test_name, " (qepcad not available)"),
  true
)$

test_probe() := block(
  print("Task 1: qepcad probe"),
  check_bool("probe returns a boolean",
             %ldc_qepcad_available() = true or %ldc_qepcad_available() = false),
  check_bool("probe is memoised after the first call",
             %ldc_qepcad_probe # 'unknown)
)$

run_all_tests() := block(
  test_probe(),
  print(""),
  print("========================================"),
  print("Results: ", tests_passed, " passed, ", tests_failed, " failed"),
  print("Skipped: ", tests_skipped),
  print("========================================"),
  tests_failed = 0
)$

run_all_tests();
quit();
```

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: FAIL — the load of `linear_diophantine_conditions.mac` errors because the file does not exist. No `Results:` line is printed.

- [ ] **Step 3: Write minimal implementation**

Create `linear_diophantine_conditions.mac`:

```maxima
/* linear_diophantine_conditions.mac
 *
 * Given a SOLVED linear Diophantine system
 *     [x1 = <affine in %z1,%z2,...>, x2 = ..., ...]
 * report which INTEGER values of the free parameters make every xi satisfy a
 * set of conditions -- by default, strict positivity.
 *
 * Public API:
 *   linear_diophantine_conditions(eqns)              -- all xi > 0
 *   linear_diophantine_conditions(eqns, conds)       -- explicit conditions
 *   linear_diophantine_conditions(eqns, conds, opts) -- ... with options
 *
 * The reserved symbol %all stands for every non-free variable:
 *   linear_diophantine_conditions(eqns, [%all < 0])
 *
 * Design: docs/superpowers/specs/2026-08-09-linear-diophantine-conditions-design.md
 *
 * HOUSE RULE (items 16/18): symbols used as DATA are quoted on both sides.
 * Maxima block locals are dynamically scoped, so a bare data symbol means
 * whatever the caller last bound it to.
 */

load(stringproc)$

/* ------------------------------------------------------------------
 * qepcad availability
 * ------------------------------------------------------------------ */

%ldc_qepcad_probe : 'unknown$

/* True iff a qepcad binary is on PATH.  Probed once and cached: the whole
   suite would otherwise pay a subprocess per assertion. */
%ldc_qepcad_available() := block([rcfile, st, line],
  if %ldc_qepcad_probe # 'unknown then return(%ldc_qepcad_probe),
  rcfile : sconcat(maxima_tempdir, "/ldc_probe_", string(random(10^9)), ".rc"),
  system(sconcat("command -v qepcad > /dev/null 2>&1; echo $? > ", rcfile)),
  st : openr(rcfile),
  line : readline(st),
  close(st),
  system(sconcat("rm -f ", rcfile)),
  %ldc_qepcad_probe : is(parse_string(line) = 0),
  %ldc_qepcad_probe)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: PASS on both assertions, ending `Results: 2 passed, 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add linear_diophantine_conditions.mac test_linear_diophantine_conditions.mac
git commit -m "feat: test harness and qepcad probe for linear_diophantine_conditions"
```

---

### Task 2: qepcad output reader

The only parser in the module. It exists because qepcad answers as text. **This code is already verified working** — the tokenizer rule below was arrived at by measurement, not guesswork.

**Files:**
- Modify: `linear_diophantine_conditions.mac`
- Test: `test_linear_diophantine_conditions.mac`

**Interfaces:**
- Consumes: nothing from Task 1.
- Produces: `%ldc_read(str)` → `true`, `false`, or a Maxima expression built from `and`/`or` over relations. Helpers `%ldc_operand_p(tok)`, `%ldc_join(toks)`.

- [ ] **Step 1: Write the failing test**

Add to `test_linear_diophantine_conditions.mac`, before `run_all_tests`:

```maxima
test_reader() := block(
  print("Task 2: qepcad output reader"),
  check("TRUE",  %ldc_read("TRUE"),  true),
  check("FALSE", %ldc_read("FALSE"), false),
  check("juxtaposition and conjunction",
        %ldc_read("11 z1 + 8 > 0 /\\ 3 z1 + 2 < 0"),
        (11*z1 + 8 > 0) and (3*z1 + 2 < 0)),
  check("three conjuncts survive",
        length(args(%ldc_read(
          "z1 - 1811845 > 0 /\\ 64 z2 + 1801499 z1 - 3264047429229 > 0 /\\ 31 z2 + 872606 z1 - 1581031891236 < 0"))),
        3),
  check("big coefficient is exact",
        %ldc_read("92 z2 - 2913 > 0"),
        92*z2 - 2913 > 0),
  check("brackets, /= and \\/",
        %ldc_read("[ d1 /= 0 \\/ d2 >= 0 ]"),
        (d1 # 0) or (d2 >= 0)),
  check("nested brackets",
        %ldc_read("[a > 0 /\\ b < 0] \\/ [c >= 0]"),
        ((a > 0) and (b < 0)) or (c >= 0)),
  check("leading/trailing whitespace tolerated",
        %ldc_read("   11 z1 + 8 > 0   "),
        11*z1 + 8 > 0)
)$
```

and add `test_reader(),` as the second line of `run_all_tests`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: the run dies with `%ldc_read` undefined — no `Results:` line at all. That is itself the signal; a Maxima batch run can abort mid-way.

- [ ] **Step 3: Write minimal implementation**

Append to `linear_diophantine_conditions.mac`:

```maxima
/* ------------------------------------------------------------------
 * [3] Reading qepcad's answer
 *
 * The ONLY parser in the module.  qepcad writes multiplication as
 * juxtaposition ("11 z1"), uses /\ and \/ for the connectives, /= for
 * not-equal, and [ ] for grouping -- which is list syntax in Maxima.
 * ------------------------------------------------------------------ */

/* A token is an OPERAND (number or identifier) iff every character is
   alphanumeric or underscore.  "and"/"or" pass that test but are operators,
   so they are excluded BY NAME -- without that exclusion "0" followed by
   "and" looks like two adjacent operands and the joiner emits "0*and". */
%ldc_operand_p(tok) := block([i, n, c, ok],
  if tok = "and" or tok = "or" then return(false),
  n : slength(tok),
  if n = 0 then return(false),
  ok : true,
  for i : 1 thru n do (
    c : charat(tok, i),
    if not (digitcharp(c) or alphacharp(c) or c = "_") then ok : false ),
  ok)$

/* Re-insert the "*" between adjacent operand tokens; space everywhere else. */
%ldc_join(toks) := block([acc, i, t],
  if emptyp(toks) then return(""),
  acc : first(toks),
  for i : 2 thru length(toks) do (
    t : toks[i],
    if %ldc_operand_p(toks[i-1]) and %ldc_operand_p(t)
      then acc : sconcat(acc, "*", t)
      else acc : sconcat(acc, " ", t) ),
  acc)$

/* Pad a delimiter with spaces so splitting on whitespace isolates it. */
%ldc_pad(s, d) := ssubst(sconcat(" ", d, " "), d, s)$

%ldc_read(str) := block([s, toks],
  s : strim(" ", str),
  if s = "TRUE"  then return(true),
  if s = "FALSE" then return(false),
  s : ssubst("(", "[", s),
  s : ssubst(")", "]", s),
  s : %ldc_pad(s, "("),
  s : %ldc_pad(s, ")"),
  toks : delete("", split(s, " ")),
  toks : map(lambda([t],
               if t = "/\\" then "and"
               elseif t = "\\/" then "or"
               elseif t = "/=" then "#"
               else t), toks),
  parse_string(%ldc_join(toks)))$
```

Note `delete`, not `sremove` — `sremove` takes two strings and errors on a list. `split` already collapses runs of spaces.

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: `Results: 10 passed, 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add linear_diophantine_conditions.mac test_linear_diophantine_conditions.mac
git commit -m "feat: qepcad output reader"
```

---

### Task 3: Variable derivation and %all expansion

**Files:**
- Modify: `linear_diophantine_conditions.mac`
- Test: `test_linear_diophantine_conditions.mac`

**Interfaces:**
- Consumes: nothing.
- Produces:
  - `%ldc_nonfree(eqns)` → list of left-hand sides, in equation order.
  - `%ldc_free(eqns)` → sorted list of free variables.
  - `%ldc_expand(conds, nonfree)` → condition list with `%all` expanded.
  - `%ldc_check_input(eqns, conds)` → `false` if fine, else `['error, reason, detail]`.

- [ ] **Step 1: Write the failing test**

```maxima
%ldc_t_sys1 : [x1 = 92*%z2 + 3444*%z1 - 617,
               x2 = -3*%z2 - 114*%z1 + 25,
               x4 = -12*%z2 - 450*%z1 + 80,
               x5 = -3*%z1 - 2,
               x3 = 11*%z1 + 8]$

test_vars_and_all() := block(
  print("Task 3: variable derivation and %all expansion"),
  check("non-free variables in equation order",
        %ldc_nonfree(%ldc_t_sys1), [x1, x2, x4, x5, x3]),
  check("free variables sorted",
        %ldc_free(%ldc_t_sys1), [%z1, %z2]),
  check("free vars sorted independently of writing order",
        %ldc_free([a = %z9*3 + %z2, b = %z1]), [%z1, %z2, %z9]),
  check("%all expands to one condition per non-free variable",
        %ldc_expand([%all > 0], [x1, x2]), [x1 > 0, x2 > 0]),
  check("%all works for every relation",
        %ldc_expand([%all <= 0], [x1, x2]), [x1 <= 0, x2 <= 0]),
  check("%all composes with specific conditions",
        %ldc_expand([%all < 0, x1 > 100], [x1, x2]),
        [x1 < 0, x2 < 0, x1 > 100]),
  check("conditions without %all pass through",
        %ldc_expand([x1 > 100], [x1, x2]), [x1 > 100]),
  check("%all on a right-hand side is an error",
        first(%ldc_check_input(%ldc_t_sys1, [x1 > %all])), 'error),
  check("%all misuse names the reason",
        second(%ldc_check_input(%ldc_t_sys1, [x1 > %all])), 'all_misuse),
  check("unknown symbol in a condition is an error",
        second(%ldc_check_input(%ldc_t_sys1, [zzz > 0])), 'unknown_symbol),
  check("lhs symbol inside an rhs is an error",
        second(%ldc_check_input([x1 = %z1, x2 = x1 + 1], [])), 'lhs_in_rhs),
  check("nonlinear rhs is an error",
        second(%ldc_check_input([x1 = %z1^2], [])), 'nonlinear),
  check("well-formed input passes", %ldc_check_input(%ldc_t_sys1, []), false)
)$
```

Add `test_vars_and_all(),` to `run_all_tests`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: run aborts with `%ldc_nonfree` undefined; no `Results:` line.

- [ ] **Step 3: Write minimal implementation**

```maxima
/* ------------------------------------------------------------------
 * [1a] Deriving the variables, and expanding %all
 * ------------------------------------------------------------------ */

%ldc_nonfree(eqns) := map(lhs, eqns)$

/* Free variables are sorted, NOT taken in order of appearance: Maxima
   canonicalises terms before anything can observe them, and listofvars
   returns a structural order -- measured, listofvars([%z9*3 + %z2, %z1])
   gives [%z2, %z9, %z1].  Sorting is stable against how the caller wrote
   the equations.  The order is the qepcad projection order, so it decides
   the shape of the enumeration tree; it must be deterministic. */
%ldc_free(eqns) := block([nf, vs],
  nf : %ldc_nonfree(eqns),
  vs : listofvars(map(rhs, eqns)),
  sort(listify(setdifference(setify(vs), setify(nf)))))$

/* %all REL expr  ->  one condition per non-free variable. */
%ldc_expand(conds, nonfree) := block([out],
  out : [],
  for c in conds do
    if not atom(c) and not freeof('%all, lhs(c)) and lhs(c) = '%all
      then out : append(out, map(lambda([v], apply(op(c), [v, rhs(c)])), nonfree))
      else out : endcons(c, out),
  out)$

/* Returns false when the input is well formed, else ['error, reason, detail]. */
%ldc_check_input(eqns, conds) := block([nf, fv, known, bad, d],
  nf : %ldc_nonfree(eqns),
  /* an lhs symbol occurring inside any rhs */
  for e in eqns do
    for v in listofvars(rhs(e)) do
      if member(v, nf) then return(0),
  bad : false,
  for e in eqns do
    for v in listofvars(rhs(e)) do
      if member(v, nf) then bad : v,
  if bad # false then return(['error, 'lhs_in_rhs, bad]),
  fv : %ldc_free(eqns),
  /* every rhs must be affine in every free variable */
  for e in eqns do
    for v in fv do (
      d : hipow(expand(rhs(e)), v),
      if d > 1 then return(0) ),
  bad : false,
  for e in eqns do
    for v in fv do
      if hipow(expand(rhs(e)), v) > 1 then bad : e,
  if bad # false then return(['error, 'nonlinear, bad]),
  /* %all may appear only as a condition's left-hand side */
  for c in conds do
    if not atom(c) and not freeof('%all, rhs(c)) then
      return(0),
  bad : false,
  for c in conds do
    if atom(c) then bad : c
    elseif not freeof('%all, rhs(c)) then bad : c,
  if bad # false then return(['error, 'all_misuse, bad]),
  /* conditions may name only non-free variables and %all */
  known : append(nf, ['%all]),
  bad : false,
  for c in %ldc_expand(conds, nf) do
    for v in listofvars(c) do
      if not member(v, known) then bad : v,
  if bad # false then return(['error, 'unknown_symbol, bad]),
  false)$
```

Note the doubled loops: Maxima's `return` inside a `for` exits only that loop, so a single pass cannot both detect and report. Each check therefore scans once to decide and once to capture the offender. This is deliberate and matches how the existing library handles the same restriction.

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: `Results: 23 passed, 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add linear_diophantine_conditions.mac test_linear_diophantine_conditions.mac
git commit -m "feat: variable derivation, %all expansion, input validation"
```

---

### Task 4: Normalisation to integer-coefficient atoms

**Files:**
- Modify: `linear_diophantine_conditions.mac`
- Test: `test_linear_diophantine_conditions.mac`

**Interfaces:**
- Consumes: `%ldc_expand` from Task 3.
- Produces: `%ldc_atoms(eqns, conds)` → list of Maxima relations of the form `e > 0`, `e >= 0`, `e = 0` or `e # 0`, where `e` is a linear expression in the free variables with **integer** coefficients.

- [ ] **Step 1: Write the failing test**

```maxima
test_normalise() := block([a],
  print("Task 4: normalisation"),
  check("x > 0 substitutes the rhs",
        %ldc_atoms([x1 = 11*%z1 + 8], [x1 > 0]), [11*%z1 + 8 > 0]),
  check("< is flipped to >",
        %ldc_atoms([x1 = %z1], [x1 < 0]), [-%z1 > 0]),
  check("<= is flipped to >=",
        %ldc_atoms([x1 = %z1], [x1 <= 0]), [-%z1 >= 0]),
  check("a non-zero bound is moved left",
        %ldc_atoms([x1 = %z1], [x1 > 100]), [%z1 - 100 > 0]),
  check("denominators are cleared",
        %ldc_atoms([x1 = %z1/3 + 1/2], [x1 > 0]), [2*%z1 + 3 > 0]),
  check("equality is preserved",
        %ldc_atoms([x1 = %z1], [x1 = 5]), [%z1 - 5 = 0]),
  check("disequality is preserved",
        %ldc_atoms([x1 = %z1], [x1 # 5]), [%z1 - 5 # 0]),
  check("default conditions are positivity of all",
        %ldc_atoms([x1 = %z1, x2 = %z2], []), [%z1 > 0, %z2 > 0]),
  check("%all reaches normalisation",
        %ldc_atoms([x1 = %z1, x2 = %z2], [%all < 0]), [-%z1 > 0, -%z2 > 0])
)$
```

Add `test_normalise(),` to `run_all_tests`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: aborts with `%ldc_atoms` undefined.

- [ ] **Step 3: Write minimal implementation**

```maxima
/* ------------------------------------------------------------------
 * [1b] Normalising conditions to integer-coefficient atoms
 *
 * Every atom leaves here as  e REL 0  with REL in {>, >=, =, #} and e a
 * linear expression over the free variables with INTEGER coefficients.
 * qepcad wants integer coefficients; the walk wants a single canonical
 * shape so the bound arithmetic has one case per relation, not six.
 * ------------------------------------------------------------------ */

/* Multiply through by the lcm of the denominators of every coefficient. */
%ldc_clear_denoms(e) := block([d],
  d : lcm(denom(ratsimp(e))),
  if d = 0 then e else expand(ratsimp(e * denom(ratsimp(e)))))$

/* Any relation -> e REL 0 with REL in {>, >=, =, #}.  Used both on the
   caller's conditions and, in Task 6, on the relations qepcad hands back
   inside a level formula -- qepcad writes "< 0" freely and the walk's bound
   arithmetic handles only the four canonical relations. */
%ldc_norm_rel(c) := block([e, o],
  o : op(c),
  if o = ">" or o = ">=" or o = "=" or o = "#"
    then e : lhs(c) - rhs(c)
    else e : rhs(c) - lhs(c),
  if o = "<"  then o : ">",
  if o = "<=" then o : ">=",
  apply(o, [%ldc_clear_denoms(expand(e)), 0]))$

%ldc_atoms(eqns, conds) := block([nf, cs, out],
  nf  : %ldc_nonfree(eqns),
  cs  : if emptyp(conds) then [%all > 0] else conds,
  cs  : %ldc_expand(cs, nf),
  out : [],
  for c in cs do
    out : endcons(
      %ldc_norm_rel(apply(op(c), [expand(subst(eqns, lhs(c))),
                                  expand(subst(eqns, rhs(c)))])),
      out),
  out)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: `Results: 32 passed, 0 failed`.

If `%ldc_clear_denoms` mis-scales, the failing assertion will be the `2*%z1 + 3 > 0` one. `denom` of a sum in Maxima returns the denominator of the *combined* rational form after `ratsimp`, which is what this relies on; verify with `ratsimp(%z1/3 + 1/2)` returning `(2*%z1 + 3)/6` before debugging further.

- [ ] **Step 5: Commit**

```bash
git add linear_diophantine_conditions.mac test_linear_diophantine_conditions.mac
git commit -m "feat: normalise conditions to integer-coefficient atoms"
```

---

### Task 5: qepcad emitter and runner

**Files:**
- Modify: `linear_diophantine_conditions.mac`
- Test: `test_linear_diophantine_conditions.mac`

**Interfaces:**
- Consumes: `%ldc_read` (Task 2), `%ldc_qepcad_available` (Task 1).
- Produces:
  - `%ldc_emit_atom(atom, vars)` → string like `"3444 v1 + 92 v2 - 617 > 0"`.
  - `%ldc_emit_input(atoms, vars, nfree)` → full qepcad session string declaring the first `nfree` of `vars` as free and existentially quantifying the rest. `nfree = length(vars)` gives the unquantified full-region call.
  - `%ldc_run(input_str)` → `['ok, formula_string]` or `['fail, detail_string]`.

- [ ] **Step 1: Write the failing test**

```maxima
test_emit() := block([inp],
  print("Task 5: qepcad emitter"),
  check("coefficients are emitted, not stringified Maxima",
        %ldc_emit_atom(3444*%z1 + 92*%z2 - 617 > 0, [%z1, %z2]),
        "3444 v1 + 92 v2 - 617 > 0"),
  check("negative coefficients",
        %ldc_emit_atom(-3*%z1 - 2 > 0, [%z1]), "-3 v1 - 2 > 0"),
  check("zero coefficient is omitted",
        %ldc_emit_atom(11*%z1 + 8 > 0, [%z1, %z2]), "11 v1 + 8 > 0"),
  check(">= survives", %ldc_emit_atom(%z1 >= 0, [%z1]), "1 v1 >= 0"),
  check("# becomes /=", %ldc_emit_atom(%z1 # 0, [%z1]), "1 v1 /= 0"),
  inp : %ldc_emit_input([11*%z1 + 8 > 0], [%z1], 1),
  check_bool("input declares the variable list",
             ssearch("(v1)", inp) # false),
  check_bool("input ends with finish",
             ssearch("finish", inp) # false),
  check_bool("nfree < length(vars) emits a quantifier",
             ssearch("(E v2)", %ldc_emit_input([%z1 + %z2 > 0], [%z1, %z2], 1)) # false),
  check_bool("nfree = length(vars) emits no quantifier",
             ssearch("(E ", %ldc_emit_input([%z1 + %z2 > 0], [%z1, %z2], 2)) = false)
)$

test_run() := block([r, sys2],
  print("Task 5: qepcad runner"),
  if not %ldc_qepcad_available() then (
    skip("qepcad runner"), return(true) ),
  r : %ldc_run(%ldc_emit_input([11*%z1 + 8 > 0, -3*%z1 - 2 > 0], [%z1], 1)),
  check("runner succeeds", first(r), 'ok),
  check("region is the expected interval",
        %ldc_read(second(r)), (11*v1 + 8 > 0) and (3*v1 + 2 < 0)),
  /* THE CASE THAT JUSTIFIES k CALLS: the level-1 projection of system 2
     carries an upper bound on v1 that the full-region formula omits. */
  sys2 : [-4*%z2 - 112593*%z1 + 204001718688 > 0,
          64*%z2 + 1801499*%z1 - 3264047429229 > 0,
          -31*%z2 - 872606*%z1 + 1581031891236 > 0,
          6*%z1 - 10871070 > 0],
  r : %ldc_run(%ldc_emit_input(sys2, [%z1, %z2], 1)),
  check("level 1 bounds v1 on BOTH sides",
        %ldc_read(second(r)),
        (v1 - 1811845 > 0) and (21*v1 - 38048867 < 0))
)$
```

Add `test_emit(), test_run(),` to `run_all_tests`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: aborts with `%ldc_emit_atom` undefined.

- [ ] **Step 3: Write minimal implementation**

```maxima
/* ------------------------------------------------------------------
 * [2] Emitting qepcad input, and running it
 *
 * NO PARSING on the way out.  The input is already Maxima expressions and
 * every atom is linear, so coefficients come straight out with ratcoef and
 * the term list is printed directly.  string()-ing a Maxima expression and
 * repairing the syntax afterwards would have to cope with juxtaposition and
 * with "%" being illegal in a qepcad identifier.
 * ------------------------------------------------------------------ */

/* v -> "v<i>" where i is v's 1-based position in vars.  sublist_indices is
   used rather than ?position: the latter is a raw Lisp call whose argument
   conventions are not Maxima list semantics. */
%ldc_qname(vars, v) := block([ix],
  ix : sublist_indices(vars, lambda([w], is(w = v))),
  if emptyp(ix) then error("%ldc_qname: not a free variable", v),
  sconcat("v", string(first(ix))))$

%ldc_relstr(o) :=
  if o = ">"  then ">"
  elseif o = ">=" then ">="
  elseif o = "="  then "="
  elseif o = "#"  then "/="
  else error("%ldc_relstr: unexpected relation", o)$

%ldc_emit_atom(atom, vars) := block([e, s, c, k, first_term],
  e : lhs(atom),
  s : "",
  first_term : true,
  for v in vars do (
    c : ratcoef(e, v),
    if c # 0 then (
      if first_term then (
        s : sconcat(s, string(c), " ", %ldc_qname(vars, v)),
        first_term : false )
      else if c > 0
        then s : sconcat(s, " + ", string(c), " ", %ldc_qname(vars, v))
        else s : sconcat(s, " - ", string(-c), " ", %ldc_qname(vars, v)) ) ),
  k : subst(map(lambda([v], v = 0), vars), e),
  if k # 0 then (
    if first_term then (s : sconcat(s, string(k)), first_term : false)
    elseif k > 0 then s : sconcat(s, " + ", string(k))
    else s : sconcat(s, " - ", string(-k)) ),
  if first_term then s : "0",
  sconcat(s, " ", %ldc_relstr(op(atom)), " 0"))$

/* The first nfree of vars are free; the rest are existentially quantified.
   nfree = length(vars) is the full-region call.  qepcad requires free
   variables FIRST in the variable list, which the sorted order satisfies. */
%ldc_emit_input(atoms, vars, nfree) := block([vl, body, quant, tail],
  vl : simplode(map(lambda([v], %ldc_qname(vars, v)), vars), ","),
  tail : rest(vars, nfree),
  quant : simplode(
    map(lambda([v], sconcat("(E ", %ldc_qname(vars, v), ")")), tail), ""),
  body : simplode(map(lambda([a], %ldc_emit_atom(a, vars)), atoms), " /\\ "),
  sconcat("[generated by linear_diophantine_conditions]", ascii(10),
          "(", vl, ")", ascii(10),
          string(nfree), ascii(10),
          quant, "[ ", body, " ].", ascii(10),
          "finish", ascii(10)))$

/* The cylindrical stack: level i is the region projected onto z1..zi.
   Returns ['ok, [formula_1, ..., formula_k]] or ['fail, detail]. */
%ldc_levels(atoms, vars) := block([out, i, r, f, regmap],
  out : [],
  regmap : map(lambda([v], parse_string(%ldc_qname(vars, v)) = v), vars),
  for i : 1 thru length(vars) do (
    r : %ldc_run(%ldc_emit_input(atoms, vars, i)),
    if first(r) # 'ok then return(0),
    f : errcatch(%ldc_read(second(r))),
    if emptyp(f) then return(0),
    out : endcons(subst(regmap, first(f)), out) ),
  if length(out) # length(vars) then ['fail, "level projection failed"]
  else ['ok, out])$

/* Escalating cell space.  Measured: qepcad's default is 500000 cells and the
   largest test system used ~18000, so the default is tried first and the
   ladder exists only for inputs that outgrow it. */
%ldc_cell_ladder : [false, 8000000, 64000000]$

%ldc_run(input_str) := block(
  [tag, inf, outf, rcf, st, line, lines, rc, marker, formula, n, cmd, res],
  if not %ldc_qepcad_available() then return(['fail, "qepcad not found"]),
  tag  : sconcat(maxima_tempdir, "/ldc_", string(random(10^9))),
  inf  : sconcat(tag, ".qep"),
  outf : sconcat(tag, ".out"),
  rcf  : sconcat(tag, ".rc"),
  st : openw(inf), printf(st, "~a", input_str), close(st),
  res : ['fail, "not run"],
  for n in %ldc_cell_ladder do (
    cmd : if n = false then "qepcad" else sconcat("qepcad +N", string(n)),
    /* system() returns false, not an exit code -- measured -- so the status
       is round-tripped through a sentinel file. */
    system(sconcat(cmd, " < ", inf, " > ", outf, " 2>&1; echo $? > ", rcf)),
    st : openr(rcf), rc : parse_string(readline(st)), close(st),
    lines : [], st : openr(outf),
    while stringp(line : readline(st)) do lines : cons(line, lines),
    close(st),
    lines : reverse(lines),
    marker : false, formula : false,
    for l in lines do
      if marker = true and formula = false and strim(" ", l) # ""
        then formula : strim(" ", l)
        elseif ssearch("equivalent quantifier-free", l) # false
          then marker : true,
    /* Both signals are required: exit status alone is not known to be
       reliable across every qepcad failure mode, and the marker alone would
       accept a truncated run. */
    if rc = 0 and marker = true and formula # false then (
      res : ['ok, formula],
      return(0) )
    else res : ['fail, simplode(lines, ascii(10))] ),
  system(sconcat("rm -f ", inf, " ", outf, " ", rcf)),
  res)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: all emitter assertions pass; the runner assertions pass when qepcad is present, or report `SKIP` when it is not. Verify by hand that the emitted text matches what was measured to work:

```
[generated by linear_diophantine_conditions]
(v1)
1
[ 11 v1 + 8 > 0 /\ -3 v1 - 2 > 0 ].
finish
```

- [ ] **Step 5: Commit**

```bash
git add linear_diophantine_conditions.mac test_linear_diophantine_conditions.mac
git commit -m "feat: qepcad input emitter and subprocess runner"
```

---

### Task 6: The integer walk

The module's correctness rests here, not on qepcad. **The most likely defect in the whole module is the strict/non-strict floor-ceiling boundary, and the second most likely is a negative divisor failing to flip an inequality.** Both are tested directly rather than only through end-to-end runs.

**Files:**
- Modify: `linear_diophantine_conditions.mac`
- Test: `test_linear_diophantine_conditions.mac`

**Interfaces:**
- Consumes: `%ldc_norm_rel` from Task 4. The walk takes formulas and atom lists directly, never calling qepcad, which is what makes it testable without the binary.
- Produces:
  - `%ldc_bound(atom, v)` → `['lo, n]`, `['hi, n]`, `['fixed, n]`, `['true]`, `['false]`, or `['skip]`.
  - `%ldc_conjuncts(formula)` → list of normalised relations, or `'dead` when the formula is `false`.
  - `%ldc_walk(levels, atoms, vars, budget)` → `['solutions = L, 'searched = n, 'truncated = b, 'unbounded = b]`. `levels[i]` is the region projected onto `vars[1..i]`; `atoms` is the original condition set, re-checked at the leaf.

- [ ] **Step 1: Write the failing test**

```maxima
test_bounds() := block([z],
  print("Task 6: bound arithmetic"),
  /* the boundary that matters: exact integer root, strict vs non-strict */
  check("2z-4>0  gives z >= 3",  %ldc_bound(2*z - 4 > 0,  z), ['lo, 3]),
  check("2z-4>=0 gives z >= 2",  %ldc_bound(2*z - 4 >= 0, z), ['lo, 2]),
  /* non-integer root */
  check("2z-5>0  gives z >= 3",  %ldc_bound(2*z - 5 > 0,  z), ['lo, 3]),
  check("2z-5>=0 gives z >= 3",  %ldc_bound(2*z - 5 >= 0, z), ['lo, 3]),
  /* negative divisor must flip the inequality */
  check("-2z+4>0  gives z <= 1", %ldc_bound(-2*z + 4 > 0,  z), ['hi, 1]),
  check("-2z+4>=0 gives z <= 2", %ldc_bound(-2*z + 4 >= 0, z), ['hi, 2]),
  check("-2z+5>0  gives z <= 2", %ldc_bound(-2*z + 5 > 0,  z), ['hi, 2]),
  check("-2z+5>=0 gives z <= 2", %ldc_bound(-2*z + 5 >= 0, z), ['hi, 2]),
  /* equalities */
  check("2z-4=0 fixes z to 2",   %ldc_bound(2*z - 4 = 0, z), ['fixed, 2]),
  check("2z-5=0 is unsatisfiable over the integers",
        %ldc_bound(2*z - 5 = 0, z), ['false]),
  /* constants */
  check("true constant",  %ldc_bound(5 > 0, z),  ['true]),
  check("false constant", %ldc_bound(-5 > 0, z), ['false]),
  /* big coefficients stay exact */
  check("big coefficients are exact",
        %ldc_bound(64*z - 3264047429229 > 0, z), ['lo, 51000741082])
)$

test_conjuncts() := block(
  print("Task 6: conjunct extraction"),
  check("true formula has no constraints", %ldc_conjuncts(true), []),
  check("false formula is dead", %ldc_conjuncts(false), 'dead),
  check("single relation is normalised",
        %ldc_conjuncts(21*%z1 - 38048867 < 0), [38048867 - 21*%z1 > 0]),
  check("conjunction is split and normalised",
        %ldc_conjuncts((%z1 - 5 > 0) and (2*%z1 - 30 < 0)),
        [%z1 - 5 > 0, 30 - 2*%z1 > 0])
)$

test_walk() := block([r, lv],
  print("Task 6: integer walk"),
  /* system 1 reduced to its %z1 constraints: no integer in (-8/11, -2/3).
     One free variable, so the level stack has a single entry. */
  lv : [(11*%z1 + 8 > 0) and (3*%z1 + 2 < 0)],
  r : %ldc_walk(lv, [11*%z1 + 8 > 0, -3*%z1 - 2 > 0], [%z1], 1000),
  check("empty interval yields no solutions", assoc('solutions, r), []),
  check("and is not truncated", assoc('truncated, r), false),
  check("and is not unbounded", assoc('unbounded, r), false),

  /* THE REGRESSION FOR k-CALL PROJECTION.  Level 1 bounds %z1 on both sides;
     level 2 is the full region, which does NOT bound %z1 above.  Walking the
     level stack must give 'finite behaviour -- bounded, not truncated. */
  lv : [(%z1 - 1811845 > 0) and (21*%z1 - 38048867 < 0),
        (%z1 - 1811845 > 0)
          and (64*%z2 + 1801499*%z1 - 3264047429229 > 0)
          and (31*%z2 + 872606*%z1 - 1581031891236 < 0)],
  r : %ldc_walk(lv,
                [64*%z2 + 1801499*%z1 - 3264047429229 > 0,
                 -(31*%z2 + 872606*%z1 - 1581031891236) > 0,
                 %z1 - 1811845 > 0],
                [%z1, %z2], 1000),
  check("system 2 finds both solutions",
        sort(assoc('solutions, r)),
        sort([[%z1 = 1811847, %z2 = 107353], [%z1 = 1811849, %z2 = 51056]])),
  check("system 2 is not truncated", assoc('truncated, r), false),
  check("system 2 is not unbounded", assoc('unbounded, r), false),
  check("system 2 searched exactly the five candidates",
        assoc('searched, r), 5),

  /* budget */
  r : %ldc_walk([(%z1 > 0) and (10^9 - %z1 > 0)],
                [%z1 > 0, 10^9 - %z1 > 0], [%z1], 10),
  check("budget truncates", assoc('truncated, r), true),
  check("budget is respected", assoc('searched, r), 10),

  /* unboundedness is noticed, and the walk stops on the first witness rather
     than burning the budget -- otherwise an infinite solution set would be
     reported as "I gave up" */
  r : %ldc_walk([%z1 - 1 > 0], [%z1 - 1 > 0], [%z1], 10^6),
  check("missing upper bound is flagged", assoc('unbounded, r), true),
  check("walk stops early on an unbounded branch", assoc('early, r), true),
  check("early stop does not exhaust the budget", assoc('searched, r), 1),
  check("early stop is not truncation", assoc('truncated, r), false),

  /* a disequality bounds nothing but must still be enforced at the leaf */
  r : %ldc_walk([(%z1 - 1 > 0) and (4 - %z1 > 0)],
                [%z1 - 1 > 0, 4 - %z1 > 0, %z1 - 3 # 0], [%z1], 100),
  check("disequality is enforced at the leaf",
        assoc('solutions, r), [[%z1 = 2]])
)$
```

Add `test_bounds(), test_conjuncts(), test_walk(),` to `run_all_tests`.

The `51000741082` expectation: `3264047429229/64 = 51000741081.7...`, so strict `>` gives `floor(...) + 1 = 51000741082`. Confirm with `floor(3264047429229/64) + 1` before assuming the implementation is wrong.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: aborts with `%ldc_bound` undefined.

- [ ] **Step 3: Write minimal implementation**

```maxima
/* ------------------------------------------------------------------
 * [4] The integer walk
 *
 * Atoms arrive as  e REL 0  with REL in {>, >=, =, #}.  For an atom linear
 * in v alone, a*v + b REL 0 gives:
 *
 *   a > 0, strict      v >= floor(-b/a) + 1
 *   a > 0, non-strict  v >= ceiling(-b/a)
 *   a < 0, strict      v <= ceiling(-b/a) - 1
 *   a < 0, non-strict  v <= floor(-b/a)
 *
 * The a < 0 rows are where the inequality flips; the floor/ceiling split is
 * where the exact-integer boundary lives.  ALL EXACT RATIONALS -- a float
 * here would silently lose the 3264047429229-sized cases.
 * ------------------------------------------------------------------ */

%ldc_bound(atom, v) := block([e, o, a, b, r],
  e : lhs(atom),
  o : op(atom),
  a : ratcoef(e, v),
  b : subst(v = 0, e),
  if a = 0 then (
    /* no v: a constant truth check, unless it still holds other variables */
    if not freeof(v, e) then return(['skip]),
    if o = ">"  then return(if b > 0  then ['true] else ['false]),
    if o = ">=" then return(if b >= 0 then ['true] else ['false]),
    if o = "="  then return(if b = 0  then ['true] else ['false]),
    if o = "#"  then return(if b # 0  then ['true] else ['false]) ),
  r : -b/a,
  if o = "=" then
    return(if integerp(r) then ['fixed, r] else ['false]),
  if o = "#" then return(['skip]),
  if a > 0 then (
    if o = ">"  then ['lo, floor(r) + 1] else ['lo, ceiling(r)] )
  else (
    if o = ">"  then ['hi, ceiling(r) - 1] else ['hi, floor(r)] ))$

/* Flatten a level formula into normalised relations.
   A disjunction is reduced to the HULL of its disjuncts -- a superset of the
   true range.  That is safe because the original atoms are re-checked at the
   leaf; it can only cost extra enumeration, never a wrong answer.  For the
   conjunctive linear input this module accepts, qepcad returns disjunctions
   only when the caller used "#". */
%ldc_conjuncts(f) :=
  if f = true then []
  elseif f = false then 'dead
  elseif atom(f) then []
  elseif op(f) = "and" then map(%ldc_norm_rel, args(f))
  elseif op(f) = "or" then []
  else [%ldc_norm_rel(f)]$

%ldc_walk(levels, atoms, vars, budget) := block(
  [solutions, searched, truncated, unbounded, early, recurse],
  solutions : [], searched : 0,
  truncated : false, unbounded : false, early : false,

  recurse(i, bindings) := block(
    [v, lf, rels, lo, hi, dead, bd, c, span, start, k],
    if truncated or early then return(false),
    if i > length(vars) then (
      /* Every original atom is now constant.  This is where conditions that
         bound nothing -- disequalities in particular -- are enforced. */
      dead : false,
      for a in atoms do (
        bd : %ldc_bound(expand(subst(bindings, a)), 'ldc_unused_var),
        if first(bd) = 'false then dead : true ),
      if not dead then (
        solutions : endcons(bindings, solutions),
        /* An open end somewhere above means this branch cannot be enumerated
           to completion anyway -- 'infinite reports ONE witness, so stop as
           soon as one exists rather than burning the whole budget. */
        if unbounded = true then early : true ),
      return(true) ),
    v  : vars[i],
    /* level i, with the already-fixed variables substituted, is a formula
       in v alone -- this is what makes a bounded region look bounded here */
    lf : expand(subst(bindings, levels[i])),
    rels : %ldc_conjuncts(lf),
    if rels = 'dead then return(false),
    lo : false, hi : false, dead : false,
    for a in rels do (
      bd : %ldc_bound(a, v),
      if first(bd) = 'false then dead : true
      elseif first(bd) = 'lo then
        lo : if lo = false then second(bd) else max(lo, second(bd))
      elseif first(bd) = 'hi then
        hi : if hi = false then second(bd) else min(hi, second(bd))
      elseif first(bd) = 'fixed then (
        lo : if lo = false then second(bd) else max(lo, second(bd)),
        hi : if hi = false then second(bd) else min(hi, second(bd)) ) ),
    if dead then return(false),
    if lo = false or hi = false then unbounded : true,
    /* An open end is enumerated outward from the finite end, or from 0 when
       both ends are open, until the budget stops it.  Completeness in that
       situation is established by the recession-cone test, not by the walk. */
    if lo = false and hi = false then (start : 0, span : budget)
    elseif lo = false then (start : hi, span : budget)
    elseif hi = false then (start : lo, span : budget)
    else (start : lo, span : hi - lo + 1),
    if span < 0 then return(false),
    for k : 0 thru span - 1 do (
      if truncated or early then return(false),
      searched : searched + 1,
      if searched > budget then (
        searched : budget, truncated : true, return(false) ),
      c : if lo # false then start + k else start - k,
      recurse(i + 1, endcons(v = c, bindings)) ),
    true),

  recurse(1, []),
  ['solutions = solutions, 'searched = searched,
   'truncated = truncated, 'unbounded = unbounded, 'early = early])$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: every bound and walk assertion passes.

If the `2z-4>0` / `2z-4>=0` pair disagrees, that is the exact-integer boundary and the fix is in `%ldc_bound`, not the walk. If `-2z+4>0` returns a `'lo` instead of a `'hi`, the `a < 0` branch is missing.

- [ ] **Step 5: Commit**

```bash
git add linear_diophantine_conditions.mac test_linear_diophantine_conditions.mac
git commit -m "feat: exact integer walk over the qepcad region"
```

---

### Task 7: Recession cone test

**Files:**
- Modify: `linear_diophantine_conditions.mac`
- Test: `test_linear_diophantine_conditions.mac`

**Interfaces:**
- Consumes: `%ldc_emit_input`, `%ldc_run`, `%ldc_read`.
- Produces: `%ldc_recession(atoms, vars)` → `true` (a non-zero direction exists), `false` (none), or `'unknown` (qepcad unavailable or failed).

- [ ] **Step 1: Write the failing test**

```maxima
test_recession() := block([jklm],
  print("Task 7: recession cone"),
  if not %ldc_qepcad_available() then (
    skip("recession cone"), return(true) ),
  /* bounded region -> trivial cone.  Measured: qepcad returns FALSE. */
  jklm : [%z1 - 1811845 > 0,
          64*%z2 + 1801499*%z1 - 3264047429229 > 0,
          -(31*%z2 + 872606*%z1 - 1581031891236) > 0],
  check("bounded region has trivial recession cone",
        %ldc_recession(jklm, [%z1, %z2]), false),
  /* a half-plane is unbounded */
  check("half-plane is unbounded",
        %ldc_recession([%z1 - 1 > 0], [%z1]), true)
)$
```

Add `test_recession(),` to `run_all_tests`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: aborts with `%ldc_recession` undefined.

- [ ] **Step 3: Write minimal implementation**

```maxima
/* ------------------------------------------------------------------
 * [5] Unboundedness, properly
 *
 * An unbounded real region does NOT imply infinitely many integer points --
 * the strip 0 < z1 < 1 is unbounded in z2 and contains no integer point at
 * all.  Without this test the walk would search such a strip until the
 * budget ran out and report 'exhausted where a truthful answer exists.
 *
 * For each atom a.z + c > 0 a recession direction must satisfy a.d >= 0.
 * If a non-zero rational d exists, scale it to integers: witness + n*d is
 * integral and feasible for every n >= 0, so 'infinite is PROVEN.
 * ------------------------------------------------------------------ */

%ldc_recession(atoms, vars) := block([hom, body, vl, quant, inp, r, f],
  if not %ldc_qepcad_available() then return('unknown),
  /* drop the constant term of each atom, keep the relation non-strict */
  hom : map(lambda([a],
              block([e], e : lhs(a) - subst(map(lambda([v], v = 0), vars), lhs(a)),
                    e >= 0)),
            atoms),
  vl    : simplode(map(lambda([v], %ldc_qname(vars, v)), vars), ","),
  quant : simplode(map(lambda([v], sconcat("(E ", %ldc_qname(vars, v), ")")), vars), ""),
  body  : simplode(map(lambda([a], %ldc_emit_atom(a, vars)), hom), " /\\ "),
  /* ... and require the direction to be non-zero */
  body : sconcat(body, " /\\ [ ",
           simplode(map(lambda([v], sconcat(%ldc_qname(vars, v), " /= 0")), vars),
                    " \\/ "),
           " ]"),
  inp : sconcat("[recession cone]", ascii(10),
                "(", vl, ")", ascii(10), "0", ascii(10),
                quant, "[ ", body, " ].", ascii(10), "finish", ascii(10)),
  r : %ldc_run(inp),
  if first(r) # 'ok then return('unknown),
  f : %ldc_read(second(r)),
  if f = true then true elseif f = false then false else 'unknown)$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: both assertions pass, or `SKIP` without qepcad.

- [ ] **Step 5: Commit**

```bash
git add linear_diophantine_conditions.mac test_linear_diophantine_conditions.mac
git commit -m "feat: recession-cone test for proven unboundedness"
```

---

### Task 8: Top-level assembly and status determination

**Files:**
- Modify: `linear_diophantine_conditions.mac`
- Test: `test_linear_diophantine_conditions.mac`

**Interfaces:**
- Consumes: every `%ldc_` function from Tasks 1-7.
- Produces: `linear_diophantine_conditions(eqns)`, `(eqns, conds)`, `(eqns, conds, opts)` → assoc list with quoted keys `'status`, `'real_status`, `'constraints`, `'solutions`, `'values`, `'searched`, `'free_vars`, and `'reason` on error.

- [ ] **Step 1: Write the failing test**

```maxima
test_toplevel() := block([r],
  print("Task 8: top-level assembly"),
  /* no free variables at all -- qepcad is never invoked */
  r : linear_diophantine_conditions([x1 = 5, x2 = 7]),
  check("constant system, conditions met", assoc('status, r), 'finite),
  check("one empty solution", assoc('solutions, r), [[]]),
  r : linear_diophantine_conditions([x1 = 5, x2 = -7]),
  check("constant system, conditions unmet", assoc('status, r), 'none),
  /* errors never degrade into 'none */
  r : linear_diophantine_conditions([x1 = %z1^2]),
  check("nonlinear is an error", assoc('status, r), 'error),
  check("nonlinear reason", assoc('reason, r), 'nonlinear),
  check("error carries no real_status", assoc('real_status, r), false),
  r : linear_diophantine_conditions([x1 = %z1], [zzz > 0]),
  check("unknown symbol is an error", assoc('status, r), 'error),
  check("unknown symbol reason", assoc('reason, r), 'unknown_symbol)
)$
```

Add `test_toplevel(),` to `run_all_tests`.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: aborts with `linear_diophantine_conditions` undefined.

- [ ] **Step 3: Write minimal implementation**

```maxima
/* ------------------------------------------------------------------
 * Public entry point
 * ------------------------------------------------------------------ */

%ldc_error(reason, detail) :=
  ['status = 'error, 'reason = reason, 'detail = detail,
   'constraints = [], 'solutions = [], 'values = [], 'searched = 0]$

/* Substitute a solution back into the equations to get the xi values. */
%ldc_values(eqns, binding) :=
  map(lambda([e], lhs(e) = expand(subst(binding, rhs(e)))), eqns)$

linear_diophantine_conditions(eqns, [extra]) := block(
  [conds, opts, budget, bad, nf, fv, atoms, r, levels, formula, region,
   w, sols, status, real_status, rec],
  conds : if length(extra) >= 1 then extra[1] else [],
  opts  : if length(extra) >= 2 then extra[2] else [],
  budget : if assoc('budget, opts) # false then assoc('budget, opts) else 10^6,

  bad : %ldc_check_input(eqns, conds),
  if bad # false then return(%ldc_error(second(bad), third(bad))),

  nf : %ldc_nonfree(eqns),
  fv : %ldc_free(eqns),
  atoms : %ldc_atoms(eqns, conds),

  /* No free variables: qepcad is never invoked.  Every atom is constant. */
  if emptyp(fv) then (
    bad : false,
    for a in atoms do
      if first(%ldc_bound(a, 'dummy_unused)) = 'false then bad : true,
    if bad = true then
      return(['status = 'none, 'real_status = 'unsatisfiable,
              'constraints = [], 'solutions = [], 'values = [],
              'searched = 0, 'free_vars = []])
    else
      return(['status = 'finite, 'real_status = 'satisfiable,
              'constraints = [], 'solutions = [[]],
              'values = [%ldc_values(eqns, [])],
              'searched = 0, 'free_vars = []]) ),

  if not %ldc_qepcad_available() then
    return(%ldc_error('qepcad_not_found, "qepcad is not on PATH")),

  /* k calls: level i projects onto fv[1..i].  One all-free call is NOT
     enough -- see the plan header and the spec's "Why k calls and not one". */
  r : %ldc_levels(atoms, fv),
  if first(r) # 'ok then return(%ldc_error('qepcad_failed, second(r))),
  levels : second(r),
  formula : last(levels),

  if formula = false then
    return(['status = 'none, 'real_status = 'unsatisfiable,
            'constraints = [], 'solutions = [], 'values = [],
            'searched = 0, 'free_vars = fv]),

  region : if formula = true then []
           elseif op(formula) = "and" then args(formula)
           else [formula],
  real_status : 'satisfiable,

  /* Walk the LEVEL STACK -- level i supplies z_i's bounds once z1..z(i-1) are
     fixed.  The original atoms ride along and are re-checked at the leaf, so
     conditions that bound nothing at any level are still enforced. */
  w : %ldc_walk(levels, atoms, fv, budget),
  sols : assoc('solutions, w),

  /* Order matters.  'early means the walk stopped on the first witness of an
     unbounded branch, so it MUST be resolved before 'truncated -- otherwise a
     genuinely infinite solution set is reported as "I gave up". */
  if assoc('early, w) = true then (
    rec : %ldc_recession(atoms, fv),
    status : if rec = true then 'infinite else 'exhausted )
  elseif assoc('truncated, w) = true then status : 'exhausted
  elseif emptyp(sols) then status : 'none
  else status : 'finite,

  /* 'infinite reports one witness; 'finite reports every solution. */
  if status = 'infinite then sols : [first(sols)],

  ['status = status, 'real_status = real_status,
   'constraints = region,
   'solutions = sols,
   'values = map(lambda([b], %ldc_values(eqns, b)), sols),
   'searched = assoc('searched, w),
   'free_vars = fv])$
```

- [ ] **Step 4: Run test to verify it passes**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: all Task 8 assertions pass.

- [ ] **Step 5: Commit**

```bash
git add linear_diophantine_conditions.mac test_linear_diophantine_conditions.mac
git commit -m "feat: top-level linear_diophantine_conditions entry point"
```

---

### Task 9: Golden end-to-end tests with independent verification

Both golden answers were computed and verified independently before this plan was written. They are not self-certified by the module.

**Files:**
- Modify: `test_linear_diophantine_conditions.mac`

**Interfaces:**
- Consumes: `linear_diophantine_conditions` from Task 8.
- Produces: nothing further.

- [ ] **Step 1: Write the failing test**

```maxima
%ldc_t_sys2 : [J = -4*%z2 - 112593*%z1 + 204001718688,
               K = 64*%z2 + 1801499*%z1 - 3264047429229,
               L = -31*%z2 - 872606*%z1 + 1581031891236,
               M = 6*%z1 - 10871070]$

test_golden() := block([r, vals],
  print("Task 9: golden end-to-end cases"),
  if not %ldc_qepcad_available() then (
    skip("golden cases"), return(true) ),

  /* --- system 1, all positive: real region non-empty, NO integer point ---
     x3 > 0 and x5 > 0 confine %z1 to (-8/11, -2/3), width 2/33.
     Equivalently 3*x3 + 11*x5 = 2, unreachable for positive integers. */
  r : linear_diophantine_conditions(%ldc_t_sys1),
  check("sys1 positive: no integer solution", assoc('status, r), 'none),
  check("sys1 positive: but the REALS are satisfiable",
        assoc('real_status, r), 'satisfiable),

  /* --- system 1, all negative: the reals are unsatisfiable outright ---
     x3 < 0 needs %z1 < -8/11 while x5 < 0 needs %z1 > -2/3.
     Same verdict as above, completely different reason. */
  r : linear_diophantine_conditions(%ldc_t_sys1, [%all < 0]),
  check("sys1 negative: no integer solution", assoc('status, r), 'none),
  check("sys1 negative: and the REALS are unsatisfiable",
        assoc('real_status, r), 'unsatisfiable),

  /* --- system 2: exactly two integer solutions ---
     %z1 is confined to (1811845, 38048867/21), five candidates, of which
     two admit an integer %z2. */
  r : linear_diophantine_conditions(%ldc_t_sys2),
  check("sys2: finite", assoc('status, r), 'finite),
  check("sys2: exactly two solutions", length(assoc('solutions, r)), 2),
  check("sys2: the solutions",
        sort(assoc('solutions, r)),
        sort([[%z1 = 1811847, %z2 = 107353], [%z1 = 1811849, %z2 = 51056]])),

  /* INDEPENDENT VERIFICATION: re-substitute into the ORIGINAL equations and
     check positivity with plain Maxima arithmetic, so a bug in the walk
     cannot validate itself. */
  for b in assoc('solutions, r) do (
    vals : map(lambda([e], expand(subst(b, rhs(e)))), %ldc_t_sys2),
    check_bool(sconcat("sys2: every value positive for ", string(b)),
               every(lambda([v], is(v > 0)), vals)) ),
  check("sys2: reported values match",
        sort(map(lambda([v], sort(map(rhs, v))), assoc('values, r))),
        sort([sort([5, 16, 11, 12]), sort([7, 6, 6, 24])]))
)$

test_edge_cases() := block([r],
  print("Task 9: edge cases"),
  if not %ldc_qepcad_available() then (
    skip("edge cases"), return(true) ),
  /* unconstrained -> qepcad returns TRUE */
  r : linear_diophantine_conditions([x1 = %z1], [%z1 - %z1 >= 0]),
  check_bool("trivially true system is not 'none",
             assoc('status, r) # 'none),
  /* unbounded with solutions -> proven infinite */
  r : linear_diophantine_conditions([x1 = %z1]),
  check("half-line is infinite", assoc('status, r), 'infinite),
  check("infinite reports one witness", length(assoc('solutions, r)), 1),
  /* budget */
  r : linear_diophantine_conditions([x1 = %z1, x2 = 10^9 - %z1], [], ['budget = 10]),
  check("budget yields 'exhausted", assoc('status, r), 'exhausted),
  check_bool("'exhausted is NOT 'none", assoc('status, r) # 'none)
)$
```

Add `test_golden(), test_edge_cases(),` to `run_all_tests`.

The `[%z1 - %z1 >= 0]` condition is deliberately degenerate — it normalises to `0 >= 0`, so qepcad receives a formula that is identically true and returns `TRUE`. That is the `TRUE`-handling path.

- [ ] **Step 2: Run test to verify it fails**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: FAIL on at least the golden assertions if any earlier task has a defect. These are the tests that catch integration bugs the unit tests cannot.

- [ ] **Step 3: Fix whatever the golden cases expose**

There is no new implementation in this task — only defects surfaced by end-to-end runs. The likely ones, in order:

1. `'status` comes back `'finite` with zero solutions instead of `'none`. Fix in Task 8's status ladder: the `emptyp(sols)` branch must precede the unbounded branch.
2. `'constraints` still contains `v1`/`v2`. The `regmap` substitution in Task 8 is not being applied, or `%ldc_qname` disagrees between emit and map-back.
3. System 2 finds zero solutions. Almost certainly the exact-integer boundary in `%ldc_bound` — `%z2` windows there are narrower than 1 and two of the five land exactly on an integer.

- [ ] **Step 4: Run the full suite**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: `Results: <n> passed, 0 failed`. Confirm the `Results:` line is actually printed — a run that dies mid-way prints no such line, and a missing line is a failure, not a pass.

Then confirm the untouched gate still passes:

Run: `maxima --very-quiet -b test_diophantine_solver.mac`
Expected: unchanged from before this work — same pass count, same duration.

- [ ] **Step 5: Commit**

```bash
git add test_linear_diophantine_conditions.mac linear_diophantine_conditions.mac
git commit -m "test: golden end-to-end cases with independent verification"
```

---

### Task 10: README section and API documentation

**Files:**
- Modify: `README.md`
- Modify: `linear_diophantine_conditions.mac` (header comment)

**Interfaces:**
- Consumes: the finished module.
- Produces: nothing consumed by other tasks.

- [ ] **Step 1: Read the current README structure**

Run: `grep -n "^#" README.md`

Match the existing heading level and tone. Do not restructure surrounding sections.

- [ ] **Step 2: Add the README section**

Add a section documenting:

- what the module does, in one sentence
- the qepcad dependency and that it is **not** required by the main suite
- the three call forms and the `%all` symbol
- the five statuses, and specifically that `'none` + `'real_status = 'satisfiable` means integrality killed an otherwise non-empty region
- the run command: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`

Include this worked example, whose answer is verified:

```maxima
load("linear_diophantine_conditions.mac")$
linear_diophantine_conditions(
  [J = -4*%z2 - 112593*%z1 + 204001718688,
   K = 64*%z2 + 1801499*%z1 - 3264047429229,
   L = -31*%z2 - 872606*%z1 + 1581031891236,
   M = 6*%z1 - 10871070]);
/* status = finite, two solutions:
     %z1 = 1811847, %z2 = 107353  ->  [J,K,L,M] = [5, 16, 11, 12]
     %z1 = 1811849, %z2 =  51056  ->  [J,K,L,M] = [7,  6,  6, 24]  */
```

- [ ] **Step 3: Verify the example actually runs**

Run the example above in a scratch file and confirm the output matches the comment. A README example that does not run is worse than none.

- [ ] **Step 4: Run the full suite one more time**

Run: `maxima --very-quiet -b test_linear_diophantine_conditions.mac`
Expected: `Results: <n> passed, 0 failed`.

- [ ] **Step 5: Commit**

```bash
git add README.md linear_diophantine_conditions.mac
git commit -m "docs: document linear_diophantine_conditions and its qepcad dependency"
```

---

## Notes for the implementer

**Things measured on this machine, not assumed.** Re-measure before contradicting any of them:

- `system()` returns `false`, **not** an exit code. Status must be round-tripped through a sentinel file: `cmd; echo $? > rcfile`.
- qepcad exits `0` on success and `2` on failure, including cell exhaustion.
- Cell exhaustion prints `Failure occurred in: GCSI (final check)` / `Reason for the failure: Too few cells reclaimed.`
- qepcad's default cell space is 500 000; the largest system here used about 18 000. `+N` is an escalation path, not a default.
- `sremove` takes two **strings** and errors on a list — use `delete`.
- `split(s, " ")` already collapses runs of spaces.
- `/=`, `>=` and bracketed `\/` all parse in qepcad formulas.
- `listofvars([%z9*3 + %z2, %z1])` returns `[%z2, %z9, %z1]` — structural, not lexical. Hence sorting.
- qepcad requires free variables **first** in the variable list, and forbids `%` in identifiers.
- Maxima's `return` inside a `for` exits only that loop, not the enclosing block.

**Where the bugs will be.** Not in qepcad — its part is a single call whose answer is largely passed through. The module's correctness rests on `%ldc_bound`: the strict/non-strict floor-ceiling boundary, and negative divisors flipping the inequality. Task 6's tests hit both directly. If an end-to-end golden case fails while every Task 6 test passes, suspect the status ladder in Task 8 before suspecting the arithmetic.
