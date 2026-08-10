# Smith Normal Form Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A standalone Maxima module computing the Smith normal form of an
integer matrix, `A = U . S . V`, with a fully canonical `S`.

**Architecture:** A working copy `M` of the input is driven to normal form by
five elementary operations, each paired with the compensating update to `U` or
`V` that preserves the invariant `U . M . V = A`. Three phases: diagonalise by
minimum-magnitude pivoting, enforce the divisibility chain, normalise signs.
No `gcdex`, no hand-derived 2×2 transformation matrices, no matrix inversion.

**Tech Stack:** Maxima 5.49 on SBCL. No external binaries, no packages beyond
the Maxima core — deliberately, unlike `linear_diophantine_conditions.mac`.

**Design:** `docs/superpowers/specs/2026-08-09-smith-normal-form-design.md`

## Global Constraints

- **Branch/repo.** Default branch is `master`; there is no `main` and no
  remote. Commits target the current feature branch `smith-normal-form`.
- **No `ev()` in program code.** It is interactive-only in this project.
  This applies to test code too — the global-leak test in Task 7 names each
  symbol explicitly rather than reflecting over a list.
- **House rule: symbols used as DATA are quoted on both sides.** Maxima block
  locals are dynamically scoped, so a bare data symbol means whatever the
  caller last bound it to. Every function below returns `'done` or a value,
  never a bare symbol.
- **Every local must be declared in its `block`'s local list.** Defect 3 of
  the reference implementation is an undeclared `j` leaking to the global
  environment. Task 7 has a regression test for exactly this. Note that
  `for`-loop indices *are* automatically local in Maxima and need not be
  declared — but every other assigned name must be.
- **Public API is fixed:** `smith_normal_form(A)` → `[U, S, V]` with
  `A = U . S . V`; `smith_normal_form_S(A)` → `S`;
  `elementary_divisors(A)` → list of nonzero divisors, non-decreasing, each dividing the next.
- **All internals are `%snf_`-prefixed.**
- **Test command:** `maxima --very-quiet -b test_smith_normal_form.mac`.
  It ends with `Results: <n> passed, <m> failed`. A run can also die mid-way
  with a Maxima error, in which case **no `Results:` line is printed at all** —
  absence of that line is a failure, not a pass.
- **Maxima facts this plan relies on, all measured on this install:**
  `quotient` truncates toward zero, so `quotient(-7,3) = -2` and
  `remainder(-7,3) = -1`; `integerp(3.0)` is `false`; matrix assignment
  aliases (`B : A` then `B[1,1] : 9` mutates `A`), so `copymatrix` is
  mandatory; `errcatch` returns `[]` when its body errors; calling an
  **undefined** function does *not* error — it returns the unevaluated noun
  form, which is why the "expected failure" in each task below is a `FAIL`
  line rather than an abort.

---

### Task 1: Module skeleton, test harness, and input validation

**Files:**
- Create: `smith_normal_form.mac`
- Create: `test_smith_normal_form.mac`

**Interfaces:**
- Consumes: nothing.
- Produces: `%snf_validate(A)` → `[m, n]`, raising `error()` on invalid input.
  Every later task's entry point calls it first.

- [ ] **Step 1: Create the module file with only its header**

Create `smith_normal_form.mac`:

```maxima
/* smith_normal_form.mac
 *
 * Smith normal form of an integer matrix:  A = U . S . V,  where U and V are
 * unimodular (det = +-1, so their inverses are integer matrices too) and S is
 * rectangular diagonal
 *
 *     S = diag(d1, ..., dr, 0, ..., 0),   d1 | d2 | ... | dr,   di > 0
 *
 * With those sign and divisibility conditions S is UNIQUE for a given A; U and
 * V are not.  The di are the elementary divisors and r is the rank.
 *
 * Public API:
 *   smith_normal_form(A)    -- [U, S, V] with A = U . S . V
 *   smith_normal_form_S(A)  -- S alone; never forms U or V
 *   elementary_divisors(A)  -- [d1, ..., dr], the nonzero divisors
 *
 * No external dependencies -- core Maxima only.
 *
 * Design: docs/superpowers/specs/2026-08-09-smith-normal-form-design.md
 *
 * HOUSE RULE: every assigned name is declared in its block's local list.  A
 * leaked global is defect 3 of the implementation this replaces.
 */
```

- [ ] **Step 2: Write the failing test**

Create `test_smith_normal_form.mac`:

```maxima
/* Test harness for smith_normal_form.mac */
display2d : false$
load("smith_normal_form.mac")$

tests_passed : 0$
tests_failed : 0$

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

/* Three-way dispatch through `is`: prederror defaults to false, so a bare
   `if actual then ... else ...` on a non-boolean takes NEITHER branch and the
   assertion vanishes with no PASS, no FAIL and no counter movement. */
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

/* An error is the CONTRACT for bad input, so it is asserted, not avoided. */
check_errors(test_name, result_of_errcatch) := block(
  check_bool(test_name, result_of_errcatch = []))$

test_validate() := block(
  print("Task 1: input validation"),
  check("accepts a 2x3 integer matrix",
        %snf_validate(matrix([1,2,3],[4,5,6])), [2,3]),
  check("accepts a 1x1 matrix", %snf_validate(matrix([0])), [1,1]),
  check("accepts negative entries",
        %snf_validate(matrix([-4,0],[0,-6])), [2,2]),
  check_errors("rejects a non-matrix",
               errcatch(%snf_validate(5))),
  check_errors("rejects a list",
               errcatch(%snf_validate([1,2,3]))),
  check_errors("rejects a rational entry",
               errcatch(%snf_validate(matrix([1,1/2])))),
  check_errors("rejects a symbolic entry",
               errcatch(%snf_validate(matrix([1,zz])))),
  check_errors("rejects a float entry",
               errcatch(%snf_validate(matrix([1,2.0]))))
)$

run_all_tests() := block(
  test_validate(),
  print(""),
  print("========================================"),
  print("Results: ", tests_passed, " passed, ", tests_failed, " failed"),
  print("========================================"),
  tests_failed = 0
)$

run_all_tests();
quit();
```

- [ ] **Step 3: Run the test to verify it fails**

Run: `maxima --very-quiet -b test_smith_normal_form.mac`

Expected: `Results: 0 passed, 8 failed`. Note the *shape* of the failure —
`%snf_validate` is undefined, and an undefined Maxima function returns its
unevaluated noun form rather than erroring. So the three `check` assertions
fail with `actual: %snf_validate(matrix([1,2,3],[4,5,6]))`, and the five
`check_errors` assertions fail because `errcatch` of a noun form returns a
one-element list, not `[]`.

- [ ] **Step 4: Implement `%snf_validate`**

Append to `smith_normal_form.mac`:

```maxima
/* Reject anything that is not a non-empty matrix of Maxima integers, and
   return [rows, cols].  Non-integer entries are rejected rather than
   tolerated: Smith normal form over another ring is a different algorithm
   with different termination behaviour, so accepting them would return
   something that is not a Smith normal form of anything. */
%snf_validate(A) := block([sz, m, n],
  if not matrixp(A) then
    error("smith_normal_form: argument is not a matrix:", A),
  sz : matrix_size(A),
  m : sz[1],
  n : sz[2],
  if m < 1 or n < 1 then
    error("smith_normal_form: matrix has no entries; size is", sz),
  for i:1 thru m do
    for j:1 thru n do
      if not integerp(A[i,j]) then
        error("smith_normal_form: entry", [i,j], "is not an integer:", A[i,j]),
  [m, n])$
```

- [ ] **Step 5: Run the test to verify it passes**

Run: `maxima --very-quiet -b test_smith_normal_form.mac`
Expected: `Results: 8 passed, 0 failed`

- [ ] **Step 6: Commit**

```bash
git add smith_normal_form.mac test_smith_normal_form.mac
git commit -m "feat: smith_normal_form module skeleton and input validation"
```

---

### Task 2: Elementary operations and their compensating updates

**Files:**
- Modify: `smith_normal_form.mac`
- Modify: `test_smith_normal_form.mac`

**Interfaces:**
- Consumes: nothing from Task 1 at runtime.
- Produces, all mutating `M` in place and returning `'done`:
  - `%snf_row_swap(M, U, i, k)` — swap rows `i`,`k` of `M`; swap columns
    `i`,`k` of `U`
  - `%snf_row_addmul(M, U, i, k, q)` — `row i += q * row k`; column `k` of
    `U` `-= q *` column `i` of `U`
  - `%snf_row_negate(M, U, i)` — negate row `i` of `M`, column `i` of `U`
  - `%snf_col_swap(M, V, j, l)` — swap columns `j`,`l` of `M`; swap rows
    `j`,`l` of `V`
  - `%snf_col_addmul(M, V, j, l, q)` — `col j += q * col l`; row `l` of `V`
    `-= q *` row `j` of `V`

  In every case the transform argument (`U` or `V`) may be `false`, meaning
  "do not track transforms" — the `smith_normal_form_S` fast path in Task 6
  relies on this. The guard is `matrixp(...)`, never `# false`: with
  `prederror : false` an undecidable predicate makes `if` take *neither*
  branch, and `matrixp` is unconditionally boolean.

- [ ] **Step 1: Write the failing test**

Insert into `test_smith_normal_form.mac`, above `run_all_tests`:

```maxima
/* Every operation must preserve U . M . V = A.  That single invariant is the
   whole correctness argument for the algorithm, so it is tested directly on
   each operation rather than only end-to-end. */
test_elementary() := block([A, M, U, V],
  print("Task 2: elementary operations"),
  A : matrix([3,-1,4],[1,5,-9],[2,6,5]),

  M : copymatrix(A), U : ident(3), V : ident(3),
  %snf_row_swap(M, U, 1, 3),
  check_bool("row swap preserves U.M.V", zeromatrixp(expand(U.M.V - A))),
  check_bool("row swap keeps U unimodular", member(determinant(U), [1,-1])),
  check("row swap actually swapped", M[1,1], 2),

  M : copymatrix(A), U : ident(3), V : ident(3),
  %snf_row_addmul(M, U, 2, 1, -7),
  check_bool("row addmul preserves U.M.V", zeromatrixp(expand(U.M.V - A))),
  check_bool("row addmul keeps U unimodular", member(determinant(U), [1,-1])),
  check("row addmul actually applied", M[2,1], 1 - 7*3),

  M : copymatrix(A), U : ident(3), V : ident(3),
  %snf_row_negate(M, U, 2),
  check_bool("row negate preserves U.M.V", zeromatrixp(expand(U.M.V - A))),
  check_bool("row negate keeps U unimodular", member(determinant(U), [1,-1])),
  check("row negate actually applied", M[2,1], -1),

  M : copymatrix(A), U : ident(3), V : ident(3),
  %snf_col_swap(M, V, 2, 3),
  check_bool("col swap preserves U.M.V", zeromatrixp(expand(U.M.V - A))),
  check_bool("col swap keeps V unimodular", member(determinant(V), [1,-1])),
  check("col swap actually swapped", M[1,2], 4),

  M : copymatrix(A), U : ident(3), V : ident(3),
  %snf_col_addmul(M, V, 3, 1, 5),
  check_bool("col addmul preserves U.M.V", zeromatrixp(expand(U.M.V - A))),
  check_bool("col addmul keeps V unimodular", member(determinant(V), [1,-1])),
  check("col addmul actually applied", M[1,3], 4 + 5*3),

  /* a long mixed sequence, since single operations can pass by luck */
  M : copymatrix(A), U : ident(3), V : ident(3),
  %snf_row_addmul(M, U, 3, 1, 4),
  %snf_col_addmul(M, V, 1, 2, -3),
  %snf_row_swap(M, U, 1, 2),
  %snf_col_swap(M, V, 1, 3),
  %snf_row_negate(M, U, 3),
  %snf_col_addmul(M, V, 2, 3, 11),
  %snf_row_addmul(M, U, 1, 3, -2),
  check_bool("mixed sequence preserves U.M.V",
             zeromatrixp(expand(U.M.V - A))),
  check_bool("mixed sequence keeps U unimodular",
             member(determinant(U), [1,-1])),
  check_bool("mixed sequence keeps V unimodular",
             member(determinant(V), [1,-1])),

  /* no-op guards */
  M : copymatrix(A), U : ident(3), V : ident(3),
  %snf_row_swap(M, U, 2, 2),
  %snf_row_addmul(M, U, 1, 2, 0),
  %snf_col_swap(M, V, 3, 3),
  %snf_col_addmul(M, V, 2, 2, 4),
  check("degenerate operations change nothing", M, A),
  check("degenerate operations leave U alone", U, ident(3)),
  check("degenerate operations leave V alone", V, ident(3)),

  /* transform tracking is optional */
  M : copymatrix(A),
  %snf_row_swap(M, false, 1, 2),
  %snf_row_addmul(M, false, 3, 1, 2),
  %snf_row_negate(M, false, 1),
  %snf_col_swap(M, false, 1, 2),
  %snf_col_addmul(M, false, 3, 1, 2),
  check_bool("operations run with no transform to track", matrixp(M))
)$
```

Add `test_elementary(),` to `run_all_tests()` immediately after
`test_validate(),`.

- [ ] **Step 2: Run the test to verify it fails**

Run: `maxima --very-quiet -b test_smith_normal_form.mac`
Expected: `Results: 8 passed, 22 failed` — Task 1's eight still pass; the new
assertions fail because the five operations are undefined and so leave `M`
untouched.

- [ ] **Step 3: Implement the five operations**

Append to `smith_normal_form.mac`:

```maxima
/* ------------------------------------------------------------------
 * Elementary operations.
 *
 * The invariant is  U . M . V = A.  A row operation E acts on the left,
 * M := E.M, and is compensated by U := U.E^-1; a column operation F acts on
 * the right, M := M.F, compensated by V := F^-1.V.  Working those inverses
 * out once gives the five updates below -- there is deliberately no
 * general-purpose "apply a 2x2 matrix" helper, because hand-derived 2x2
 * inverses are the source of the sign defect in the implementation this
 * replaces.
 *
 * U (resp. V) may be `false`, meaning "do not track transforms".  The guard
 * is matrixp(), never `# false`: with prederror : false an undecidable
 * predicate makes `if` take NEITHER branch.
 * ------------------------------------------------------------------ */

/* swap rows i and k of M; compensate by swapping columns i and k of U */
%snf_row_swap(M, U, i, k) := block([n, tmp],
  if i = k then return('done),
  n : second(matrix_size(M)),
  for j:1 thru n do (
    tmp : M[i,j], M[i,j] : M[k,j], M[k,j] : tmp),
  if matrixp(U) then block([mu],
    mu : first(matrix_size(U)),
    for a:1 thru mu do (
      tmp : U[a,i], U[a,i] : U[a,k], U[a,k] : tmp)),
  'done)$

/* row i := row i + q * row k   (E = I + q*e_ik, E^-1 = I - q*e_ik,
   so column k of U loses q times column i of U) */
%snf_row_addmul(M, U, i, k, q) := block([n],
  if q = 0 or i = k then return('done),
  n : second(matrix_size(M)),
  for j:1 thru n do M[i,j] : M[i,j] + q*M[k,j],
  if matrixp(U) then block([mu],
    mu : first(matrix_size(U)),
    for a:1 thru mu do U[a,k] : U[a,k] - q*U[a,i]),
  'done)$

/* negate row i of M; the operation is its own inverse, so negate column i
   of U.  Flipping one column of U flips only the sign of its determinant. */
%snf_row_negate(M, U, i) := block([n],
  n : second(matrix_size(M)),
  for j:1 thru n do M[i,j] : -M[i,j],
  if matrixp(U) then block([mu],
    mu : first(matrix_size(U)),
    for a:1 thru mu do U[a,i] : -U[a,i]),
  'done)$

/* swap columns j and l of M; compensate by swapping rows j and l of V */
%snf_col_swap(M, V, j, l) := block([m, tmp],
  if j = l then return('done),
  m : first(matrix_size(M)),
  for i:1 thru m do (
    tmp : M[i,j], M[i,j] : M[i,l], M[i,l] : tmp),
  if matrixp(V) then block([nv],
    nv : second(matrix_size(V)),
    for b:1 thru nv do (
      tmp : V[j,b], V[j,b] : V[l,b], V[l,b] : tmp)),
  'done)$

/* col j := col j + q * col l   (F = I + q*e_lj, F^-1 = I - q*e_lj,
   so row l of V loses q times row j of V) */
%snf_col_addmul(M, V, j, l, q) := block([m],
  if q = 0 or j = l then return('done),
  m : first(matrix_size(M)),
  for i:1 thru m do M[i,j] : M[i,j] + q*M[i,l],
  if matrixp(V) then block([nv],
    nv : second(matrix_size(V)),
    for b:1 thru nv do V[l,b] : V[l,b] - q*V[j,b]),
  'done)$
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `maxima --very-quiet -b test_smith_normal_form.mac`
Expected: `Results: 30 passed, 0 failed`

- [ ] **Step 5: Commit**

```bash
git add smith_normal_form.mac test_smith_normal_form.mac
git commit -m "feat: elementary row/column operations with compensating U,V updates"
```

---

### Task 3: Diagonalisation

**Files:**
- Modify: `smith_normal_form.mac`
- Modify: `test_smith_normal_form.mac`

**Interfaces:**
- Consumes: all five operations from Task 2.
- Produces:
  - `%snf_pivot(M, t, m, n)` → `[i, j]`, the position of a
    minimum-magnitude nonzero entry of `M[t..m, t..n]`, or `false` if that
    submatrix is entirely zero
  - `%snf_clear_cross(M, U, V, t, m, n)` → `'done`; leaves `M[t,t]` nonzero
    with the rest of row `t` and column `t` zero
  - `%snf_diagonalise(M, U, V, m, n)` → `'done`; leaves `M` diagonal with its
    nonzero entries in positions `1..r`

- [ ] **Step 1: Write the failing test**

Insert into `test_smith_normal_form.mac`, above `run_all_tests`:

```maxima
/* Is every off-diagonal entry zero? */
%snf_is_diagonal(M) := block([sz, m, n, ok],
  sz : matrix_size(M),
  m : sz[1],
  n : sz[2],
  ok : true,
  for i:1 thru m do
    for j:1 thru n do
      if i # j and M[i,j] # 0 then ok : false,
  ok)$

/* Are the nonzero diagonal entries all before the zero ones? */
%snf_zeros_last(M) := block([sz, lim, seen_zero, ok],
  sz : matrix_size(M),
  lim : min(sz[1], sz[2]),
  seen_zero : false,
  ok : true,
  for i:1 thru lim do
    if M[i,i] = 0 then seen_zero : true
    elseif seen_zero then ok : false,
  ok)$

test_diagonalise() := block([A, M, U, V, sz],
  print("Task 3: diagonalisation"),

  check("pivot picks the minimum magnitude, not the first nonzero",
        %snf_pivot(matrix([6,4],[9,-2]), 1, 2, 2), [2,2]),
  check("pivot searches only the active submatrix",
        %snf_pivot(matrix([1,0,0],[0,7,3],[0,5,9]), 2, 3, 3), [2,3]),
  check("pivot returns false on an all-zero submatrix",
        %snf_pivot(matrix([1,0],[0,0]), 2, 2, 2), false),
  check("pivot returns false on the zero matrix",
        %snf_pivot(matrix([0,0],[0,0]), 1, 2, 2), false),

  /* diagonalisation over a range of shapes, checking shape and invariant */
  for A in [matrix([1,2],[2,4]),
            matrix([2,4],[1,2]),
            matrix([0,0],[0,0]),
            matrix([1,2,3],[4,5,6],[7,8,9]),
            matrix([1,2],[3,4],[5,6]),
            matrix([1,2,3],[4,5,6]),
            matrix([5]),
            matrix([0]),
            matrix([0,1],[0,2]),
            matrix([4,6,0],[0,0,0],[0,0,0]),
            matrix([2],[4],[6],[8]),
            matrix([1,2,3,4,5,6,7],[1,0,1,0,1,0,1],[2,4,5,6,1,1,1],
                   [1,4,2,5,2,0,0],[0,0,1,1,2,2,3])] do (
    sz : matrix_size(A),
    M : copymatrix(A),
    U : ident(sz[1]),
    V : ident(sz[2]),
    %snf_diagonalise(M, U, V, sz[1], sz[2]),
    check_bool(sconcat("diagonalise makes ", string(sz), " diagonal"),
               %snf_is_diagonal(M)),
    check_bool(sconcat("diagonalise puts zeros last in ", string(sz)),
               %snf_zeros_last(M)),
    check_bool(sconcat("diagonalise preserves U.M.V for ", string(sz)),
               zeromatrixp(expand(U.M.V - A))),
    check_bool(sconcat("diagonalise keeps U unimodular for ", string(sz)),
               member(determinant(U), [1,-1])),
    check_bool(sconcat("diagonalise keeps V unimodular for ", string(sz)),
               member(determinant(V), [1,-1]))),

  /* REGRESSION, spec phase 1: picking the pivot once per step instead of on
     every pass drives this matrix past 2000-digit intermediates and does not
     terminate.  If this assertion hangs rather than fails, the pivot rule has
     been changed back. */
  A : matrix([-343,-105,366,-236,217], [-120,31,-309,-137,361],
             [-156,355,-45,104,-131],  [59,138,-112,251,-65]),
  M : copymatrix(A),
  U : ident(4),
  V : ident(5),
  %snf_diagonalise(M, U, V, 4, 5),
  check_bool("pathological 4x5 terminates and stays diagonal",
             %snf_is_diagonal(M)),
  check_bool("pathological 4x5 preserves U.M.V",
             zeromatrixp(expand(U.M.V - A)))
  /* No assertion on entry size here: the regression this case guards against
     is a HANG, not a wrong answer, and any run that reaches this line has
     already terminated.  A bound on the final M would be unfalsifiable -- the
     final M is diag(1,-1,-1,-1) whatever the pivot rule, because the blowup
     lives in the intermediates, which no post-hoc assertion can see. */
)$
```

Add `test_diagonalise(),` to `run_all_tests()` after `test_elementary(),`.

- [ ] **Step 2: Run the test to verify it fails**

Run: `maxima --very-quiet -b test_smith_normal_form.mac`
Expected: `Results: 30 passed, 67 failed`. The four `%snf_pivot` assertions
fail against noun forms; the shape loop fails because `%snf_diagonalise` is a
no-op, so `M` is left equal to `A` and is not diagonal.

- [ ] **Step 3: Implement pivot search, cross-clearing, and diagonalisation**

Append to `smith_normal_form.mac`:

```maxima
/* ------------------------------------------------------------------
 * Phase 1: diagonalise.
 * ------------------------------------------------------------------ */

/* Position of a minimum-magnitude NONZERO entry of M[t..m, t..n], or false
   if that submatrix is entirely zero. */
%snf_pivot(M, t, m, n) := block([best, bi, bj],
  best : false,
  bi : 0,
  bj : 0,
  for i:t thru m do
    for j:t thru n do
      if M[i,j] # 0 and (best = false or abs(M[i,j]) < best) then (
        best : abs(M[i,j]),
        bi : i,
        bj : j),
  if best = false then false else [bi, bj])$

/* Drive M[t,t] to a nonzero value with the rest of row t and column t zero.
 *
 * Each PASS re-selects the minimum-magnitude pivot of the whole active
 * submatrix, moves it to (t,t), and reduces row t and column t by truncated
 * division.  A surviving remainder means the next pass's minimum is strictly
 * smaller than this one's, and |M[t,t]| is a positive integer, so the loop
 * terminates.
 *
 * Re-selecting on every pass is LOAD-BEARING, not an optimisation.  Picking
 * the pivot once and swapping surviving remainders into place mid-sweep is
 * equally correct and numerically catastrophic: the multiplier
 * quotient(M[i,t], M[t,t]) explodes once the pivot has been ground small
 * while the rest of its row has not, and the inflated rows are then fed back
 * in as pivots.  Measured on the 4x5 matrix in test_diagonalise: past 2000
 * decimal digits, no result in ten minutes.  See the spec, phase 1. */
%snf_clear_cross(M, U, V, t, m, n) := block([dirty, q, pos],
  dirty : true,
  while dirty do (
    dirty : false,
    pos : %snf_pivot(M, t, m, n),
    if pos # false then (
      %snf_row_swap(M, U, t, pos[1]),
      %snf_col_swap(M, V, t, pos[2]),
      for i:t+1 thru m do
        if M[i,t] # 0 then (
          q : quotient(M[i,t], M[t,t]),
          %snf_row_addmul(M, U, i, t, -q),
          if M[i,t] # 0 then dirty : true),
      for j:t+1 thru n do
        if M[t,j] # 0 then (
          q : quotient(M[t,j], M[t,t]),
          %snf_col_addmul(M, V, j, t, -q),
          if M[t,j] # 0 then dirty : true))),
  'done)$

/* Diagonalise M.  Stops as soon as the active submatrix is entirely zero,
   which is what puts the zero diagonal entries last. */
%snf_diagonalise(M, U, V, m, n) := block([lim, stop],
  lim : min(m, n),
  stop : false,
  for t:1 thru lim while not stop do
    if %snf_pivot(M, t, m, n) = false then stop : true
    else %snf_clear_cross(M, U, V, t, m, n),
  'done)$
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `maxima --very-quiet -b test_smith_normal_form.mac`
Expected: `Results: 97 passed, 0 failed`

- [ ] **Step 5: Commit**

```bash
git add smith_normal_form.mac test_smith_normal_form.mac
git commit -m "feat: diagonalisation by per-pass minimum-magnitude pivoting"
```

---

### Task 4: Divisibility chain

**Files:**
- Modify: `smith_normal_form.mac`
- Modify: `test_smith_normal_form.mac`

**Interfaces:**
- Consumes: the operations from Task 2.
- Produces:
  - `%snf_fix_pair(M, U, V, i, j)` → `'done`; given `M` diagonal with
    `M[i,i]` and `M[j,j]` nonzero and `i < j`, leaves the pair as
    `(±gcd, ±lcm)` and `M` diagonal again
  - `%snf_chain(M, U, V, r)` → `'done`; given `M` diagonal with `r` nonzero
    diagonal entries, enforces `M[i,i] | M[j,j]` for all `i < j <= r`

- [ ] **Step 1: Write the failing test**

Insert into `test_smith_normal_form.mac`, above `run_all_tests`:

```maxima
/* Does |M[i,i]| divide |M[i+1,i+1]| all along the diagonal? */
%snf_chain_holds(M) := block([sz, lim, ok],
  sz : matrix_size(M),
  lim : min(sz[1], sz[2]),
  ok : true,
  for i:1 thru lim-1 do
    if M[i,i] # 0 and remainder(M[i+1,i+1], M[i,i]) # 0 then ok : false,
  ok)$

test_chain() := block([A, M, U, V, sz],
  print("Task 4: divisibility chain"),

  /* one pair, coprime */
  A : matrix([2,0],[0,3]),
  M : copymatrix(A), U : ident(2), V : ident(2),
  %snf_fix_pair(M, U, V, 1, 2),
  check("fix_pair turns (2,3) into gcd and lcm",
        [abs(M[1,1]), abs(M[2,2])], [1, 6]),
  check_bool("fix_pair leaves M diagonal", %snf_is_diagonal(M)),
  check_bool("fix_pair preserves U.M.V", zeromatrixp(expand(U.M.V - A))),
  check_bool("fix_pair keeps U unimodular", member(determinant(U), [1,-1])),
  check_bool("fix_pair keeps V unimodular", member(determinant(V), [1,-1])),

  /* one pair, sharing a factor */
  A : matrix([6,0],[0,10]),
  M : copymatrix(A), U : ident(2), V : ident(2),
  %snf_fix_pair(M, U, V, 1, 2),
  check("fix_pair turns (6,10) into gcd and lcm",
        [abs(M[1,1]), abs(M[2,2])], [2, 30]),
  check_bool("fix_pair on (6,10) preserves U.M.V",
             zeromatrixp(expand(U.M.V - A))),

  /* one pair, negative entries */
  A : matrix([-4,0],[0,-6]),
  M : copymatrix(A), U : ident(2), V : ident(2),
  %snf_fix_pair(M, U, V, 1, 2),
  check("fix_pair on negatives gives gcd and lcm in magnitude",
        [abs(M[1,1]), abs(M[2,2])], [2, 12]),
  check_bool("fix_pair on negatives preserves U.M.V",
             zeromatrixp(expand(U.M.V - A))),

  /* non-adjacent pair inside a larger matrix */
  A : matrix([1,0,0],[0,4,0],[0,0,6]),
  M : copymatrix(A), U : ident(3), V : ident(3),
  %snf_fix_pair(M, U, V, 2, 3),
  check("fix_pair works on a non-adjacent pair",
        [abs(M[2,2]), abs(M[3,3])], [2, 12]),
  check_bool("fix_pair on (2,3) leaves M diagonal", %snf_is_diagonal(M)),
  check_bool("fix_pair on (2,3) preserves U.M.V",
             zeromatrixp(expand(U.M.V - A))),

  /* the full chain pass */
  for A in [matrix([2,0],[0,3]),
            matrix([6,0,0],[0,10,0],[0,0,15]),
            matrix([4,0,0],[0,6,0],[0,0,9]),
            matrix([-6,0],[0,-35]),
            matrix([12,0,0,0],[0,8,0,0],[0,0,20,0],[0,0,0,0])] do (
    sz : matrix_size(A),
    M : copymatrix(A),
    U : ident(sz[1]),
    V : ident(sz[2]),
    %snf_chain(M, U, V, block([c], c : 0,
                              for i:1 thru min(sz[1],sz[2]) do
                                if M[i,i] # 0 then c : c + 1,
                              c)),
    check_bool(sconcat("chain holds for ", string(A)), %snf_chain_holds(M)),
    check_bool(sconcat("chain leaves ", string(A), " diagonal"),
               %snf_is_diagonal(M)),
    check_bool(sconcat("chain preserves U.M.V for ", string(A)),
               zeromatrixp(expand(U.M.V - A)))),

  /* the chain must not disturb an already-correct diagonal */
  A : matrix([1,0,0],[0,2,0],[0,0,4]),
  M : copymatrix(A), U : ident(3), V : ident(3),
  %snf_chain(M, U, V, 3),
  check("chain leaves an already-valid diagonal untouched", M, A)
)$
```

Add `test_chain(),` to `run_all_tests()` after `test_diagonalise(),`.

- [ ] **Step 2: Run the test to verify it fails**

Run: `maxima --very-quiet -b test_smith_normal_form.mac`
Expected: `Results: 97 passed, 28 failed` — `%snf_fix_pair` and `%snf_chain`
are undefined, so every pair assertion fails and the chain assertions fail on
the matrices that actually need fixing.

- [ ] **Step 3: Implement the chain phase**

Append to `smith_normal_form.mac`:

```maxima
/* ------------------------------------------------------------------
 * Phase 2: divisibility chain.
 * ------------------------------------------------------------------ */

/* M is diagonal, M[i,i] and M[j,j] are nonzero, i < j.  Replace the pair by
 * (gcd, lcm) up to sign, using only elementary operations.
 *
 * Adding row j to row i makes the 2x2 sub-block on rows {i,j} x columns
 * {i,j} read [[a, b], [0, b]] -- and because M was diagonal those four
 * entries are the ONLY nonzero entries in those two rows and two columns, so
 * full-row and full-column operations stay confined to the block.
 *
 * Euclid on columns i and j, driven by row i, then reduces row i to (g, 0)
 * with g = +-gcd(a,b).  The final division is exact: writing the column
 * operations as a unimodular C, row j of the block is (0,b).C = b*(row 2 of
 * C), so all of it is a multiple of b, and g divides b.
 *
 * The block is left as diag(g, +-a*b/g): the determinant of the block is
 * preserved up to sign by unimodular operations, so g * M[j,j] = +-a*b. */
%snf_fix_pair(M, U, V, i, j) := block([q, g],
  %snf_row_addmul(M, U, i, j, 1),
  while M[i,j] # 0 do (
    q : quotient(M[i,i], M[i,j]),
    %snf_col_addmul(M, V, i, j, -q),
    %snf_col_swap(M, V, i, j)),
  g : M[i,i],
  q : quotient(M[j,i], g),
  %snf_row_addmul(M, U, j, i, -q),
  'done)$

/* Enforce M[i,i] | M[j,j] for every i < j <= r.  Running j over ALL later
   indices for each i -- rather than adjacent pairs only -- means that after
   the i-th outer iteration M[i,i] divides every later diagonal entry, so one
   pass suffices and no convergence loop is needed.  Replacing M[i,i] by a
   divisor of itself cannot break divisibility already established for an
   earlier index. */
%snf_chain(M, U, V, r) := block(
  for i:1 thru r-1 do
    for j:i+1 thru r do
      if remainder(M[j,j], M[i,i]) # 0 then %snf_fix_pair(M, U, V, i, j),
  'done)$
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `maxima --very-quiet -b test_smith_normal_form.mac`
Expected: `Results: 125 passed, 0 failed`

- [ ] **Step 5: Commit**

```bash
git add smith_normal_form.mac test_smith_normal_form.mac
git commit -m "feat: divisibility chain phase via pairwise gcd/lcm exchange"
```

---

### Task 5: Sign normalisation and the `smith_normal_form` entry point

**Files:**
- Modify: `smith_normal_form.mac`
- Modify: `test_smith_normal_form.mac`

**Interfaces:**
- Consumes: `%snf_validate`, `%snf_diagonalise`, `%snf_chain`,
  `%snf_row_negate`.
- Produces:
  - `%snf_normalise_signs(M, U, lim)` → `'done`
  - `%snf_core(A, want_transforms)` → `[U, M, V]`; `U` and `V` are `false`
    when `want_transforms` is `false`
  - `smith_normal_form(A)` → `[U, S, V]`

- [ ] **Step 1: Write the failing test**

Insert into `test_smith_normal_form.mac`, above `run_all_tests`:

```maxima
/* THE CONTRACT, IN ONE PLACE.  Returns the list of properties that failed,
   empty when the result is correct.  The reference implementation this
   replaces checked only the first of these, which is why its unnormalised
   signs went unnoticed for as long as they did.
   Task 7's randomised sweep calls this same function -- it is deliberately
   silent and list-returning so that 330 matrices cost one assertion rather
   than four thousand. */
%snf_faults(A) := block([r, U, S, V, sz, m, n, lim, bad, nz],
  r : smith_normal_form(A),
  U : r[1],
  S : r[2],
  V : r[3],
  sz : matrix_size(A),
  m : sz[1],
  n : sz[2],
  lim : min(m, n),
  bad : [],
  /* Shapes first, and bail out if any is wrong.  Every later check either
     multiplies the three factors together or takes a determinant, and both
     throw on a mis-shaped matrix -- so a shape fault reported after them
     would abort the run instead of naming itself.  Measured: a wrong-shaped
     S makes U.S.V raise "nonconformable matrices", and a non-square U makes
     determinant raise "matrix must be square". */
  if matrix_size(U) # [m,m] then bad : cons("U is m x m", bad),
  if matrix_size(S) # [m,n] then bad : cons("S is m x n", bad),
  if matrix_size(V) # [n,n] then bad : cons("V is n x n", bad),
  if bad # [] then return(bad),
  if not zeromatrixp(expand(U.S.V - A)) then bad : cons("A = U.S.V", bad),
  if not %snf_is_diagonal(S) then bad : cons("S is diagonal", bad),
  for i:1 thru lim do
    if S[i,i] < 0 then bad : cons("S has no negative entry", bad),
  if not %snf_zeros_last(S) then bad : cons("S has its zeros last", bad),
  if not %snf_chain_holds(S) then bad : cons("S satisfies the chain", bad),
  if not member(determinant(U), [1,-1]) then bad : cons("det U is +-1", bad),
  if not member(determinant(V), [1,-1]) then bad : cons("det V is +-1", bad),
  if not every(lambda([e], integerp(e)),
               append(flatten(args(U)), flatten(args(S)), flatten(args(V))))
    then bad : cons("U, S, V are integer matrices", bad),
  nz : 0,
  for i:1 thru lim do if S[i,i] # 0 then nz : nz + 1,
  if nz # rank(A) then bad : cons("divisor count is the rank", bad),
  bad)$

/* One assertion per matrix.  On failure `check` prints the fault list on its
   "actual:" line, so the properties that broke are still named. */
%snf_check(label, A) :=
  check(sconcat(label, ": satisfies the full contract"), %snf_faults(A), [])$

test_signs_and_toplevel() := block([A, M, U],
  print("Task 5: signs and the top-level entry point"),

  A : matrix([-4,0],[0,6]),
  M : copymatrix(A),
  U : ident(2),
  %snf_normalise_signs(M, U, 2),
  check("normalise_signs flips only the negative entry",
        M, matrix([4,0],[0,6])),
  check_bool("normalise_signs preserves U.M", zeromatrixp(expand(U.M - A))),
  check_bool("normalise_signs keeps U unimodular",
             member(determinant(U), [1,-1])),

  /* the full contract, over every shape and degeneracy in the spec */
  %snf_check("2x2 rank 1",       matrix([1,2],[2,4])),
  %snf_check("2x2 rank 1 again", matrix([2,4],[1,2])),
  %snf_check("2x2 zero",         matrix([0,0],[0,0])),
  %snf_check("3x3 rank 2",       matrix([1,2,3],[4,5,6],[7,8,9])),
  %snf_check("tall 3x2",         matrix([1,2],[3,4],[5,6])),
  %snf_check("tall 3x2 rank 1",  matrix([1,2],[2,4],[3,6])),
  %snf_check("wide 2x3",         matrix([1,2,3],[4,5,6])),
  %snf_check("1x1 positive",     matrix([5])),
  %snf_check("1x1 zero",         matrix([0])),
  %snf_check("1x1 negative",     matrix([-2])),
  %snf_check("diagonal 2,3",     matrix([2,0],[0,3])),
  %snf_check("interior zero",    matrix([1,0,0],[0,0,0],[0,0,5])),
  %snf_check("first column zero", matrix([0,1],[0,2])),
  %snf_check("zero rows",        matrix([4,6,0],[0,0,0],[0,0,0])),
  %snf_check("1x4 zero",         matrix([0,0,0,0])),
  %snf_check("4x1",              matrix([2],[4],[6],[8])),
  %snf_check("all entries equal", matrix([2,2],[2,2])),
  %snf_check("negative diagonal", matrix([-4,0],[0,-6])),
  %snf_check("chain 2,3,5",      matrix([2,0,0],[0,3,0],[0,0,5])),
  %snf_check("chain 6,10,15",    matrix([6,0,0],[0,10,0],[0,0,15])),
  %snf_check("large entries",
             matrix([123456789, 987654321],[1122334455, 5544332211])),

  /* the reference implementation's own corpus */
  %snf_check("reference 5x7",
             matrix([1,2,3,4,5,6,7],[1,0,1,0,1,0,1],[2,4,5,6,1,1,1],
                    [1,4,2,5,2,0,0],[0,0,1,1,2,2,3])),
  %snf_check("reference 4x4 a",
             matrix([-6,111,-36,6],[5,-672,210,74],[0,-255,81,24],
                    [-7,255,-81,-10])),
  %snf_check("reference 4x4 b",
             matrix([9,23,1,0],[3,4,-40,33],[1,0,-28,23],[31,79,1,2])),
  %snf_check("pathological 4x5",
             matrix([-343,-105,366,-236,217], [-120,31,-309,-137,361],
                    [-156,355,-45,104,-131],  [59,138,-112,251,-65])),

  /* S is unique, so it can be asserted outright.  The third of these is the
     case where the reference returns diag(1,-3,0). */
  check("exact S for diag(2,3)",
        second(smith_normal_form(matrix([2,0],[0,3]))),
        matrix([1,0],[0,6])),
  check("exact S for a rank-1 2x2",
        second(smith_normal_form(matrix([1,2],[2,4]))),
        matrix([1,0],[0,0])),
  check("exact S has no negative entry where the reference does",
        second(smith_normal_form(matrix([1,2,3],[4,5,6],[7,8,9]))),
        matrix([1,0,0],[0,3,0],[0,0,0])),
  check("exact S for a tall matrix",
        second(smith_normal_form(matrix([1,2],[3,4],[5,6]))),
        matrix([1,0],[0,2],[0,0])),

  /* validation reaches the public entry point, not just the helper */
  check_errors("public entry rejects a non-matrix",
               errcatch(smith_normal_form(5))),
  check_errors("public entry rejects a symbolic entry",
               errcatch(smith_normal_form(matrix([1,zz]))))
)$
```

Add `test_signs_and_toplevel(),` to `run_all_tests()` after `test_chain(),`.

- [ ] **Step 2: Run the test to verify it fails**

Run: `maxima --very-quiet -b test_smith_normal_form.mac`
Expected: a `Results:` line with roughly 34 failures — but note this task's
test can also **abort the whole run** rather than report failures, because
`%snf_check` indexes into the noun form returned by the undefined
`smith_normal_form`. Either outcome counts as red; if the run aborts, no
`Results:` line is printed at all.

- [ ] **Step 3: Implement signs, the core, and the public entry point**

Append to `smith_normal_form.mac`:

```maxima
/* ------------------------------------------------------------------
 * Phase 3: signs.
 * ------------------------------------------------------------------ */

/* M is diagonal.  Make every diagonal entry non-negative by negating rows,
   which touches U only -- V is left alone.  This runs AFTER the chain phase,
   because phase 2 leaves its pair correct only up to sign and would otherwise
   reintroduce negatives that had already been removed. */
%snf_normalise_signs(M, U, lim) := block(
  for i:1 thru lim do
    if M[i,i] < 0 then %snf_row_negate(M, U, i),
  'done)$

/* ------------------------------------------------------------------
 * Public API
 * ------------------------------------------------------------------ */

/* The shared driver.  want_transforms = false skips U and V entirely: the
   elementary operations accept `false` and simply do not track.  That is not
   only a speed win -- U and V grow far faster than S (measured: 582 digits
   against 49 on a random 8x8 of 7-digit integers), so the caller who only
   wants divisors avoids the blowup rather than paying for it. */
%snf_core(A, want_transforms) := block([sz, m, n, M, U, V, lim, r],
  sz : %snf_validate(A),
  m : sz[1],
  n : sz[2],
  M : copymatrix(A),   /* matrix assignment ALIASES in Maxima; without this
                          the caller's matrix would be destroyed */
  U : if want_transforms then ident(m) else false,
  V : if want_transforms then ident(n) else false,
  lim : min(m, n),
  %snf_diagonalise(M, U, V, m, n),
  r : 0,
  for i:1 thru lim do
    if M[i,i] # 0 then r : r + 1,
  %snf_chain(M, U, V, r),
  %snf_normalise_signs(M, U, lim),
  [U, M, V])$

/* [U, S, V] with A = U . S . V.  Note the convention: V is used directly,
   NOT transposed. */
smith_normal_form(A) := %snf_core(A, true)$
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `maxima --very-quiet -b test_smith_normal_form.mac`
Expected: `Results: 159 passed, 0 failed`.

**On the expected counts in this plan:** they are derived by counting the
assertions in each task's test code, not by having run it. Treat `0 failed`
and the presence of a `Results:` line as the binding requirement; if a total
is off by a few, recount rather than assuming something is broken.

- [ ] **Step 5: Commit**

```bash
git add smith_normal_form.mac test_smith_normal_form.mac
git commit -m "feat: sign normalisation and the smith_normal_form entry point"
```

---

### Task 6: `smith_normal_form_S` and `elementary_divisors`

**Files:**
- Modify: `smith_normal_form.mac`
- Modify: `test_smith_normal_form.mac`

**Interfaces:**
- Consumes: `%snf_core`.
- Produces: `smith_normal_form_S(A)` → `S`; `elementary_divisors(A)` → list.

- [ ] **Step 1: Write the failing test**

Insert into `test_smith_normal_form.mac`, above `run_all_tests`:

```maxima
test_fast_paths() := block([corpus, A],
  print("Task 6: S-only and divisor-only entry points"),
  corpus : [matrix([1,2],[2,4]),
            matrix([0,0],[0,0]),
            matrix([1,2,3],[4,5,6],[7,8,9]),
            matrix([1,2],[3,4],[5,6]),
            matrix([1,2,3],[4,5,6]),
            matrix([5]),
            matrix([0]),
            matrix([-2]),
            matrix([2,0],[0,3]),
            matrix([6,0,0],[0,10,0],[0,0,15]),
            matrix([1,2,3,4,5,6,7],[1,0,1,0,1,0,1],[2,4,5,6,1,1,1],
                   [1,4,2,5,2,0,0],[0,0,1,1,2,2,3]),
            matrix([9,23,1,0],[3,4,-40,33],[1,0,-28,23],[31,79,1,2])],

  /* the fast path must never diverge from the full one */
  for A in corpus do
    check_bool(sconcat("S fast path agrees with the full form for ",
                       string(matrix_size(A))),
               smith_normal_form_S(A) = second(smith_normal_form(A))),

  /* divisors are exactly the nonzero diagonal of that S */
  for A in corpus do block([S, expected, lim],
    S : smith_normal_form_S(A),
    lim : min(first(matrix_size(S)), second(matrix_size(S))),
    expected : [],
    for i:1 thru lim do
      if S[i,i] # 0 then expected : endcons(S[i,i], expected),
    check(sconcat("divisors match the diagonal for ",
                  string(matrix_size(A))),
          elementary_divisors(A), expected)),

  check("divisors of diag(6,10,15)",
        elementary_divisors(matrix([6,0,0],[0,10,0],[0,0,15])), [1,30,30]),
  check("divisors of a rank-1 matrix",
        elementary_divisors(matrix([1,2],[2,4])), [1]),
  check("divisors of the zero matrix",
        elementary_divisors(matrix([0,0],[0,0])), []),
  check("divisors of a 1x1 negative",
        elementary_divisors(matrix([-2])), [2]),

  /* for a NONSINGULAR square matrix the divisors multiply to |det| */
  for A in [matrix([2,0],[0,3]),
            matrix([6,0,0],[0,10,0],[0,0,15]),
            matrix([123456789, 987654321],[1122334455, 5544332211])] do
    check(sconcat("divisors multiply to |det| for ", string(matrix_size(A))),
          block([p], p : 1,
                for d in elementary_divisors(A) do p : p * d,
                p),
          abs(determinant(A))),

  /* S(transpose(A)) = transpose(S(A)) -- an independent check that catches
     row/column asymmetry in the algorithm */
  for A in corpus do
    check_bool(sconcat("S commutes with transpose for ",
                       string(matrix_size(A))),
               smith_normal_form_S(transpose(A))
                 = transpose(smith_normal_form_S(A))),

  /* Identity, not just agreement.  Every other fast-path assertion compares
     smith_normal_form_S against second(smith_normal_form(...)) -- which a
     projection-out implementation would satisfy too.  Mutation-tested: with
     only the agreement checks, rewriting smith_normal_form_S as
     second(%snf_core(A, true)) passes the entire suite. */
  block([r], r : %snf_core(matrix([1,2],[3,4],[5,6]), false),
    check("core with no transforms forms no transforms",
          [first(r), third(r)], [false, false])),

  /* AMENDED (post-review, measured).  The assertion above was specified as
     "the sole assertion that holds the module to its documented performance
     promise".  That was false: it exercises %snf_core directly, so it proves
     only that the no-transform path EXISTS, not that smith_normal_form_S
     takes it.  Re-running the mutation with it in place still gave 212
     passed / 0 failed.  Closing the hole needs the argument itself observed.
     local(%snf_core) confines the stub to the inner block and restores the
     real definition on exit; `seen` is dynamically scoped, so the stub's
     assignment reaches the block's binding.  Negative control: the mutation
     now fails exactly this assertion (212 passed / 1 failed). */
  block([seen],
    local(%snf_core),
    seen : 'unset,
    %snf_core(A, want_transforms) := (seen : want_transforms,
                                      [false, matrix([1]), false]),
    smith_normal_form_S(matrix([1,2],[3,4])),
    check("smith_normal_form_S asks the core for no transforms",
          seen, false)),

  check_errors("S entry point validates its input",
               errcatch(smith_normal_form_S(matrix([1,zz])))),
  check_errors("divisors entry point validates its input",
               errcatch(elementary_divisors([1,2,3])))
)$
```

Add `test_fast_paths(),` to `run_all_tests()` after
`test_signs_and_toplevel(),`.

- [ ] **Step 2: Run the test to verify it fails**

Run: `maxima --very-quiet -b test_smith_normal_form.mac`
Expected: the previous task's assertions still pass; the new ones fail
against noun forms.

- [ ] **Step 3: Implement both entry points**

Append to `smith_normal_form.mac`:

```maxima
/* S alone.  Never forms U or V, so it neither spends time on the transform
   bookkeeping nor suffers its coefficient growth. */
smith_normal_form_S(A) := second(%snf_core(A, false))$

/* The nonzero elementary divisors [d1, ..., dr], non-decreasing, each
   dividing the next: d1 | d2 | ... | dr.
   Empty for the zero matrix. */
elementary_divisors(A) := block([S, lim, out],
  S : smith_normal_form_S(A),
  lim : min(first(matrix_size(S)), second(matrix_size(S))),
  out : [],
  for i:1 thru lim do
    if S[i,i] # 0 then out : endcons(S[i,i], out),
  out)$
```

- [ ] **Step 4: Run the test to verify it passes**

Run: `maxima --very-quiet -b test_smith_normal_form.mac`
Expected: a `Results:` line with `0 failed`.

- [ ] **Step 5: Commit**

```bash
git add smith_normal_form.mac test_smith_normal_form.mac
git commit -m "feat: smith_normal_form_S and elementary_divisors"
```

---

### Task 7: Randomised property sweep, and the defect regressions

**Files:**
- Modify: `test_smith_normal_form.mac`

**Interfaces:**
- Consumes: everything public, plus `%snf_faults` from Task 5.
- Produces: no new module functions — this task is test-only.

Random input is what caught the pivot defect during design; the fixed cases
alone did not. This task also pins the two reference defects that no earlier
test covers: the global-namespace leak and input mutation.

- [ ] **Step 1: Write the failing test**

Insert into `test_smith_normal_form.mac`, above `run_all_tests`:

```maxima
/* Reuses %snf_faults from Task 5 -- the contract lives in exactly one place.
   The fast-path agreement is checked alongside it here rather than inside
   %snf_faults, because %snf_faults is also used by Task 5, where
   smith_normal_form_S does not yet exist. */
%snf_sweep_faults(A) := append(
  %snf_faults(A),
  if smith_normal_form_S(A) # second(smith_normal_form(A))
    then ["S fast path agrees"] else [])$

test_random_sweep() := block([faults, A],
  print("Task 7: randomised property sweep"),
  set_random_state(make_random_state(20260810)),

  /* general matrices, several shapes and magnitudes */
  faults : [],
  for k:1 thru 150 do block([m, n, rng],
    m : 1 + random(5),
    n : 1 + random(5),
    rng : [1, 3, 10, 60, 400][1 + random(5)],
    A : genmatrix(lambda([i,j], random(2*rng+1) - rng), m, n),
    faults : append(faults, %snf_sweep_faults(A))),
  check("150 random matrices satisfy every property", faults, []),

  /* deliberately rank-deficient: outer products */
  faults : [],
  for k:1 thru 60 do block([m, n],
    m : 2 + random(4),
    n : 2 + random(4),
    A : genmatrix(lambda([i,j], random(11) - 5), m, 1)
        . genmatrix(lambda([i,j], random(11) - 5), 1, n),
    faults : append(faults, %snf_sweep_faults(A))),
  check("60 random rank-1 outer products satisfy every property",
        faults, []),

  /* deliberately rank-deficient: a duplicated row */
  faults : [],
  for k:1 thru 60 do block([m, n, kk],
    m : 2 + random(4),
    n : 2 + random(4),
    A : genmatrix(lambda([i,j], random(21) - 10), m, n),
    kk : 1 + random(m),
    A[kk] : A[1 + random(m)],
    faults : append(faults, %snf_sweep_faults(A))),
  check("60 random matrices with a duplicated row satisfy every property",
        faults, []),

  /* scaled matrices: this is what actually exercises the chain phase, since
     a common factor forces d1 > 1 and non-trivial divisibility */
  faults : [],
  for k:1 thru 60 do block([m, n, s],
    m : 2 + random(3),
    n : 2 + random(3),
    s : [2, 6, 12, 30, 210][1 + random(5)],
    A : s * genmatrix(lambda([i,j], random(9) - 4), m, n),
    faults : append(faults, %snf_sweep_faults(A))),
  check("60 random scaled matrices satisfy every property", faults, [])
)$

/* REGRESSIONS for the two remaining reference defects. */
test_hygiene() := block([A, before, leaked],
  print("Task 7: namespace and input hygiene"),

  /* Defect 3: the reference assigns an undeclared `j` and leaves it set in
     the global environment.  Each name is tested explicitly -- ev() is
     banned in this project, so there is no reflecting over a symbol list. */
  i : 'untouched,
  j : 'untouched,
  t : 'untouched,
  q : 'untouched,
  g : 'untouched,
  m : 'untouched,
  n : 'untouched,
  r : 'untouched,
  M : 'untouched,
  U : 'untouched,
  V : 'untouched,
  lim : 'untouched,
  dirty : 'untouched,
  pos : 'untouched,
  best : 'untouched,
  bi : 'untouched,
  bj : 'untouched,
  mu : 'untouched,
  nv : 'untouched,
  out : 'untouched,
  S : 'untouched,
  stop : 'untouched,
  sz : 'untouched,
  tmp : 'untouched,
  /* All three entry points, not just the first: `S` and `out` are locals of
     elementary_divisors alone, so a leak there would go unseen if only
     smith_normal_form ran.  The sentinel list covers every name any block in
     the module declares local -- that is the whole point of the test, since
     what it guards against is a future dropped declaration. */
  smith_normal_form(matrix([1,2,3],[4,5,6],[7,8,9])),
  smith_normal_form_S(matrix([1,2,3],[4,5,6],[7,8,9])),
  elementary_divisors(matrix([1,2,3],[4,5,6],[7,8,9])),
  leaked : [],
  if i # 'untouched then leaked : cons('i, leaked),
  if j # 'untouched then leaked : cons('j, leaked),
  if t # 'untouched then leaked : cons('t, leaked),
  if q # 'untouched then leaked : cons('q, leaked),
  if g # 'untouched then leaked : cons('g, leaked),
  if m # 'untouched then leaked : cons('m, leaked),
  if n # 'untouched then leaked : cons('n, leaked),
  if r # 'untouched then leaked : cons('r, leaked),
  if M # 'untouched then leaked : cons('M, leaked),
  if U # 'untouched then leaked : cons('U, leaked),
  if V # 'untouched then leaked : cons('V, leaked),
  if lim # 'untouched then leaked : cons('lim, leaked),
  if dirty # 'untouched then leaked : cons('dirty, leaked),
  if pos # 'untouched then leaked : cons('pos, leaked),
  if best # 'untouched then leaked : cons('best, leaked),
  if bi # 'untouched then leaked : cons('bi, leaked),
  if bj # 'untouched then leaked : cons('bj, leaked),
  if mu # 'untouched then leaked : cons('mu, leaked),
  if nv # 'untouched then leaked : cons('nv, leaked),
  if out # 'untouched then leaked : cons('out, leaked),
  if S # 'untouched then leaked : cons('S, leaked),
  if stop # 'untouched then leaked : cons('stop, leaked),
  if sz # 'untouched then leaked : cons('sz, leaked),
  if tmp # 'untouched then leaked : cons('tmp, leaked),
  check("no global is left bound after a call", leaked, []),
  kill(i, j, t, q, g, m, n, r, M, U, V, lim, dirty, pos, best,
       bi, bj, mu, nv, out, S, stop, sz, tmp),

  /* the input matrix is never mutated -- matrix assignment aliases in
     Maxima, so this is a real hazard, not a formality */
  A : matrix([2,4],[1,3]),
  before : matrix([2,4],[1,3]),
  smith_normal_form(A),
  check("smith_normal_form does not mutate its input", A, before),
  smith_normal_form_S(A),
  check("smith_normal_form_S does not mutate its input", A, before),
  elementary_divisors(A),
  check("elementary_divisors does not mutate its input", A, before)
)$
```

Add `test_random_sweep(),` and `test_hygiene(),` to `run_all_tests()` after
`test_fast_paths(),`.

- [ ] **Step 2: Run the tests**

Run: `maxima --very-quiet -b test_smith_normal_form.mac`

Expected: **`0 failed`.** This task is a special case — the implementation is
already complete, so these tests should pass on first run. That is the point:
they are regressions against defects the design was built to avoid, and a
failure here means an earlier task's implementation is wrong. If any fault
list comes back non-empty, do not adjust the test — fix the implementation.

The sweep runs 330 matrices through the full contract plus `rank()` and two
determinants each. Expect roughly one to two minutes.

- [ ] **Step 3: Commit**

```bash
git add test_smith_normal_form.mac
git commit -m "test: randomised property sweep, namespace and input-mutation regressions"
```

---

### Task 8: Documentation

**Files:**
- Modify: `README.md` (new section after the `linear_diophantine_conditions`
  section, which ends at the line before the next `##` heading)
- Modify: `CLAUDE.md` (the `## Tests` section)

**Interfaces:**
- Consumes: the finished public API.
- Produces: no code.

- [ ] **Step 1: Add the README section**

Append to `README.md`, following the structure of the
`## linear_diophantine_conditions` section above it:

````markdown
## smith_normal_form

A second companion tool, in its own file (`smith_normal_form.mac`), with **no
dependencies at all** — core Maxima, no external binary, no loaded packages.

Given an integer matrix `A` it computes the factorisation

```
A = U . S . V
```

where `U` and `V` are unimodular (`det = ±1`, so their inverses are integer
matrices too) and `S` is rectangular diagonal

```
S = diag(d1, ..., dr, 0, ..., 0),   d1 | d2 | ... | dr,   di > 0
```

The `di` are the elementary divisors and `r` is the rank. With those sign and
divisibility conditions **`S` is unique** for a given `A` — `U` and `V` are
not. Note the convention: `V` is used **directly**, not transposed.

### Public API

```maxima
smith_normal_form(A)    /* [U, S, V] with A = U . S . V */
smith_normal_form_S(A)  /* S alone; never forms U or V  */
elementary_divisors(A)  /* [d1, ..., dr], the nonzero divisors */
```

`A` may be any shape — square, wide, tall, rank-deficient, 1×1, all-zero.
Entries must be Maxima integers; anything else raises an error naming the
offending position, since Smith normal form over another ring is a different
algorithm.

```maxima
load("smith_normal_form.mac")$

smith_normal_form_S(matrix([2,0],[0,3]));
/* matrix([1,0],[0,6]) */

elementary_divisors(matrix([6,0,0],[0,10,0],[0,0,15]));
/* [1, 30, 30] */

block([r], r : smith_normal_form(matrix([1,2],[3,4],[5,6])),
       expand(r[1] . r[2] . r[3]));
/* matrix([1,2],[3,4],[5,6]) */
```

### Which entry point to use

`U` and `V` grow much faster than `S` — measured on random 8×8 matrices of
7-digit integers, 582 digits against 49. `S`'s growth is inherent (its entries
are ratios of gcd's of minors, so a 49-digit divisor there is the right
answer); the transform growth is not, and controlling it would need lattice
reduction, which is out of scope. **If you do not need `U` and `V`, use
`smith_normal_form_S` or `elementary_divisors`** — they never form the
transforms and so never pay for them.

### Tests

```sh
maxima --very-quiet -b test_smith_normal_form.mac
```

Independent of `test_diophantine_solver.mac`. Every matrix case is asserted
against the full contract — the factorisation, all three dimensions,
diagonality, non-negativity, zeros last, the divisibility chain, both
determinants, integrality, and rank agreement — followed by a randomised
sweep of 330 matrices including rank-deficient and common-factor families.
````

- [ ] **Step 2: Note the second test suite in CLAUDE.md**

In `CLAUDE.md`, the `## Tests` section currently opens "The whole suite is one
batch run". Replace that opening sentence with:

```markdown
The main suite is one batch run, and it is the gate for every change:
```

and after that section's existing `Results:` paragraph, add:

```markdown
Two sibling modules carry their own independent suites, neither of which is
covered by the run above:

```sh
maxima --very-quiet -b test_linear_diophantine_conditions.mac
maxima --very-quiet -b test_smith_normal_form.mac
```

Both end with the same `Results: <n> passed, <m> failed` line and the same
caveat: a run that dies mid-way prints no `Results:` line at all, so its
absence is a failure. `test_smith_normal_form.mac` runs in about a second,
randomised property sweep included.
```

- [ ] **Step 3: Verify the documented examples actually work**

Run each example from the README section verbatim:

```sh
maxima --very-quiet --batch-string='load("smith_normal_form.mac")$ smith_normal_form_S(matrix([2,0],[0,3]));'
maxima --very-quiet --batch-string='load("smith_normal_form.mac")$ elementary_divisors(matrix([6,0,0],[0,10,0],[0,0,15]));'
maxima --very-quiet --batch-string='load("smith_normal_form.mac")$ block([r], r : smith_normal_form(matrix([1,2],[3,4],[5,6])), expand(r[1] . r[2] . r[3]));'
```

Expected, in order: `matrix([1,0],[0,6])`, `[1,30,30]`,
`matrix([1,2],[3,4],[5,6])`. If any output differs, fix the README to match
the real output — never the other way round.

- [ ] **Step 4: Run the full test suite one last time**

Run both, and confirm the main suite is untouched by this work:

```sh
maxima --very-quiet -b test_smith_normal_form.mac
maxima --very-quiet -b test_diophantine_solver.mac
```

Expected: `0 failed` from the first, and the second's `Results:` line
unchanged from what it reported before this branch.

- [ ] **Step 5: Commit**

```bash
git add README.md CLAUDE.md
git commit -m "docs: document smith_normal_form and its independent test suite"
```

---

## Self-review notes

Spec coverage, section by section:

| Spec section | Task |
|---|---|
| Public API — three entry points | 5, 6 |
| Errors — `error()` on non-matrix / empty / non-integer | 1, and re-checked at the public boundary in 5, 6 |
| Representation and the invariant — five operations | 2 |
| Phase 1 — diagonalise, per-pass minimum pivot | 3 |
| Phase 2 — divisibility chain | 4 |
| Phase 3 — signs | 5 |
| Coefficient growth | measured in 3 (regression bound) and documented in 8 |
| Testing — the property validator | 5 (`%snf_faults`, wrapped by `%snf_check`) |
| Testing — corpus, exact `S`, shape and degeneracy coverage | 5 |
| Testing — structural properties (fast-path agreement, divisors, rank, det, transpose symmetry) | 5, 6 |
| Testing — regressions (tall, sign, global leak, validation) | 3, 5, 7 |
| Testing — randomised sweep | 7 |

The one deliberate departure: the spec lists "input is not mutated" under
structural properties, which lands in Task 7 with the other hygiene
regressions rather than Task 6, since it shares the aliasing rationale with
the namespace test.

## Amendment, 2026-08-10: the return shape gained two elements

`smith_normal_form(A)` now returns `[U, S, V, det U, det V]`, not `[U, S, V]`.
The task list and inlined source above show the three-element shape and the
pre-change signatures of the elementary operations; both are superseded by
`docs/superpowers/plans/2026-08-10-snf-transform-determinants.md`. Nothing
else in this plan changes — `S`, `smith_normal_form_S` and
`elementary_divisors` are exactly as specified here.
