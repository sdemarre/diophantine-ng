# TODO item 9 — Sub-Orbit Closure Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Stop `%solve_hyperbolic_legendre` from silently dropping a whole solution class when `automorph_power > 1`, by closing the candidate seed set under the form's fundamental matrix automorph before the integrality gate.

**Architecture:** `%form_automorph` gains a fourth return value `M0` (the ε_fD¹ matrix, unnegated). A new pure helper `%form_coset_closure(pts, M0, k)` maps a list of integer pairs through `M0^1 … M0^(k−1)` and appends the results. `%solve_hyperbolic_legendre` calls it once, between seed accumulation and the lift gate. No other behaviour changes; the closure is a no-op when `k = 1`.

**Tech Stack:** Maxima 5.49 (SBCL). Single library file `diophantine_solver.mac`, single test file `test_diophantine_solver.mac`. No external packages.

## Global Constraints

- **Design authority:** `docs/superpowers/specs/2026-08-01-item9-suborbit-closure-design.md`. Where this plan and the spec disagree, the spec wins — report the discrepancy rather than silently choosing.
- **The default branch is `master`. There is no `main`.** There is no remote; do not push.
- **The suite is the gate for every change:** `maxima --very-quiet -b test_diophantine_solver.mac`, run from `/home/serge/src/diophantine`. It ends with `Results: <n> passed, <m> failed`. A run can also die mid-way with a Maxima error and print **no** `Results:` line at all — absence of that line is a failure, not a pass.
- **Baseline before any change: `634 passed, 0 failed`, ~9 s.**
- **`return` inside a `for` inside a `block` exits only the loop, not the block.** A `return` at the top level of a `block` does exit the block. Do not use `return` as a loop escape anywhere in this plan.
- **`prederror` defaults to `false`**, so `if <non-boolean> then A else B` takes *neither* branch silently. Guard on `integerp`/`is()`. This is also why `check_bool` can silently vanish (TODO item 19) — if an assertion prints neither PASS nor FAIL, that is the cause.
- **HOUSE RULE — quote data symbols.** `assoc` keys and tag comparisons are quoted (`'classes`, `'seed`, `'solutions`) on **both** the construction and the read side. Block locals are dynamically scoped, so a bare symbol means whatever the caller last bound it to.
- **HOUSE RULE — no sub-solver writes `infinite_p`.** It is derived once, by `%solve_diophantine_full`/`%answer_infinite_p`, from the emitted shape. Assert *shape* (`'classes` present vs `'solutions` present), never `infinite_p`, on a sub-solver result.
- **Accumulator style for new loops:** `cons` onto the front, `reverse` once at the end (TODO item 15). Do not add new `endcons` accumulators.
- **Looking up Maxima itself:** the manual is in the running Maxima, not on the web. `maxima --very-quiet --batch-string='describe("isqrt", exact);'` — one lookup per invocation.

## File Structure

| File | Responsibility | Change |
|---|---|---|
| `diophantine_solver.mac` | The library. Section with `%form_automorph` at `:1461`, `%solve_hyperbolic_legendre` at `:1689`. | Modify: `%form_automorph` returns `M0`; new `%form_coset_closure`; one call site in `%solve_hyperbolic_legendre`. |
| `test_diophantine_solver.mac` | The whole suite, one batch run. Helper `%tst_matmul` to be added; `test_form_automorph` at `:772`; `test_known_class_loss_item9` at `:2755`; registration list at `:3128`. | Modify: extend `test_form_automorph`; new `test_coset_closure_item9`; rewrite+rename `test_known_class_loss_item9`. |
| `docs/TODO.md` | The deferred-follow-ups ledger. | Modify: item 9 → RESOLVED; opening ⚠️ block; items 12, 18, 21(b). |

Task order is forced by dependency: Task 1 produces `M0`, Task 2 produces the helper, Task 3 consumes both. Tasks 4 and 5 are additive.

---

### Task 1: `%form_automorph` returns `M0` as a fourth element

**Files:**
- Modify: `diophantine_solver.mac:1461-1500` (`%form_automorph`)
- Test: `test_diophantine_solver.mac` — new helper `%tst_matmul` before `test_form_automorph` (`:772`), new assertions inside `test_form_automorph` before its closing `print("")` (`:829`)

**Interfaces:**
- Consumes: nothing from earlier tasks.
- Produces: `%form_automorph(a,b,c,d,e,D,kbound)` returns a **4-element** list `[Pm, sh, k, M0]`, where `M0 = [[r0, -fc*s0], [fa*s0, r0 + fb*s0]]` is built from `e4 = %pell_unit_4(fD)` with `r0 = (e4[1] - fb*e4[2])/2`, `s0 = e4[2]`. `M0` is **unnegated** and independent of which rung won, so `Pm = M0^k` or `Pm = -M0^k`. Elements `[1]`, `[2]`, `[3]` are unchanged. Task 3 reads `aut[4]`.
- Also produces: test helper `%tst_matmul(A, B)` — 2×2 nested-list matrix product, used again in Task 2.

- [ ] **Step 1: Write the failing test**

Insert this helper immediately **before** `test_form_automorph() := block(...)` at `test_diophantine_solver.mac:772`:

```maxima
/* 2×2 nested-list matrix product. The library represents matrices as nested
 * lists, not Maxima `matrix` objects, so `.` does not apply. */
%tst_matmul(A, B) := [[A[1][1]*B[1][1] + A[1][2]*B[2][1],
                       A[1][1]*B[1][2] + A[1][2]*B[2][2]],
                      [A[2][1]*B[1][1] + A[2][2]*B[2][1],
                       A[2][1]*B[1][2] + A[2][2]*B[2][2]]]$
```

Then insert these assertions inside `test_form_automorph`, immediately **before** its closing `print("")` (currently `test_diophantine_solver.mac:829`):

```maxima
  /* M0 — the FOURTH return value (TODO item 9). It is the ε_fD¹ matrix:
     unnegated, and independent of which rung won, so Pm = ±M0^k. The last two
     equations are non-primitive with k > 1 (cg=6,k=4 and cg=13,k=13), which is
     exactly the regime item 9's closure is for; a M0 built from the wrong rung
     or from D instead of fD fails there while passing on the primitive rows. */
  ok : true,
  for cf in [[1, 0, -2, 0, 0], [1, 0, -3, 0, 0], [1, 0, -5, 0, 0],
             [1, 0, -7, 3, -2], [-3, 1, 1, 2, -1], [5, -13, 1, -4, -4],
             [3, 5, -7, 2, -3], [-6, -6, 6, 2, -2], [26, -91, -26, -58, -59]] do
    block([aa, bb, cc2, res, Pm, M0, k, cg, fa, fb, fc, pw, i, rr, ss],
      aa : cf[1],  bb : cf[2],  cc2 : cf[3],
      res : %form_automorph(aa, bb, cc2, cf[4], cf[5], bb^2 - 4*aa*cc2, 4),
      Pm : res[1],  k : res[3],  M0 : res[4],
      cg : gcd(gcd(aa, bb), cc2),
      fa : aa/cg,  fb : bb/cg,  fc : cc2/cg,
      /* det 1 */
      if M0[1][1]*M0[2][2] - M0[1][2]*M0[2][1] # 1 then ok : false,
      /* the automorph identity on the PRIMITIVE form: r²+fb·r·s+fa·fc·s²=1 */
      rr : M0[1][1],
      ss : if fa # 0 then M0[2][1]/fa else -M0[1][2]/fc,
      if rr^2 + fb*rr*ss + fa*fc*ss^2 # 1 then ok : false,
      /* Pm = ±M0^k */
      pw : [[1, 0], [0, 1]],
      for i : 1 thru k do pw : %tst_matmul(M0, pw),
      if Pm # pw and Pm # -pw then ok : false),
  check_bool("automorph M0: det 1, primitive identity, Pm = ±M0^k", ok),

  /* the arity itself, so a consumer reading res[4] cannot silently get `false` */
  check("automorph returns 4 elements",
        length(%form_automorph(1, 0, -7, 3, -2, 28, 4)), 4),
```

- [ ] **Step 2: Run the suite to verify the new assertions fail**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -5`

Expected: `Results: 634 passed, 2 failed`. The two new assertions fail because `%form_automorph` still returns 3 elements, so `res[4]` is out of range and `length(...)` is 3.

If instead the run dies with no `Results:` line, the out-of-range `res[4]` raised rather than returning — that is still RED, but note it and continue.

- [ ] **Step 3: Add `M0` to `%form_automorph`**

In `diophantine_solver.mac`, extend the local list at `:1462`:

```maxima
  [cg, fa, fb, fc, fD, e4, cur, k, r, s, sh, idx, guard, M0],
```

Immediately after `e4 : %pell_unit_4(fD),` (`:1469`), insert:

```maxima

  /* M0 — the FUNDAMENTAL matrix automorph of the PRIMITIVE form, ε_fD¹.
     Returned as the fourth element for TODO item 9's sub-orbit closure.
     Two properties the caller depends on, neither of which holds for Pm:
       - UNNEGATED. The ladder below may flip (r,s) → (−r,−s) before building
         Pm; M0 never is. So Pm = ±M0^k, and the closure needs the generator,
         not the sign the shift happened to require.
       - INDEPENDENT OF THE RUNG. It is always the ε_fD¹ matrix, whereas Pm is
         the ε_fD^k one.
     Same parametrisation as the ladder body below — primitive coefficients and
     fD, never a,b,c and D (TODO item 8; see WHY fD AND NOT D above). */
  M0 : block([r0, s0],
    r0 : (e4[1] - fb*e4[2])/2,  s0 : e4[2],
    [[r0, -fc*s0], [fa*s0, r0 + fb*s0]]),
```

Then change the `throw` at `:1493` from

```maxima
      throw([ [[r, -fc*s], [fa*s, r + fb*s]], sh, k ]),
```

to

```maxima
      throw([ [[r, -fc*s], [fa*s, r + fb*s]], sh, k, M0 ]),
```

Leave the trailing `error(...)` at `:1496` alone — it is the exhaustion path and returns nothing.

- [ ] **Step 4: Update `%form_automorph`'s docstring**

In the header comment block above `%form_automorph`, immediately after the paragraph ending `...so every primitive form — the whole pinned corpus — is unaffected.` (`:1406`), insert:

```
 * RETURNS FOUR ELEMENTS: [Pm, shift, k, M0]. The fourth, M0, is the ε_fD¹
 * matrix — the form's FUNDAMENTAL matrix automorph — and satisfies
 * Pm = ±M0^k. It is UNNEGATED even when the ladder negated (r,s) to obtain an
 * integral shift, and it does not depend on which rung won. TODO item 9's
 * sub-orbit closure needs the generator rather than the emitted power: the
 * lift congruence is invariant under ⟨±M0^k⟩, not ⟨±M0⟩, so a class's orbit
 * splits into k cosets and %form_coset_closure walks M0^1 … M0^(k−1) to reach
 * the ones %form_norm1_seeds' PQa scan missed.
 * Every existing consumer indexes [1]/[2]/[3], so appending is compatible.
 *
```

- [ ] **Step 5: Run the suite to verify the new assertions pass**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -5`

Expected: `Results: 636 passed, 0 failed`. Two new assertions, nothing else moved — the closure is not wired in yet, so solver behaviour is unchanged.

If any *other* assertion moved, stop: appending to the return value should be inert. Report which one.

- [ ] **Step 6: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: %form_automorph returns the fundamental matrix automorph M0

Fourth return element, for TODO item 9's sub-orbit closure. M0 is the
eps_fD^1 matrix: unnegated (unlike Pm) and independent of which ladder
rung won, so Pm = ±M0^k. Same primitive parametrisation as the ladder
body, never D (TODO item 8).

Every existing consumer indexes [1]/[2]/[3], so appending is inert.
Suite: 636 passed, 0 failed (634 + 2)."
```

---

### Task 2: `%form_coset_closure` helper

**Files:**
- Modify: `diophantine_solver.mac` — new function immediately **after** `%form_automorph` ends (`:1500`, the `))$` line) and **before** `%invert_recurrence`'s docstring (`:1502`)
- Test: `test_diophantine_solver.mac` — new `test_coset_closure_item9()` immediately before `test_known_class_loss_item9` (`:2755`); registration in `run_all_tests` at `:3128`

**Interfaces:**
- Consumes: `%tst_matmul` from Task 1 (test side only).
- Produces: `%form_coset_closure(pts, M0, k)` → list of integer pairs. `pts` is a list of `[X, Y]` pairs; `M0` a 2×2 nested list; `k` a positive integer. Returns `pts` **unchanged and identical** when `k = 1`; otherwise `pts` followed by `M0^j·p` for each `p` in `pts` in order and each `j = 1 … k−1`, so `length(result) = k * length(pts)`. Raises on `k < 1` or non-integer `k`. Task 3 calls it as `raw : %form_coset_closure(raw, M0, kpow)`.

- [ ] **Step 1: Write the failing test**

Insert this complete function into `test_diophantine_solver.mac`, immediately **before** the `/* ========== TODO item 9 ... */` comment block that precedes `test_known_class_loss_item9` (currently starting near `:2690`):

```maxima
/* ========== TODO item 9: %form_coset_closure ==========
 *
 * The pure helper behind the sub-orbit closure. It knows nothing of forms,
 * lifts or PQa — it maps a list of integer pairs through powers of a matrix —
 * so it is tested in isolation here, and its effect on the solver is tested by
 * test_class_coverage_item9 below.
 *
 * M0 = [[3,4],[2,3]] is the fundamental automorph of x²−2y² (det 1, and
 * 3²−2·2² = 1), chosen because its orbit of [1,0] is hand-checkable:
 *   M0·[1,0] = [3,2],  M0·[3,2] = [17,12],  and 17²−2·12² = 289−288 = 1.
 *
 * EARLY EXIT: none. Flat sequence of check calls plus one `for` over a list
 * that always runs to completion. */
test_coset_closure_item9() := block([M0, pts, out, ok, p],
  print("--- TODO item 9: %form_coset_closure ---"),
  M0 : [[3, 4], [2, 3]],
  pts : [[1, 0], [3, 2]],

  /* k = 1 is the identity — this is what makes the fix a no-op for every
     primitive form and for every equation whose ladder stops at rung 1 */
  check("coset closure k=1 is the identity", %form_coset_closure(pts, M0, 1),
        pts),

  /* k = 3 on a single point: the point and its next two images, in order */
  out : %form_coset_closure([[1, 0]], M0, 3),
  check("coset closure k=3 points", out, [[1, 0], [3, 2], [17, 12]]),

  /* length is exactly k × input length, so nothing is dropped or duplicated */
  check("coset closure k=4 length",
        length(%form_coset_closure([[1, 0], [3, 2], [-1, 0]], M0, 4)), 12),

  /* the soundness property the solver relies on: every emitted point still
     satisfies the form, so the closure can only ever ADD genuine candidates */
  ok : true,
  for p in %form_coset_closure([[1, 0], [3, 2], [-1, 0]], M0, 4) do
    if p[1]^2 - 2*p[2]^2 # 1 then ok : false,
  check_bool("coset closure preserves the form value", ok),

  /* the input list is prefixed, not reordered — the solver's dedup is
     order-preserving and the first seed reached stays first */
  check("coset closure prefixes the input unchanged",
        rest(%form_coset_closure(pts, M0, 2), -length(pts)), pts),

  /* a bad k is loud, not silently treated as 1 */
  check_bool("coset closure errors on k = 0",
             errcatch(%form_coset_closure(pts, M0, 0)) = []),
  check_bool("coset closure errors on non-integer k",
             errcatch(%form_coset_closure(pts, M0, 3/2)) = []),

  print("")
)$
```

Register it: in `run_all_tests` (`test_diophantine_solver.mac:3128`), insert a line immediately **before** `test_known_class_loss_item9(),`:

```maxima
  test_coset_closure_item9(),
```

- [ ] **Step 2: Run the suite to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -5`

Expected: the run **dies with no `Results:` line**, because `%form_coset_closure` does not exist and calling an undefined function returns a noun form that the `check` comparisons then mishandle. That absence is the RED signal here.

To see it precisely, run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -i 'coset\|error' | head -20`

- [ ] **Step 3: Implement `%form_coset_closure`**

Insert into `diophantine_solver.mac` between `%form_automorph`'s closing `))$` (`:1500`) and the `/* Affine inverse of T(x,y) ... */` comment (`:1502`):

```maxima
/* The candidate set closed under the form's FUNDAMENTAL matrix automorph:
 * pts, followed by M0^j·p for every p in pts and every j = 1 … k−1.
 *
 * WHY (TODO item 9). %solve_hyperbolic_legendre's lift gate keeps the seeds
 * whose affine lift is integral, and that congruence is invariant under
 * ⟨±M0^k⟩ — k = automorph_power being, by construction, the LEAST power whose
 * affine shift is integral — but NOT under ⟨±M0⟩. So each ⟨±M0⟩-orbit of the
 * homogeneous form splits into k cosets of the congruence-invariant subgroup,
 * and %form_norm1_seeds returns whichever cosets its two-period PQa scan
 * happened to reach. If they are all rejected cosets the whole class is
 * dropped, silently — the defect this closure fixes. Walking j = 1 … k−1 gives
 * every coset a candidate.
 *
 * SOUND BY CONSTRUCTION: M0 preserves the form value, so every added point is
 * a genuine solution of the homogeneous equation and the lift gate still
 * decides integrality. The closure can only recover a missed class, never
 * manufacture a wrong one. BOUNDED BY CONSTRUCTION: k−1 2×2 integer multiplies
 * per point, k a computed quantity — unlike a PQa period count, which has no
 * known sufficient value (which is why deepening the scan was rejected).
 *
 * NEGATION NEEDS NO HANDLING HERE: %form_norm1_seeds already closes its output
 * under [X,Y] → [−X,−Y] (its SIGN CLOSURE note), so the cosets of ⟨±M0^k⟩ in
 * ⟨±M0⟩ are covered by the j-walk alone.
 *
 * SCOPE: this fixes SUB-ORBIT coverage, not CLASS-ENUMERATION DEPTH. If a
 * two-period scan ever misses a whole ⟨±M0⟩-orbit, no amount of closure
 * recovers it — that is TODO item 1 (docs/lmm-extra-period-design.md), still
 * open. Measured sufficiency of k: running this closure together with an
 * 8-period scan changes no class count, across all five item 9 reproducers and
 * 280 sampled k>1 tuples. That is evidence, not proof.
 *
 * k = 1 returns pts itself, so every primitive form and every rung-1 equation
 * takes exactly the pre-item-9 path.
 *
 * EARLY EXIT: one top-level `return` for the k = 1 identity, which does exit
 * the block. The two `for` loops have none — every point and every power
 * contributes. Accumulates with cons + reverse, not endcons (TODO item 15). */
%form_coset_closure(pts, M0, k) := block([out, p, q, j],
  if not integerp(k) or k < 1 then
    error("%form_coset_closure: k must be a positive integer, got ", k),
  if k = 1 then return(pts),
  out : [],
  for p in pts do (
    q : p,
    for j : 1 thru k - 1 do (
      q : [M0[1][1]*q[1] + M0[1][2]*q[2],
           M0[2][1]*q[1] + M0[2][2]*q[2]],
      out : cons(q, out))),
  append(pts, reverse(out))
)$
```

- [ ] **Step 4: Run the suite to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -5`

Expected: `Results: 643 passed, 0 failed` (636 + 7 new). Solver behaviour is still unchanged — the helper exists but nothing calls it.

- [ ] **Step 5: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "feat: %form_coset_closure — candidate set closed under M0

Pure helper for TODO item 9: pts, plus M0^j·p for j = 1..k-1. Sound by
construction (M0 preserves the form value, so it only ever adds genuine
candidates) and bounded by construction (k-1 2x2 multiplies per point).
k = 1 returns pts itself.

Not wired into the solver yet. Suite: 643 passed, 0 failed."
```

---

### Task 3: Wire the closure into `%solve_hyperbolic_legendre`

This is the task that changes behaviour. The test rewrite is the RED phase: the existing block pins the *known-wrong* values, so replacing them with the correct ones makes the suite fail until the closure is wired in.

**Files:**
- Modify: `test_diophantine_solver.mac:2690-2809` (the item 9 comment block and `test_known_class_loss_item9`), plus its registration at `:3128`
- Modify: `diophantine_solver.mac:1689-1845` (`%solve_hyperbolic_legendre`)

**Interfaces:**
- Consumes: `%form_automorph`'s fourth element `M0` (Task 1); `%form_coset_closure(pts, M0, k)` (Task 2).
- Produces: `%solve_hyperbolic_legendre` emits the complete class list for `k > 1` equations. Test function renamed `test_known_class_loss_item9` → `test_class_coverage_item9`.

- [ ] **Step 1: Rewrite the test's header comment**

Replace the entire comment block above `test_known_class_loss_item9` — from `/* ========== TODO item 9` through the line ending `...so nothing here exits early. */` (currently `:2690-2754`, ending just above the `test_known_class_loss_item9() := block([box],` line) — with:

```maxima
/* ========== TODO item 9: class coverage when automorph_power > 1 ==========
 *
 * These four equations were the reproducers for item 9, the library's last
 * known silent wrong answer: %solve_hyperbolic_legendre dropped a whole
 * solution class whenever automorph_power k > 1, because the lift congruence
 * is invariant under ⟨±M0^k⟩ but not under ⟨±M0⟩, so each orbit splits into k
 * cosets and %form_norm1_seeds returned whichever ones its two-period PQa scan
 * reached. %form_coset_closure now supplies the rest.
 *
 * THIS TEST NOW PINS CORRECT BEHAVIOUR, not a defect. It was
 * test_known_class_loss_item9 and deliberately encoded the wrong answers; the
 * assertions below are the corrected values its own header specified.
 *
 * SHAPE, NOT infinite_p, throughout. infinite_p is derived once by
 * %solve_diophantine_full and no sub-solver emits it (file-header HOUSE RULE),
 * so a result from %solve_hyperbolic_legendre never carries the key and
 * asserting on it would be vacuous — assoc reads an absent key as false. Which
 * shape came back is the observable: a live orbit carries 'classes, a finite
 * answer carries 'solutions. (The two vacuous `assoc(infinite_p, r) = false`
 * assertions that used to sit on the last two equations are deleted here, not
 * converted: both equations now return the live shape, so the shape assertions
 * are their correct replacement. That discharges two of TODO item 21(b)'s
 * four; :974 and :1707 remain.)
 *
 * The last two equations are the ones that mattered most: each has the
 * solution [0,0] and was reported INSOLUBLE — `solutions = []`, from which
 * %answer_infinite_p derived infinite_p = false for an equation with
 * infinitely many solutions. They must now return the LIVE shape.
 *
 * EARLY EXIT: none. The blocks below are independent `block(...)` forms run in
 * sequence with no shared loop; there is no `return`, `go`, or loop-breaking
 * flag anywhere in this body. */
```

- [ ] **Step 2: Rewrite the test body to the corrected assertions**

Replace the whole of `test_known_class_loss_item9() := block([box], ... )$` (currently `:2755-2809`) with:

```maxima
test_class_coverage_item9() := block([box],
  print("--- TODO item 9: class coverage when automorph_power > 1 ---"),
  box : 120,

  block([r],
    r : %solve_hyperbolic_legendre([-6,-6,6,2,-2,-4], [x, y]),
    check_bool("item9 [-6,-6,6,2,-2,-4]: carries classes",
               member('classes, map(lhs, r))),
    check("item9 [-6,-6,6,2,-2,-4]: automorph_power",
          assoc('automorph_power, r), 4),
    check("item9 [-6,-6,6,2,-2,-4]: classes",
          length(assoc('classes, r)), 2),
    check("item9 [-6,-6,6,2,-2,-4]: no brute-force point lost",
          sublist(%brute_points([-6,-6,6,2,-2,-4], box),
                  lambda([p], not member(p, %points_in_box(r, box)))),
          [])),

  block([r],
    r : %solve_hyperbolic_legendre([-4,4,4,1,-2,-3], [x, y]),
    check_bool("item9 [-4,4,4,1,-2,-3]: carries classes",
               member('classes, map(lhs, r))),
    check("item9 [-4,4,4,1,-2,-3]: automorph_power",
          assoc('automorph_power, r), 6),
    check("item9 [-4,4,4,1,-2,-3]: classes",
          length(assoc('classes, r)), 2),
    check("item9 [-4,4,4,1,-2,-3]: no brute-force point lost",
          sublist(%brute_points([-4,4,4,1,-2,-3], box),
                  lambda([p], not member(p, %points_in_box(r, box)))),
          [])),

  /* the worst-shape pair: soluble equations formerly reported insoluble. The
     load-bearing assertions are the SHAPE ones — 'classes present and
     'solutions absent — because that is what %answer_infinite_p reads to
     derive infinite_p = true. */
  block([r],
    r : %solve_hyperbolic_legendre([-3,-6,6,1,1,0], [x, y]),
    check_bool("item9 [-3,-6,6,1,1,0]: carries classes (was: reported insoluble)",
               member('classes, map(lhs, r))),
    check_not("item9 [-3,-6,6,1,1,0]: carries no solutions key",
              member('solutions, map(lhs, r))),
    check("item9 [-3,-6,6,1,1,0]: no brute-force point lost",
          sublist(%brute_points([-3,-6,6,1,1,0], box),
                  lambda([p], not member(p, %points_in_box(r, box)))),
          []),
    check("item9 [-3,-6,6,1,1,0]: brute force still finds exactly [0,0]",
          %brute_points([-3,-6,6,1,1,0], box), [[0, 0]])),

  block([r],
    r : %solve_hyperbolic_legendre([3,6,-6,1,1,0], [x, y]),
    check_bool("item9 [3,6,-6,1,1,0]: carries classes (was: reported insoluble)",
               member('classes, map(lhs, r))),
    check_not("item9 [3,6,-6,1,1,0]: carries no solutions key",
              member('solutions, map(lhs, r))),
    check("item9 [3,6,-6,1,1,0]: no brute-force point lost",
          sublist(%brute_points([3,6,-6,1,1,0], box),
                  lambda([p], not member(p, %points_in_box(r, box)))),
          []),
    check("item9 [3,6,-6,1,1,0]: brute force still finds exactly [0,0]",
          %brute_points([3,6,-6,1,1,0], box), [[0, 0]])),

  print("")
)$
```

Note every `assoc` key is quoted — the library constructs them quoted, so these reads were a one-sided HOUSE RULE gap (part of TODO item 18). The rest of item 18's sites stay untouched.

- [ ] **Step 3: Update the registration**

In `run_all_tests` (`test_diophantine_solver.mac:3128`), change

```maxima
  test_known_class_loss_item9(),
```

to

```maxima
  test_class_coverage_item9(),
```

- [ ] **Step 4: Run the suite to verify it fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -5`

Expected: `Results: 635 passed, 10 failed`. The block now holds 16 assertions where it held 14, so the suite total becomes 645, and **10** of the new ones fail because the solver still drops the classes:

- `[-6,-6,6,2,-2,-4]` — `classes` (2 expected, 1 emitted) and `no brute-force point lost` (`[]` expected, `[[-19,12],[0,1],[16,26]]` emitted): **2**
- `[-4,4,4,1,-2,-3]` — same two: **2**
- `[-3,-6,6,1,1,0]` — `carries classes`, `carries no solutions key`, and `no brute-force point lost` (`[[0,0]]` is lost): **3**
- `[3,6,-6,1,1,0]` — same three: **3**

Confirm exactly those: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -A3 'FAIL.*item9'`

If a different set fails, read the failures before proceeding. **Do not adjust the expected values to match the current output** — that would re-pin the defect this task exists to fix.

- [ ] **Step 5: Wire the closure into the solver**

Three edits in `diophantine_solver.mac`.

**(i)** Extend the local list at `:1690-1692` — add `M0` at the end:

```maxima
  [a, b, c, d, e, D, hom, n, al, be, sc, aut, Pm, sh, kpow, r, s,
   cg, fa, fb, fc, fD, raw, g, pt, xv, yv, scales, uniq, reps, classes_out, cc,
   ndeg, M0],
```

**(ii)** At `:1726`, change

```maxima
  Pm   : aut[1],  sh : aut[2],  kpow : aut[3],
```

to

```maxima
  Pm   : aut[1],  sh : aut[2],  kpow : aut[3],  M0 : aut[4],
```

**(iii)** Insert the closure call in the `n ≠ 0` branch, between the end of the `for g in scales do block(...)` loop and the integrality gate. Find the lines currently at `:1786-1788`:

```maxima
    ),
    /* THE integrality gate — one congruence test per candidate seed */
    block([lifted, p],
```

and replace them with:

```maxima
    ),

    /* STAGE 4b — SUB-ORBIT CLOSURE (TODO item 9).  The gate below is invariant
       under ⟨±M0^kpow⟩, not under ⟨±M0⟩, so each orbit of the homogeneous form
       splits into kpow cosets and the loop above emitted only whichever ones
       the PQa scan reached.  Without this line a whole class is silently lost
       whenever kpow > 1 — including, for two of the reproducers, every class,
       yielding `solutions = []` for an equation with infinitely many.
       A no-op when kpow = 1, which is every primitive form in the pinned
       corpus and every one of TODO item 12's hot inputs — which is why this
       fix does NOT carry the performance regression item 12 predicted.
       Must sit HERE: after the gate the rejected candidates are already gone,
       before the scale loop there is nothing to close. */
    raw : %form_coset_closure(raw, M0, kpow),

    /* THE integrality gate — one congruence test per candidate seed */
    block([lifted, p],
```

- [ ] **Step 6: Update `%solve_hyperbolic_legendre`'s stage list**

In the function's header comment, the five-stage list at `:1647-1654`. After the line

```
 *   4. %form_norm1_seeds      X = T·Y − n'·k  ⇒  P·Y²+Q·Yk+R·k² = 1
```

insert:

```
 *   4b. %form_coset_closure   close the candidates under M0^j, j = 1…kpow−1,
 *                            so every coset of the congruence-invariant
 *                            subgroup gets one (TODO item 9)
```

- [ ] **Step 7: Update `%form_norm1_seeds`'s "Two periods" note**

At `diophantine_solver.mac:1291-1292`, replace

```
 * Two periods: solutions of the norm-1 equation need not appear in the first
 * (TODO item 1, docs/lmm-extra-period-design.md).
```

with

```
 * Two periods: solutions of the norm-1 equation need not appear in the first
 * (TODO item 1, docs/lmm-extra-period-design.md).
 *
 * WHICH representatives of a class this returns is NOT under its control and
 * callers must not assume they are complete under the form's automorph group:
 * the scan returns whichever the expansion reaches. %solve_hyperbolic_legendre
 * closes the result under M0^j afterwards (%form_coset_closure, TODO item 9),
 * which is what makes depth 2 sufficient FOR SUB-ORBIT COVERAGE. Depth remains
 * the open question for CLASS ENUMERATION — that is item 1's, above, and the
 * closure does not touch it.
```

- [ ] **Step 8: Run the suite to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -5`

Expected: `Results: 645 passed, 0 failed`.

Then confirm nothing outside the item 9 block moved — the spec's sweep predicts zero other movement, so any other change is a finding to report, not to absorb:

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -cE '^  FAIL: '`
Expected: `0`. **Anchor the pattern** — a bare `grep -c 'FAIL'` returns 3 on a fully green run, because batch mode echoes the definitions of `check`, `check_bool` and `check_not` and each contains `FAIL:` in a `print`.

- [ ] **Step 9: Commit**

```bash
git add diophantine_solver.mac test_diophantine_solver.mac
git commit -m "fix: TODO item 9 — close candidate seeds under M0 before the lift gate

The lift congruence is invariant under the subgroup generated by
M0^kpow, not by M0, so each orbit of the homogeneous form splits into
kpow cosets and %form_norm1_seeds returned whichever ones its two-period
PQa scan happened to reach. When they were all rejected cosets the whole
class was dropped silently — for two reproducers, every class, giving
solutions = [] for an equation with infinitely many solutions.

%solve_hyperbolic_legendre now calls %form_coset_closure between seed
accumulation and the gate. A no-op when kpow = 1.

test_known_class_loss_item9 pinned the known-wrong values; it is renamed
test_class_coverage_item9 and now pins the correct ones. Its two vacuous
assoc(infinite_p, ...) assertions are deleted (TODO item 21(b), two of
four), and its assoc keys are quoted (one-sided, part of item 18).

Suite: 645 passed, 0 failed."
```

---

### Task 4: Pin the fifth reproducer

The four equations in Task 3 are all findable by brute force. This one is not, and it is the case that proves the fix reaches a ladder power far outside any sweep grid.

**Files:**
- Modify: `test_diophantine_solver.mac` — append a block to `test_class_coverage_item9` before its closing `print("")`

**Interfaces:**
- Consumes: `test_class_coverage_item9` from Task 3.
- Produces: nothing consumed later.

- [ ] **Step 1: Write the failing test**

Append this block inside `test_class_coverage_item9`, immediately **before** its closing `print("")`:

```maxima
  /* THE FIFTH REPRODUCER — 26x²−91xy−26y²−58x−59y−71, cg=13, D=10985,
     D/cg²=65, k=13. It matters more than the four above for three reasons:
     its content and ladder power are far outside anything a sweep grid
     generates; its lost points are astronomically large, so NO brute-force
     oracle can ever find them and the defect was invisible to every box search
     in this suite; and its coefficients are small and ordinary, which is the
     warning about how unremarkable the triggering shape is.

     Hence a CLASS-COUNT assertion plus a direct substitution check, not a
     %points_in_box comparison — %brute_points would have to search a box of
     ~10^20 to see the second class at all. Measured cost ~0.06 s. */
  block([r, cf, seeds, ok, p],
    cf : [26, -91, -26, -58, -59, -71],
    r : %solve_hyperbolic_legendre(cf, [x, y]),
    check_bool("item9 fifth reproducer: carries classes",
               member('classes, map(lhs, r))),
    check("item9 fifth reproducer: automorph_power", assoc('automorph_power, r),
          13),
    check("item9 fifth reproducer: classes (was 1 — one whole class lost)",
          length(assoc('classes, r)), 2),
    seeds : map(lambda([u], assoc('seed, u)), assoc('classes, r)),
    /* every emitted seed must actually solve the equation — a class count
       alone cannot tell a recovered class from an invented one */
    ok : true,
    for p in seeds do
      if cf[1]*p[1]^2 + cf[2]*p[1]*p[2] + cf[3]*p[2]^2
         + cf[4]*p[1] + cf[5]*p[2] + cf[6] # 0 then ok : false,
    check_bool("item9 fifth reproducer: every emitted seed solves the equation",
               ok),
    /* the recovered class, named so a regression is legible rather than a bare
       count change. Every class carries the same (Pm, sh) and the emitted seeds
       are already canonical under it, so canonicalising the known point must
       land on one of them. */
    check_bool("item9 fifth reproducer: recovered class holds [4611818748, 1224735049]",
               member(%canonical_seed(
                        [4611818748, 1224735049],
                        assoc('recurrence_matrix, first(assoc('classes, r))),
                        assoc('shift, first(assoc('classes, r)))),
                      seeds))),

```

- [ ] **Step 1b: Close two coverage gaps Task 3's review found**

Both are in the four blocks Task 3 wrote, and both are cheap. They are folded in here because this is the task that hardens this test block.

**(a) The two worst-shape equations pin shape but never class count.** An over-generating closure — one emitting spurious extra classes — would go uncaught on exactly the two equations that matter most. Add to the `[-3,-6,6,1,1,0]` block, after its `carries no solutions key` assertion:

```maxima
    check("item9 [-3,-6,6,1,1,0]: classes", length(assoc('classes, r)), 1),
```

and the matching line in the `[3,6,-6,1,1,0]` block:

```maxima
    check("item9 [3,6,-6,1,1,0]: classes", length(assoc('classes, r)), 1),
```

**(b) `no brute-force point lost` passes vacuously if the oracle returns `[]`.** The two worst-shape equations already anchor this with `brute force still finds exactly [0,0]`; the first two equations have no such anchor. Add to the `[-6,-6,6,2,-2,-4]` block:

```maxima
    check("item9 [-6,-6,6,2,-2,-4]: brute force finds 6 points (anchors the loss check)",
          length(%brute_points([-6,-6,6,2,-2,-4], box)), 6),
```

and to the `[-4,4,4,1,-2,-3]` block:

```maxima
    check("item9 [-4,4,4,1,-2,-3]: brute force finds 4 points (anchors the loss check)",
          length(%brute_points([-4,4,4,1,-2,-3], box)), 4),
```

The counts 6 and 4 come from the original defect report, which recorded 3 of 6 and 2 of 4 points lost. **If either count comes back different, do not adjust it to match** — report it, because the lost-point assertions above it were written against those same totals.

- [ ] **Step 2: Run the suite to verify the fifth-reproducer assertions pass**

This task's test is written *after* the fix, so it should pass immediately — that is expected, and it is a characterization pin rather than a TDD cycle. What must be verified is that it is **not vacuously passing**.

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep 'fifth reproducer'`

Expected: five `PASS:` lines, none missing. **A missing line is a failure, not a pass** — `check_bool` takes neither branch on a non-boolean and prints nothing at all (TODO item 19). Count them.

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -5`
Expected: `Results: 654 passed, 0 failed` — 645, plus this task's 5 fifth-reproducer assertions, plus the 4 added in Step 1b.

- [ ] **Step 3: Verify the pin is load-bearing**

Confirm the class-count assertion would have caught the defect. Temporarily comment out the `raw : %form_coset_closure(raw, M0, kpow),` line in `diophantine_solver.mac`, run:

`maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E '^  FAIL: '`

**Anchor the pattern with `^  FAIL: `.** A bare `grep -c 'FAIL'` returns 3 on a *fully green* run — batch mode echoes the definitions of `check`, `check_bool` and `check_not`, each of which contains the string `FAIL:` in a `print`. It can never return 0, so it cannot distinguish pass from fail.

Expected: real `FAIL:` lines including the fifth reproducer's class assertion. Then **restore the line** and re-run to confirm `Results: 654 passed, 0 failed` before committing.

- [ ] **Step 4: Commit**

```bash
git add test_diophantine_solver.mac
git commit -m "test: pin TODO item 9's fifth reproducer (cg=13, k=13)

26x^2-91xy-26y^2-58x-59y-71 emitted 1 class where 2 exist. Its lost
points are 10 and 21 digits, so no brute-force oracle can find them and
the defect was invisible to every box search in this suite — hence a
class-count assertion plus a direct substitution check on every emitted
seed, rather than a %points_in_box comparison.

Its content and ladder power are both 13, far outside anything the sweep
grid generates, which is what makes it the evidence that the closure
reaches k beyond the tested range.

Suite: 654 passed, 0 failed."
```

---

### Task 5: Update `docs/TODO.md`

**Files:**
- Modify: `docs/TODO.md` — opening ⚠️ block (`:18-30`), item 9 (`:661-781`), item 12's fix-direction note (`:1007-1015`), item 18's "Related" line (`:1736-1737`), item 21(b) (`:2007-2035`)

**Interfaces:**
- Consumes: the measured results of Tasks 1–4.
- Produces: nothing consumed later.

- [ ] **Step 1: Mark item 9 RESOLVED**

Replace item 9's heading and `**Status:**` paragraph (`docs/TODO.md:661-666`) with:

```markdown
## 9. Non-primitive forms with `automorph_power > 1` can lose a whole class — RESOLVED

**Resolved** by the sub-orbit closure
(`docs/superpowers/specs/2026-08-01-item9-suborbit-closure-design.md`,
implemented per
`docs/superpowers/plans/2026-08-01-item9-suborbit-closure-impl.md`).
`%solve_hyperbolic_legendre` now calls `%form_coset_closure(raw, M0, kpow)`
between seed accumulation and the lift gate, where `M0` is `%form_automorph`'s
new fourth return value — the form's fundamental matrix automorph.

The lift congruence is invariant under `⟨±M0^kpow⟩`, not `⟨±M0⟩`, so each
orbit splits into `kpow` cosets and `%form_norm1_seeds` returned whichever ones
its two-period PQa scan reached. The closure gives every coset a candidate. It
is sound by construction (`M0` preserves the form value, so it only ever adds
genuine candidates and the gate still decides) and bounded by construction
(`kpow−1` 2×2 multiplies per seed), and it is a **no-op when `kpow = 1`**.

**Measured.** All five reproducers fixed, including the fifth, whose recovered
seed is `[4611818748, 1224735049]` exactly as predicted below. Over 3,360
hyperbolic tuples (`|a|,|b|,|c| ≤ 6`, four `(d,e,f)` triples) of which **1,002
have `kpow > 1`** and are therefore touched: **4** change class count — exactly
the four grid reproducers — **0** primitive forms change, **0** newly emitted
seeds fail their equation, **0** errors raised.

**`kpow` is sufficient, not merely helpful.** Running the closure *together
with* an 8-period PQa scan changes nothing: identical class counts on all five
reproducers and **0** differences across 280 sampled `kpow > 1` tuples. So the
closure is not masking a residual depth problem. This is evidence plus the
argument above, not a proof.

**Scope.** This fixes sub-orbit coverage, not class-enumeration depth. If a
two-period scan ever misses a whole `⟨±M0⟩`-orbit the closure cannot recover
it — that is **item 1**, still open.

**Tests:** `test_coset_closure_item9` (the helper in isolation) and
`test_class_coverage_item9` — the former `test_known_class_loss_item9`, whose
assertions encoded the known-wrong answers and now encode the correct ones,
plus the fifth reproducer pinned as a class count with a substitution check on
every emitted seed. Suite: **654 passed, 0 failed** (baseline 634).

The rest of this entry is the original report, kept for the derivation.

### Original report

**Status: was open.** Verified, with four reproducers and a one-line experiment
that identifies the cause. Pre-existing — NOT introduced by item 8's fix, which
in fact cut the number of affected equations from 9 to 4.
```

Then in that item's "Fix direction" section, replace the sentence
`Deepening the PQa scan to 8 periods is a *symptom* fix with an unknown
sufficient depth — do not ship it as the answer.` with:

```markdown
Deepening the PQa scan to 8 periods is a *symptom* fix with an unknown
sufficient depth — it was not shipped. The structural fix below is what landed.
```

- [ ] **Step 2: Rewrite the opening ⚠️ block**

Replace the whole `> ⚠️ **The hyperbolic path is still not clean...**` block (`docs/TODO.md:18-30`) with:

```markdown
> ✅ **The hyperbolic path has no known silent wrong answer.** Items 6, 7, 8, 9,
> 10, 14 and 20 are all resolved, so every documented spec case, the regression
> anchor, and the four grid equations that used to lose a class now emit
> correct class counts. **Item 9 — the last one, and the worst-shaped: two
> equations reported `infinite_p = false` when they have infinitely many
> solutions — was fixed by the sub-orbit closure**; see that item for the
> measurements. What remains open on this path is item 1 (the LMM extra-period
> stub, which drops a class *if reached* and has no guard proving it is not)
> and item 2 (perfect-square-discriminant cases that error loudly rather than
> solve). **A green suite is now evidence about the cases the suite covers —
> which, per item 9's fifth reproducer, is not the same as every case.**
```

- [ ] **Step 3: Correct item 12's interaction note**

Replace item 12's fix-direction point 3 and the paragraph after it (`docs/TODO.md:1007-1015`) with:

```markdown
3. **Reconsider the two-period depth.** ~~Item 9's fix will likely *raise* the
   work per call~~ — **this prediction was wrong and is corrected here.**
   Item 9's structural fix (`%form_coset_closure`) costs `kpow−1` 2×2 integer
   multiplies per seed and is a **no-op when `kpow = 1`**, which every one of
   this item's hot inputs is. Measured: `x²−1621y²−900900` 12.2 s → 9.8 s,
   `9y²+42y−425x²+5100x−15226` unchanged at 1.30 s, the 149-case 0.005 s →
   0.006 s; the largest overhead seen anywhere is +0.006 s, on the `kpow = 13`
   fifth reproducer. **Item 9 and this item are independent** — the warning
   applied to the *rejected* deeper-PQa fix, not to what landed.

Deepening the PQa scan from 2 periods to 8 — item 9's rejected symptom fix —
would still multiply the 11.4 s above by roughly 4, which remains an
independent reason it was not shipped.
```

- [ ] **Step 4: Note the partial progress on items 18 and 21(b)**

In item 18, append to its **Related** paragraph (`docs/TODO.md:1736-1737`):

```markdown
**Partially reduced:** the item 9 work quoted the `assoc` keys in
`test_class_coverage_item9` (formerly `test_known_class_loss_item9`), because
it rewrote those lines anyway and the library's construction side is already
quoted — making that a one-sided read fix, not the symmetric hazard this item
warns about. **Every other site listed above is untouched and this item remains
open**, including the four bare reads in `%points_in_box`.
```

In item 21(b), replace its **Fix** paragraph (`docs/TODO.md:2027-2029`) with:

```markdown
**Fix:** delete them, or convert them the same way if end-to-end coverage was
the intent. **Two of the four are done:** `:2607` and `:2616` sat in the block
item 9 rewrote, both on equations that now return the live shape, so they were
deleted and replaced by shape assertions. **Two remain open** — the assertions
labelled `"dispatcher factorization infinite_p=false"` and
`"legendre C2 infinite_p false"`, each already sitting under a comment
describing this exact absent-key hazard — and this item stays open with them.
```

**Identify those two by their assertion labels, not by line number.** The
numbers originally filed in this item (`:974`, `:1707`) had already drifted to
`:1048` and `:1786` by the time this plan ran, which is precisely why the
labels are the durable reference.

- [ ] **Step 4b: Fix the stale cross-reference Task 3 introduced**

Task 3's rewritten header comment in `test_diophantine_solver.mac` carries the
same stale numbers, inherited from this plan. Find the line reading

```
 * four; :974 and :1707 remain.)
```

and replace it with

```
 * four; the "dispatcher factorization infinite_p=false" and "legendre C2
 * infinite_p false" assertions remain.)
```

- [ ] **Step 4c: File a new item 22 for the unguarded `length(assoc(...))` crash**

This came out of Task 4's review and was explicitly ruled a *file it, don't fix it* by the project owner, on the grounds that a partial fix is the hazard (item 18's rule). Append to `docs/TODO.md`, after item 21:

```markdown
## 22. `length(assoc(key, res))` kills the whole suite instead of failing one assertion

**Status: open. Test-harness robustness, 18 sites in
`test_diophantine_solver.mac`. Filed during the item 9 work; deliberately not
fixed there, because fixing 5 of 18 sites leaves the same trap everywhere else
while making the suite look repaired.**

**Where:** every `length(assoc(<key>, <res>))` read in the suite — 18 lines
carrying 19 reads, since `:2228` has two. Thirteen pre-existing, five added by
the item 9 work. Verify with `grep -n "length(assoc(" test_diophantine_solver.mac`
rather than trusting the numbers, which drift.

**Issue.** `assoc` returns `false` for an absent key, and `length(false)` is a
hard Maxima error, not a value. So an assertion that *should* report "expected
2 classes, got the finite shape" instead **aborts the batch run**: no
`Results:` line is printed, and every test function scheduled after the crash
point never runs at all. Observed live, not theorised — disabling item 9's
closure to prove its pin was load-bearing crashed at `:2864` and silently
skipped `test_symbol_hygiene_item16` and `test_param_alloc_item17`.

**Why it matters.** The grading contract does catch it — a missing `Results:`
line is defined as failure — but coarsely: one regression erases the pass/fail
signal for every later test, so the run reports nothing about code the
regression never touched. That is the opposite of what a suite is for.

**Related — this is item 19's mirror image.** Item 19 is an assertion that
*vanishes silently* on a non-boolean; this is an assertion that *takes the
whole run down* on an absent key. Both stem from reading a value whose shape
was not checked first, and both are invisible in a green run. Fix them
together if either is picked up.

**Fix direction.** A small helper — `%tst_nclasses(res)` returning `-1` (or a
sentinel symbol) when `'classes` is absent — applied in one sweep, per item
18's rule. The presence-test idiom the suite already uses in places,
`member('classes, map(lhs, res))`, is the right guard; note that `assoc`
cannot distinguish an absent key from a stored `false`, which is the same root
cause item 21(b) records.
```

- [ ] **Step 5: Verify the doc edits are internally consistent**

Read back the edited sections and confirm:
- No remaining sentence calls item 9 open. Run: `grep -n 'item 9 is\|item 9 above remains\|item 9 as the only open' docs/TODO.md` — every hit must now read as historical, not current. Fix any that do not.
- The item 10 note at `:44-49` says "leaves **item 9** as the only open silent wrong answer in the library". Update that clause to say item 9 is now resolved and no known silent wrong answer remains.
- `grep -n 'test_known_class_loss_item9' docs/TODO.md` — every hit must be renamed or marked as the former name.

- [ ] **Step 6: Run the suite one final time**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -5`
Expected: `Results: 654 passed, 0 failed`. Docs-only changes cannot move it; this is confirmation the working tree is clean and committable.

- [ ] **Step 7: Commit**

```bash
git add docs/TODO.md
git commit -m "docs: TODO item 9 RESOLVED — sub-orbit closure

Item 9 was the library's last known silent wrong answer. Records the
measurements: five reproducers fixed, 1,002 k>1 tuples touched with only
the four known ones changing count, no primitive form affected, and an
8-period cross-check confirming kpow is sufficient rather than merely
helpful.

Also corrects item 12, whose predicted performance regression does not
occur (its hot inputs all have kpow = 1, where the closure is a no-op),
rewrites the opening warning block, and records the partial progress on
items 18 and 21(b) without marking either done."
```

---

## Self-Review

**Spec coverage.** §2 fix → Task 3 step 5. §3(a) `M0` return → Task 1. §3(b) helper → Task 2. §3(c) call site → Task 3 step 5(iii). §3 scope boundary → Task 2 step 3 docstring and Task 3 step 7. §3 docstrings → Task 1 step 4, Task 3 steps 6–7. §4 test rewrite → Task 3 steps 1–3. §4 fifth reproducer → Task 4. §4 unit tests → Task 1 step 1, Task 2 step 1. §4 item 21(b) → Task 3 step 2, Task 5 step 4. §4 bare `assoc` keys → Task 3 step 2, Task 5 step 4. §4 gate → Task 3 step 8. §5 evidence → Task 5 step 1. §6 docs → Task 5. No gaps.

**Assertion arithmetic.**

| after | change | suite total |
|---|---|---|
| baseline | — | 634 |
| Task 1 | +2 | 636 |
| Task 2 | +7 | 643 |
| Task 3 | −14 old, +16 new | **645** (at RED: 635 passed / 10 failed) |
| Task 4 | +5 fifth-reproducer, +4 from Task 3's review (Step 1b) | **654** |
| Task 5 | docs only | 654 |

**If an observed count differs, do not adjust expected values to match** — count the assertions actually written and report the discrepancy. The pass/fail split is what matters; the total is a cross-check on it.

**Names used consistently throughout:** `%form_coset_closure(pts, M0, k)`, `%form_automorph` → `[Pm, sh, k, M0]`, `%tst_matmul(A, B)`, `test_coset_closure_item9`, `test_class_coverage_item9`, solver locals `M0`/`kpow`/`raw`.
