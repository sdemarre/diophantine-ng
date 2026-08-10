# `smith_normal_form` transform determinants — implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make `smith_normal_form(A)` return `det U` and `det V` alongside the
factorisation, tracked for free during the algorithm instead of computed
afterwards by `determinant`.

**Architecture:** Every elementary operation multiplies a determinant by `-1`
(swap, negate) or `+1` (add-multiple). Two mutable one-element lists act as
sign boxes threaded through the operations that can flip a sign; `%snf_core`
creates them, reads them out at the end, and returns them as elements 4 and 5
of its list.

**Tech Stack:** Maxima 5.49 on SBCL. Core Maxima only — no packages, no
external dependencies.

**Spec:** `docs/superpowers/specs/2026-08-10-snf-transform-determinants-design.md`

## Global Constraints

- **Every assigned name is declared in its block's local list.** This is the
  module's stated house rule; a leaked global is defect 3 of the
  implementation it replaces. New locals must also be added to the sentinel
  in `test_hygiene`.
- **`ev()` is banned in this project.** There is no reflecting over a symbol
  list; each name is tested explicitly.
- **Guard with a type predicate, never `# false`.** With `prederror : false`
  an undecidable predicate makes `if` take *neither* branch. Existing code
  uses `matrixp(U)`; sign boxes use `listp(sU)`.
- **The gate for every change** is all three suites green:
  ```sh
  maxima --very-quiet -b test_diophantine_solver.mac
  maxima --very-quiet -b test_linear_diophantine_conditions.mac
  maxima --very-quiet -b test_smith_normal_form.mac
  ```
  Each ends with `Results: <n> passed, <m> failed`. **A run that dies mid-way
  prints no `Results:` line at all, so its absence is a failure** — read the
  line, do not just check for absence of the word FAIL.
- **The default branch is `master`. There is no `main`.** There is no remote;
  `git push` has nothing to push to. Work continues on the current
  `smith-normal-form` branch.
- Verified facts this plan depends on, all measured — do not re-derive:
  - Maxima lists alias on assignment **and through function parameters**:
    `flip(b) := block(if listp(b) then b[1] : -b[1], 'done)` called three
    times on `s : [1]` leaves `s = [-1]`, including through one level of
    nesting.
  - `listp(false)` is `false`, so passing `false` makes the flip inert.
  - Maxima multiple assignment errors on a length mismatch
    (`assignment: lists must be the same length`), which is why the shape
    change is a one-time break — but nothing in the repo destructures.

## File Structure

| File | Responsibility | Change |
|---|---|---|
| `smith_normal_form.mac` | the module | thread sign boxes; new return shape; header docs |
| `test_smith_normal_form.mac` | its independent suite | update 20 call sites; add sign assertions |
| `README.md` | user-facing API | public-API block only |
| `docs/superpowers/plans/2026-08-10-smith-normal-form.md` | the original plan | amendment noting the superseded return shape |

Final signatures after this plan. The two `addmul` operations are
**deliberately unchanged**: add-multiple has determinant 1, so the signature
tells a reader which operations can move a determinant.

```
%snf_row_swap(M, U, sU, i, k)              was (M, U, i, k)
%snf_row_addmul(M, U, i, k, q)             unchanged
%snf_row_negate(M, U, sU, i)               was (M, U, i)
%snf_col_swap(M, V, sV, j, l)              was (M, V, j, l)
%snf_col_addmul(M, V, j, l, q)             unchanged
%snf_clear_cross(M, U, V, sU, sV, t, m, n) was (M, U, V, t, m, n)
%snf_diagonalise(M, U, V, sU, sV, m, n)    was (M, U, V, m, n)
%snf_fix_pair(M, U, V, sV, i, j)           was (M, U, V, i, j)
%snf_chain(M, U, V, sV, r)                 was (M, U, V, r)
%snf_normalise_signs(M, U, sU, lim)        was (M, U, lim)
%snf_core(A, want_transforms)              unchanged signature, 5-list return
```

`%snf_fix_pair` and `%snf_chain` take `sV` only, not `sU`. That is correct,
not an oversight: `%snf_fix_pair` performs row add-multiples, column
add-multiples and column swaps, so only `det V` can move.

---

### Task 1: Track the sign through the module and return it

**Files:**
- Modify: `smith_normal_form.mac` (header, five elementary operations, four
  drivers, `%snf_core`)
- Modify: `test_smith_normal_form.mac` (20 call sites, plus new assertions)
- Modify: `README.md` (public-API block)
- Modify: `docs/superpowers/plans/2026-08-10-smith-normal-form.md` (amendment)

**Interfaces:**
- Consumes: nothing from earlier tasks.
- Produces: `smith_normal_form(A)` → `[U, S, V, dU, dV]` where `dU` and `dV`
  are Maxima integers in `{1,-1}`. `%snf_core(A, false)` → `[false, S,
  false, false, false]`. Later tasks assert against elements 4 and 5.

- [ ] **Step 1: Write the failing tests for the elementary operations**

In `test_smith_normal_form.mac`, `test_elementary` currently declares
`block([A, M, U, V], ...)`. Change that local list to
`block([A, M, U, V, sU, sV], ...)` and update the five operation blocks.
Replace lines 69–95 (from `M : copymatrix(A), U : ident(3), V : ident(3),`
preceding `%snf_row_swap(M, U, 1, 3)` through the `col addmul actually
applied` check) with:

```maxima
  M : copymatrix(A), U : ident(3), V : ident(3), sU : [1], sV : [1],
  %snf_row_swap(M, U, sU, 1, 3),
  check_bool("row swap preserves U.M.V", zeromatrixp(expand(U.M.V - A))),
  check_bool("row swap keeps U unimodular", member(determinant(U), [1,-1])),
  check("row swap actually swapped", M[1,1], 2),
  check("row swap tracks det U", sU[1], determinant(U)),

  M : copymatrix(A), U : ident(3), V : ident(3), sU : [1], sV : [1],
  %snf_row_addmul(M, U, 2, 1, -7),
  check_bool("row addmul preserves U.M.V", zeromatrixp(expand(U.M.V - A))),
  check_bool("row addmul keeps U unimodular", member(determinant(U), [1,-1])),
  check("row addmul actually applied", M[2,1], 1 - 7*3),

  M : copymatrix(A), U : ident(3), V : ident(3), sU : [1], sV : [1],
  %snf_row_negate(M, U, sU, 2),
  check_bool("row negate preserves U.M.V", zeromatrixp(expand(U.M.V - A))),
  check_bool("row negate keeps U unimodular", member(determinant(U), [1,-1])),
  check("row negate actually applied", M[2,1], -1),
  check("row negate tracks det U", sU[1], determinant(U)),

  M : copymatrix(A), U : ident(3), V : ident(3), sU : [1], sV : [1],
  %snf_col_swap(M, V, sV, 2, 3),
  check_bool("col swap preserves U.M.V", zeromatrixp(expand(U.M.V - A))),
  check_bool("col swap keeps V unimodular", member(determinant(V), [1,-1])),
  check("col swap actually swapped", M[1,2], 4),
  check("col swap tracks det V", sV[1], determinant(V)),

  M : copymatrix(A), U : ident(3), V : ident(3), sU : [1], sV : [1],
  %snf_col_addmul(M, V, 3, 1, 5),
  check_bool("col addmul preserves U.M.V", zeromatrixp(expand(U.M.V - A))),
  check_bool("col addmul keeps V unimodular", member(determinant(V), [1,-1])),
  check("col addmul actually applied", M[1,3], 4 + 5*3),
```

Then replace the mixed-sequence block (lines 101–114) with:

```maxima
  /* a long mixed sequence, since single operations can pass by luck */
  M : copymatrix(A), U : ident(3), V : ident(3), sU : [1], sV : [1],
  %snf_row_addmul(M, U, 3, 1, 4),
  %snf_col_addmul(M, V, 1, 2, -3),
  %snf_row_swap(M, U, sU, 1, 2),
  %snf_col_swap(M, V, sV, 1, 3),
  %snf_row_negate(M, U, sU, 3),
  %snf_col_addmul(M, V, 2, 3, 11),
  %snf_row_addmul(M, U, 1, 3, -2),
  check_bool("mixed sequence preserves U.M.V",
             zeromatrixp(expand(U.M.V - A))),
  check_bool("mixed sequence keeps U unimodular",
             member(determinant(U), [1,-1])),
  check_bool("mixed sequence keeps V unimodular",
             member(determinant(V), [1,-1])),
  check("mixed sequence tracks det U", sU[1], determinant(U)),
  check("mixed sequence tracks det V", sV[1], determinant(V)),
```

Then replace the no-op guard and optional-tracking blocks (lines 116–133)
with:

```maxima
  /* no-op guards.  The sign must NOT move for a call that does nothing --
     this is why the flip lives after the early return inside the operation,
     not at the call site. */
  M : copymatrix(A), U : ident(3), V : ident(3), sU : [1], sV : [1],
  %snf_row_swap(M, U, sU, 2, 2),
  %snf_row_addmul(M, U, 1, 2, 0),
  %snf_col_swap(M, V, sV, 3, 3),
  %snf_col_addmul(M, V, 2, 2, 4),
  check("degenerate operations change nothing", M, A),
  check("degenerate operations leave U alone", U, ident(3)),
  check("degenerate operations leave V alone", V, ident(3)),
  check("degenerate operations leave the U sign alone", sU, [1]),
  check("degenerate operations leave the V sign alone", sV, [1]),

  /* transform tracking is optional, and so is sign tracking */
  M : copymatrix(A),
  %snf_row_swap(M, false, false, 1, 2),
  %snf_row_addmul(M, false, 3, 1, 2),
  %snf_row_negate(M, false, false, 1),
  %snf_col_swap(M, false, false, 1, 2),
  %snf_col_addmul(M, false, 3, 1, 2),
  check_bool("operations run with no transform to track", matrixp(M))
```

- [ ] **Step 2: Run the suite to verify it fails**

```sh
maxima --very-quiet -b test_smith_normal_form.mac
```

Expected: FAIL. The new `sU`/`sV` arguments are read as the old `i`/`k`
positional arguments, so the run reports failures or dies with an index
error before the `Results:` line. Either is the expected red state.

- [ ] **Step 3: Add the sign boxes to the three elementary operations**

In `smith_normal_form.mac`, replace `%snf_row_swap`, `%snf_row_negate` and
`%snf_col_swap` with these. `%snf_row_addmul` and `%snf_col_addmul` are not
touched.

```maxima
/* swap rows i and k of M; compensate by swapping columns i and k of U.
   A swap multiplies det U by -1; sU records that, past the no-op guard so
   that i = k does not count. */
%snf_row_swap(M, U, sU, i, k) := block([n, tmp],
  if i = k then return('done),
  if listp(sU) then sU[1] : -sU[1],
  n : second(matrix_size(M)),
  for j:1 thru n do (
    tmp : M[i,j], M[i,j] : M[k,j], M[k,j] : tmp),
  if matrixp(U) then block([mu],
    mu : first(matrix_size(U)),
    for a:1 thru mu do (
      tmp : U[a,i], U[a,i] : U[a,k], U[a,k] : tmp)),
  'done)$
```

```maxima
/* negate row i of M; the operation is its own inverse, so negate column i
   of U.  Flipping one column of U flips only the sign of its determinant,
   which sU records. */
%snf_row_negate(M, U, sU, i) := block([n],
  if listp(sU) then sU[1] : -sU[1],
  n : second(matrix_size(M)),
  for j:1 thru n do M[i,j] : -M[i,j],
  if matrixp(U) then block([mu],
    mu : first(matrix_size(U)),
    for a:1 thru mu do U[a,i] : -U[a,i]),
  'done)$
```

```maxima
/* swap columns j and l of M; compensate by swapping rows j and l of V.
   A swap multiplies det V by -1; sV records that, past the no-op guard. */
%snf_col_swap(M, V, sV, j, l) := block([m, tmp],
  if j = l then return('done),
  if listp(sV) then sV[1] : -sV[1],
  m : first(matrix_size(M)),
  for i:1 thru m do (
    tmp : M[i,j], M[i,j] : M[i,l], M[i,l] : tmp),
  if matrixp(V) then block([nv],
    nv : second(matrix_size(V)),
    for b:1 thru nv do (
      tmp : V[j,b], V[j,b] : V[l,b], V[l,b] : tmp)),
  'done)$
```

- [ ] **Step 4: Extend the elementary-operations comment block**

In `smith_normal_form.mac`, the comment block above the operations currently
ends with the paragraph beginning "U (resp. V) may be `false`...". Append
this paragraph to it:

```
 * SIGN TRACKING.  det U and det V are +-1 by construction, but computing
 * them afterwards is unaffordable: measured, determinant(U) takes 15.2s at
 * n = 16 and does not finish in fifteen minutes at n = 18, because U and V
 * carry 700-digit entries.  Every operation here multiplies a determinant by
 * -1 (swap, negate) or +1 (add-multiple), so the sign is free to carry
 * along.  sU and sV are one-element lists used as mutable boxes -- Maxima
 * lists alias through function parameters, exactly as the matrices do.  The
 * flip sits AFTER each operation's own no-op guard, because only the
 * operation knows whether it acted; hoisting it to the call sites would mean
 * re-deriving `i = k` there, and hand-derived duplication of that kind is
 * what produced the sign defect in the implementation this replaces.  The
 * two addmul operations take no box on purpose: their determinant is 1, so
 * the signature says which operations can move a sign.  Guard with
 * listp(sU), never `# false`, for the prederror reason above.
```

- [ ] **Step 5: Thread the boxes through the four drivers**

Replace `%snf_clear_cross`, `%snf_diagonalise`, `%snf_fix_pair`,
`%snf_chain` and `%snf_normalise_signs` in `smith_normal_form.mac`. Only
the signatures and the calls change; all surrounding comments stay as they
are.

```maxima
%snf_clear_cross(M, U, V, sU, sV, t, m, n) := block([dirty, q, pos],
  dirty : true,
  while dirty do (
    dirty : false,
    pos : %snf_pivot(M, t, m, n),
    if pos # false then (
      %snf_row_swap(M, U, sU, t, pos[1]),
      %snf_col_swap(M, V, sV, t, pos[2]),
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
```

```maxima
%snf_diagonalise(M, U, V, sU, sV, m, n) := block([lim, stop],
  lim : min(m, n),
  stop : false,
  for t:1 thru lim while not stop do
    if %snf_pivot(M, t, m, n) = false then stop : true
    else %snf_clear_cross(M, U, V, sU, sV, t, m, n),
  'done)$
```

`%snf_fix_pair` takes `sV` and not `sU`: it performs row add-multiples,
column add-multiples and column swaps, so only `det V` can move. Add that
sentence to its existing comment block.

```maxima
%snf_fix_pair(M, U, V, sV, i, j) := block([q, g],
  %snf_row_addmul(M, U, i, j, 1),
  while M[i,j] # 0 do (
    q : quotient(M[i,i], M[i,j]),
    %snf_col_addmul(M, V, i, j, -q),
    %snf_col_swap(M, V, sV, i, j)),
  g : M[i,i],
  q : quotient(M[j,i], g),
  %snf_row_addmul(M, U, j, i, -q),
  'done)$
```

```maxima
%snf_chain(M, U, V, sV, r) := block(
  for i:1 thru r-1 do
    for j:i+1 thru r do
      if remainder(M[j,j], M[i,i]) # 0 then
        %snf_fix_pair(M, U, V, sV, i, j),
  'done)$
```

```maxima
%snf_normalise_signs(M, U, sU, lim) := block(
  for i:1 thru lim do
    if M[i,i] < 0 then %snf_row_negate(M, U, sU, i),
  'done)$
```

- [ ] **Step 6: Update `%snf_core` and the header's API block**

```maxima
%snf_core(A, want_transforms) := block([sz, m, n, M, U, V, sU, sV, lim, r],
  sz : %snf_validate(A),
  m : sz[1],
  n : sz[2],
  M : copymatrix(A),   /* matrix assignment ALIASES in Maxima; without this
                          the caller's matrix would be destroyed */
  U : if want_transforms then ident(m) else false,
  V : if want_transforms then ident(n) else false,
  sU : if want_transforms then [1] else false,
  sV : if want_transforms then [1] else false,
  lim : min(m, n),
  %snf_diagonalise(M, U, V, sU, sV, m, n),
  r : 0,
  for i:1 thru lim do
    if M[i,i] # 0 then r : r + 1,
  %snf_chain(M, U, V, sV, r),
  %snf_normalise_signs(M, U, sU, lim),
  [U, M, V,
   if listp(sU) then sU[1] else false,
   if listp(sV) then sV[1] else false])$
```

`smith_normal_form` and `smith_normal_form_S` keep their existing one-line
bodies unchanged — `second(...)` still reaches `S` in a five-element list.
Update the header's public API block to:

```
 * Public API:
 *   smith_normal_form(A)    -- [U, S, V, det U, det V] with A = U . S . V
 *   smith_normal_form_S(A)  -- S alone; never forms U or V
 *   elementary_divisors(A)  -- [d1, ..., dr], the nonzero divisors
```

and amend the `smith_normal_form` definition comment to:

```maxima
/* [U, S, V, dU, dV] with A = U . S . V, dU = det U and dV = det V, each +-1.
   The determinants are tracked during the factorisation, not computed from
   U and V afterwards -- see the sign-tracking note above.  Note the
   convention: V is used directly, NOT transposed. */
```

- [ ] **Step 7: Update the remaining test call sites**

These are mechanical signature updates in `test_smith_normal_form.mac`,
outside `test_elementary`. Each enclosing `block` local list gains `sU`
and/or `sV`, and each is initialised to `[1]` where the surrounding code
initialises `U : ident(...)`.

In `test_diagonalise` — add `sU, sV` to the block's local list, and in the
corpus loop, alongside `U : ident(sz[1]), V : ident(sz[2])` add
`sU : [1], sV : [1]`, then:

```maxima
    %snf_diagonalise(M, U, V, sU, sV, sz[1], sz[2]),
```

and add one assertion after the two unimodularity checks in that loop:

```maxima
    check(sconcat("diagonalise tracks det U and det V for ", string(sz)),
          [sU[1], sV[1]], [determinant(U), determinant(V)]),
```

For the pathological 4x5 regression case, add `sU : [1], sV : [1]` beside
`U : ident(4), V : ident(5)` and call
`%snf_diagonalise(M, U, V, sU, sV, 4, 5)`.

In `test_chain` — add `sV` to the block's local list, initialise `sV : [1]`
beside each `V : ident(...)`, and update all four `%snf_fix_pair` calls and
both `%snf_chain` calls:

```maxima
  %snf_fix_pair(M, U, V, sV, 1, 2),
  %snf_fix_pair(M, U, V, sV, 2, 3),
```

```maxima
    %snf_chain(M, U, V, sV, block([c], c : 0,
                                  for i:1 thru min(sz[1],sz[2]) do
                                    if M[i,i] # 0 then c : c + 1,
                                  c)),
```

```maxima
  %snf_chain(M, U, V, sV, 3),
```

Add one assertion after the first `fix_pair` block's existing checks:

```maxima
  check("fix_pair tracks det V", sV[1], determinant(V)),
```

In `test_signs_and_toplevel` — add `sU` to the block's local list, and:

```maxima
  U : ident(2), sU : [1],
  %snf_normalise_signs(M, U, sU, 2),
```

with one assertion after the existing unimodularity check:

```maxima
  check("normalise_signs tracks det U", sU[1], determinant(U)),
```

- [ ] **Step 8: Add the top-level return-shape tests**

In `test_signs_and_toplevel`, immediately before the `%snf_check` corpus
calls, insert:

```maxima
  /* the return shape, and that the tracked signs are the determinants */
  A : matrix([1,2,3],[4,5,6],[7,8,9]),
  block([r], r : smith_normal_form(A),
    check("smith_normal_form returns five elements", length(r), 5),
    check("element 4 is det U", r[4], determinant(r[1])),
    check("element 5 is det V", r[5], determinant(r[3])),
    check_bool("det U is +-1", member(r[4], [1,-1])),
    check_bool("det V is +-1", member(r[5], [1,-1]))),

  /* the fast path is untouched by the longer list */
  check("smith_normal_form_S still returns S",
        smith_normal_form_S(A), second(smith_normal_form(A))),
```

- [ ] **Step 9: Run the suite to verify it passes**

```sh
maxima --very-quiet -b test_smith_normal_form.mac
```

Expected: a `Results:` line printed, with `0 failed`. Confirm the line is
present — its absence means the run died.

- [ ] **Step 10: Run the other two suites**

```sh
maxima --very-quiet -b test_diophantine_solver.mac
maxima --very-quiet -b test_linear_diophantine_conditions.mac
```

Expected: both print `Results:` with `0 failed`. Neither loads
`smith_normal_form.mac` today, so this is a regression guard, not a
prediction of change.

- [ ] **Step 11: Update `README.md`**

In the `### Public API` block, change the first line to:

```maxima
smith_normal_form(A)    /* [U, S, V, det U, det V], A = U . S . V */
```

and add this paragraph immediately after the block:

```markdown
`det U` and `det V` are each `1` or `-1`. They are tracked as the
factorisation runs rather than computed from `U` and `V` afterwards: every
elementary operation multiplies a determinant by `-1` (a swap or a negation)
or leaves it alone (adding a multiple of one row to another), so carrying the
sign along costs no arithmetic. Computing them afterwards would not be
viable — `U` and `V` carry hundreds of digits per entry, and `determinant(U)`
was measured at 15.2s for a random 16×16 input and did not finish in fifteen
minutes at 18×18.
```

The worked example below it indexes `r[1] . r[2] . r[3]` and needs no
change.

- [ ] **Step 12: Amend the original plan document**

Append to `docs/superpowers/plans/2026-08-10-smith-normal-form.md`:

```markdown
## Amendment, 2026-08-10: the return shape gained two elements

`smith_normal_form(A)` now returns `[U, S, V, det U, det V]`, not `[U, S, V]`.
The task list and inlined source above show the three-element shape and the
pre-change signatures of the elementary operations; both are superseded by
`docs/superpowers/plans/2026-08-10-snf-transform-determinants.md`. Nothing
else in this plan changes — `S`, `smith_normal_form_S` and
`elementary_divisors` are exactly as specified here.
```

- [ ] **Step 13: Commit**

```bash
git add smith_normal_form.mac test_smith_normal_form.mac README.md \
        docs/superpowers/plans/2026-08-10-smith-normal-form.md
git commit -m "feat: return det U and det V from smith_normal_form

Tracked as the factorisation runs -- swap and negate multiply a determinant
by -1, add-multiple leaves it alone -- so the signs cost no arithmetic. The
flip lives inside each operation, past its own no-op guard, because only the
operation knows whether it acted.

Computing them afterwards is not viable at the sizes this module targets:
determinant(U) measured at 15.2s for a random 16x16 and no result in fifteen
minutes at 18x18, driven by 700-digit entries rather than by the determinant
algorithm."
```

---

### Task 2: Cover the signs in the contract check and the hygiene sentinel

**Files:**
- Modify: `test_smith_normal_form.mac` (`%snf_faults`, `test_hygiene`)

**Interfaces:**
- Consumes: `smith_normal_form(A)` → `[U, S, V, dU, dV]` from Task 1.
- Produces: nothing later tasks depend on.

`%snf_faults` is the contract in one place; the randomised sweep calls it, so
covering the signs there gets them checked across 330 matrices at one
assertion per matrix rather than four thousand assertions.

- [ ] **Step 1: Write the failing assertions in `%snf_faults`**

`%snf_faults` currently opens `block([r, U, S, V, sz, m, n, lim, bad, nz], ...)`
and binds `U : r[1], S : r[2], V : r[3]`. Change the local list to
`block([r, U, S, V, dU, dV, sz, m, n, lim, bad, nz], ...)` and add after
`V : r[3],`:

```maxima
  dU : r[4],
  dV : r[5],
```

Then, immediately after the two existing `determinant` faults, add:

```maxima
  if dU # determinant(U) then bad : cons("dU is det U", bad),
  if dV # determinant(V) then bad : cons("dV is det V", bad),
```

The existing `member(determinant(U), [1,-1])` faults stay. They are the
independent ground truth the tracking is checked against — a test that asked
the module how many swaps it made and believed the answer would prove
nothing — and they cost nothing at the sizes this suite uses.

Also add a length fault, placed with the other shape checks that run before
the bail-out, since a short list would make `r[4]` an out-of-range index in
everything below:

```maxima
  if length(r) # 5 then bad : cons("result has five elements", bad),
```

This line goes immediately before `if bad # [] then return(bad),`.

- [ ] **Step 2: Run to verify the new faults are exercised and pass**

```sh
maxima --very-quiet -b test_smith_normal_form.mac
```

Expected: PASS. The assertions are new but Task 1 already makes them true —
this step confirms the sweep now covers them rather than turning red. To
prove they are live rather than vacuous, temporarily change `dU : r[4]` to
`dU : -r[4]`, rerun, confirm the sweep fails, then revert.

- [ ] **Step 3: Widen the hygiene sentinel**

`test_hygiene` guards against a future dropped local declaration by naming
every local any block in the module declares. Task 1 added two, so add them
in all three places the sentinel names a symbol.

Beside the other `'untouched` initialisations:

```maxima
  sU : 'untouched,
  sV : 'untouched,
```

Beside the other leak checks:

```maxima
  if sU # 'untouched then leaked : cons('sU, leaked),
  if sV # 'untouched then leaked : cons('sV, leaked),
```

And in the `kill` call, which currently reads
`kill(i, j, t, q, g, m, n, r, M, U, V, lim, dirty, pos, best, bi, bj, mu,
nv, out, S, stop, sz, tmp)`, add `sU, sV` to the list.

- [ ] **Step 4: Run the suite**

```sh
maxima --very-quiet -b test_smith_normal_form.mac
```

Expected: `Results:` present, `0 failed`.

- [ ] **Step 5: Commit**

```bash
git add test_smith_normal_form.mac
git commit -m "test: cover the tracked signs in the contract check and sentinel

%snf_faults gains dU/dV faults, so the 330-matrix sweep checks them at one
assertion per matrix. The existing determinant(U) checks stay -- they are the
independent ground truth, and asking the module to confirm its own
bookkeeping would prove nothing. The hygiene sentinel grows to cover sU and
sV, which is the point of that test."
```

---

### Task 3: Prove the signs are available where `determinant` is not

**Files:**
- Modify: `test_smith_normal_form.mac` (`test_random_sweep`, or a new
  `test_large_n` added to `run_all_tests`)

**Interfaces:**
- Consumes: `smith_normal_form(A)` → `[U, S, V, dU, dV]` from Task 1.
- Produces: nothing.

This is the case that demonstrates the change's reason for existing. At
n = 16 the factorisation itself is fast; `determinant(U)` took 15.2s. Ground
truth here is a determinant modulo a prime — a helper **local to the test
file**, a test oracle and not part of the module's contract. It is one-sided
(a hypothetical `det = kp ± 1` would pass), which is acceptable for a
corroborating check at a size the exact check cannot reach.

- [ ] **Step 1: Write the modular determinant oracle**

Add to `test_smith_normal_form.mac`, above `run_all_tests`:

```maxima
/* Determinant of an integer matrix modulo a prime, by Gaussian elimination
   with every intermediate reduced -- O(n^3) small-integer operations, no
   coefficient growth.  This is a TEST ORACLE, not part of the module: it is
   how the large-n case gets a second opinion on det U at a size where
   determinant() is unaffordable.  Measured: 0.009s at n = 16 against 15.2s
   for determinant().  One-sided -- it cannot distinguish det = 1 from
   det = p + 1 -- which is why the small cases keep using determinant(). */
%snf_det_mod(M, p) := block([n, B, det, piv, f, tmp],
  n : first(matrix_size(M)),
  B : copymatrix(M),
  for i:1 thru n do
    for j:1 thru n do B[i,j] : mod(B[i,j], p),
  det : 1,
  for k:1 thru n do (
    piv : 0,
    for i:k thru n while piv = 0 do if B[i,k] # 0 then piv : i,
    if piv = 0 then return(det : 0),
    if piv # k then (
      for j:k thru n do (tmp : B[k,j], B[k,j] : B[piv,j], B[piv,j] : tmp),
      det : mod(-det, p)),
    det : mod(det * B[k,k], p),
    f : inv_mod(B[k,k], p),
    for i:k+1 thru n do
      if B[i,k] # 0 then block([c],
        c : mod(B[i,k] * f, p),
        for j:k thru n do B[i,j] : mod(B[i,j] - c*B[k,j], p))),
  det)$
```

- [ ] **Step 2: Write the failing test**

Add above `run_all_tests`:

```maxima
/* The point of tracking the signs rather than computing them.  n = 16 is
   chosen because it is where the two costs separate: the factorisation is
   quick, determinant(U) was measured at 15.2s, and n = 18 did not finish in
   fifteen minutes.  determinant() is deliberately NOT called here. */
test_large_n() := block([A, r, U, V, dU, dV, p],
  print("Task 8: signs at a size determinant cannot reach"),
  p : 2147483647,
  set_random_state(make_random_state(20260810)),
  A : genmatrix(lambda([i,j], random(2001) - 1000), 16, 16),
  r : smith_normal_form(A),
  U : r[1], V : r[3], dU : r[4], dV : r[5],
  check_bool("16x16 dU is +-1", member(dU, [1,-1])),
  check_bool("16x16 dV is +-1", member(dV, [1,-1])),
  check("16x16 dU agrees with det U mod p",
        mod(dU, p), %snf_det_mod(U, p)),
  check("16x16 dV agrees with det V mod p",
        mod(dV, p), %snf_det_mod(V, p)),
  /* the oracle is only meaningful if U really did grow -- if this ever
     drops to a handful of digits the case has stopped testing what it was
     written to test */
  check_bool("16x16 U really is a big-integer matrix",
             lmax(map(lambda([e], slength(string(abs(e)))),
                      flatten(args(U)))) > 50))$
```

Register it in `run_all_tests`, between `test_random_sweep()` and
`test_hygiene()`:

```maxima
  test_random_sweep(),
  test_large_n(),
  test_hygiene(),
```

- [ ] **Step 3: Run and confirm it passes and stays fast**

```sh
time maxima --very-quiet -b test_smith_normal_form.mac
```

Expected: `Results:` present with `0 failed`. The suite ran in 0.79s before
this task; note the new figure. If it exceeds roughly five seconds,
`determinant` is being reached somewhere it should not be — check that
`test_large_n` calls only `%snf_det_mod`.

- [ ] **Step 4: Confirm the oracle can actually fail**

Temporarily change `check("16x16 dU agrees with det U mod p", mod(dU, p), ...)`
to `mod(-dU, p)`, rerun, and confirm that assertion reports FAIL. Revert.
A test that cannot fail is not a test.

- [ ] **Step 5: Update the CLAUDE.md timing note**

`CLAUDE.md` states `test_smith_normal_form.mac` runs in about a second.
Replace that sentence with the figure measured in Step 3 if it has moved
materially; leave it if it has not.

- [ ] **Step 6: Commit**

```bash
git add test_smith_normal_form.mac CLAUDE.md
git commit -m "test: signs at n=16, where determinant() is unaffordable

Ground truth is a determinant mod a 31-bit prime, a helper local to the test
file. One-sided, which is why the small cases keep using determinant() -- but
it reaches a size determinant() cannot, and that size is the whole reason the
signs are tracked rather than computed."
```

---

## Self-Review

**Spec coverage.** Return shape → Task 1 Step 6. Mechanism, all five
operations and the `listp` guard → Task 1 Steps 3, 5. The "flip inside the
operation" rationale → Task 1 Step 4 (header) and the no-op guard test in
Step 1. Testing items 1–3 → Task 1 Steps 1, 7, 8 and Task 2 Step 1;
item 4 (sentinel) → Task 2 Step 3; item 5 (large n) → Task 3. Documentation
→ Task 1 Steps 4, 6, 11, 12. Out-of-scope items (rank) correctly absent.

**Placeholder scan.** No TBDs; every code step carries the actual code, and
the two "temporarily break it" steps name the exact edit and its expected
output.

**Type consistency.** `sU`/`sV` are one-element lists everywhere they are
constructed (`[1]`) and are read as `sU[1]`. `%snf_core` unwraps them to
plain integers before returning, so `r[4]`/`r[5]` are integers, never
lists — Task 2 and Task 3 both consume them as integers, and Task 1 Step 8
asserts `member(r[4], [1,-1])`, which is only true of the unwrapped form.
`%snf_fix_pair`/`%snf_chain` take `sV` alone in both the File Structure table
and Task 1 Step 5.

## Amendment, 2026-08-10: the length-fault placement in Task 2 Step 1 was wrong

Task 2 Step 1 (around what is now the plan's own lines 599–607) instructs
adding `if length(r) # 5 then bad : cons("result has five elements", bad),`
"immediately before `if bad # [] then return(bad),`" — i.e. beside the shape
faults, which sit below `U : r[1], S : r[2], V : r[3]`. That placement is
defective: a result of length 2 or less already dies on `r[3]`, a raw Maxima
"part: fell off the end" error, before execution ever reaches the length
check. It catches a length of 3 or 4 (where `r[3]` is still in range) but not
the shorter case the check exists to name.

The correct placement, applied during execution (commit `4345f1c`) and
completed by the whole-branch review: `bad : []` and the length check go
directly under `r : smith_normal_form(A)`, above every binding that indexes
`r` — including `U : r[1], S : r[2], V : r[3]`, not just `dU : r[4], dV :
r[5]` as first fixed. With an early `return`, because a short list must name
itself as a fault through the normal FAIL path rather than crash the run on
an out-of-range index. Nothing may index `r` until the length is known good.
