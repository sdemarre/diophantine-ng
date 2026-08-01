# O(box) Compiled Oracle and Conversion — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give the test suite an O(box) compiled-Lisp oracle that beats both existing oracles everywhere, convert the call sites to it, and spend the freed budget on larger boxes.

**Architecture:** `make-points-oracle` splices the six coefficients into a `lambda` and compiles it, exactly as the existing `make-oracle` does, but generates the O(box) algorithm `%brute_points` uses — scan `x`, solve the resulting quadratic in `y` — with a separate linear branch for `c = 0`. Both existing oracles stay as cross-check fixtures.

**Tech Stack:** Common Lisp (SBCL, inside Maxima 5.49), Maxima.

**Spec:** `docs/superpowers/specs/2026-08-01-fast-oracle-conversion-design.md`

## Global Constraints

- **Branch is `item25-fast-oracle`. The default branch is `master`; there is no
  `main` and no remote.**
- **Test infrastructure only.** `diophantine_solver.mac` must NOT be modified by
  any task in this plan.
- **The whole suite is the gate:**
  `maxima --very-quiet -b test_diophantine_solver.mac`, ending in
  `Results: <n> passed, <m> failed`. Read that line. A run can also die mid-way
  with a Maxima error, printing **no `Results:` line at all** — that is a
  failure, not a pass. Use a generous timeout (900000 ms).
- **Baseline before this plan: `804 passed, 0 failed`, suite wall time 35.9 s**
  (measured 2026-08-01 with `/usr/bin/time`).
- **Ordering is contract:** every oracle returns ascending lexicographic order by
  `(x, y)`. Assertions use list equality, not set comparison.
- **Box semantics:** both coordinates bounded to `[−box, box]`.
- Return shape is `((mlist simp) ((mlist simp) x y) …)`.
- `merror`, not `error`, for anything Maxima's `errcatch` should see.
- Do not add `Co-Authored-By` trailers to commit messages.
- Scratch files go in
  `/tmp/claude-1000/-home-serge-src-diophantine/5c071f04-5fda-4f84-871f-88d7e0bd6d74/scratchpad/`,
  not `/tmp`.

---

## File Structure

| File | Status | Responsibility |
|---|---|---|
| `dio_oracle.lisp` | modify | Gains `%oracle-points-form-quadratic`, `%oracle-points-form-linear`, `make-points-oracle`, `$dio_points`. Keeps everything already there unchanged. |
| `test_diophantine_solver.mac` | modify | Gains the `%fast_points(coeffs, box)` wrapper and new assertions; 12 call sites renamed; box values raised in Task 3. |
| `docs/TODO.md` | modify | Item 25 status (Task 4). |
| `docs/superpowers/specs/2026-08-01-fast-oracle-conversion-design.md` | modify | Status line (Task 4). |

---

### Task 1: `dio_points` — the O(box) compiled oracle

**Files:**
- Modify: `dio_oracle.lisp`
- Modify: `test_diophantine_solver.mac` (wrapper + new assertions; **no call site converted in this task**)

**Interfaces:**
- Consumes: nothing from earlier tasks. The file already contains
  `make-oracle`, `$dio_brute_force`, `%oracle-poly-form`, `%oracle-delta-form`,
  `%oracle-fixnum-safe-p` — leave all of them exactly as they are.
- Produces:
  - `(make-points-oracle a b c d e f box)` → niladic compiled function returning
    `((mlist simp) ((mlist simp) x y) …)`, ascending lexicographic by `(x, y)`.
  - Maxima `dio_points(a, b, c, d, e, f, box)`.
  - Maxima `%fast_points(coeffs, box)` in the test file — the list-taking
    wrapper Task 2 renames call sites to.

- [ ] **Step 1: Write the failing test**

Add to `test_diophantine_solver.mac`, immediately **before** the existing
`test_lisp_oracle_item25()` definition, the wrapper:

```maxima
/* List-taking wrapper over dio_points, so call sites keep the (coeffs, box)
   convention %brute_points established and the conversion is a rename rather
   than a rewrite at twelve sites. */
%fast_points(coeffs, box) :=
  dio_points(coeffs[1], coeffs[2], coeffs[3],
             coeffs[4], coeffs[5], coeffs[6], box)$
```

Then add this block immediately **after** the `test_lisp_oracle_item25()`
definition:

```maxima
/* ITEM 25 part 2 — the O(box) compiled oracle.
 *
 * dio_points scans x and solves the resulting quadratic in y, which is
 * %brute_points' algorithm rather than dio_brute_force's lattice sweep.  That
 * makes it O(box) AND compiled, so it beats both: measured, box 20000 costs
 * 0.003 s, essentially all of it the ~0.85 ms compile.
 *
 * THIS IS THE ORACLE EVERYTHING ELSE WILL BE BELIEVED AGAINST, and it is the
 * one with subtle parts -- the perfect-square test, division by 2c, double
 * roots, and the separate c = 0 branch.  So it is checked THREE ways: against
 * dio_brute_force (a dumb O(box^2) sweep, obviously correct by inspection) and
 * against %brute_points (an independent implementation, and the only oracle
 * not written in Lisp).  %brute_points cannot do c = 0 -- it raises -- so those
 * rows compare the two Lisp oracles only. */
test_fast_oracle_item25b() := block(
  [box, cf, aa, bb, cc, ff, n, r1, r2, r3, ok, t0],
  print(""),
  print("=== Item 25 part 2: O(box) compiled oracle ==="),

  box : 12,

  /* 1. Three-way agreement over a coefficient grid.  The grid is kept small
     because dio_brute_force is O(box^2) and is in the comparison. */
  ok : true,
  n  : 0,
  for aa in [-3, -1, 0, 2] do
    for bb in [-3, 0, 1] do
      for cc in [-2, 0, 1, 3] do
        for ff in [-6, 0, 5] do block([c6, s1, s2, s3],
          c6 : [aa, bb, cc, 1, -2, ff],
          s1 : %fast_points(c6, box),
          s2 : dio_brute_force(aa, bb, cc, 1, -2, ff, box),
          n : n + 1,
          if s1 # s2 then (
            ok : false,
            print("    MISMATCH vs dumb sweep: ", c6, " fast ", s1, " dumb ", s2)),
          if cc # 0 then (
            s3 : %brute_points(c6, box),
            if s1 # s3 then (
              ok : false,
              print("    MISMATCH vs %brute_points: ", c6, " fast ", s1,
                    " maxima ", s3)))),
  check("item 25b: agreement grid size is pinned", n, 144),
  check_bool("item 25b: dio_points agrees with both other oracles", ok),

  /* 2. c = 0 shapes.  %brute_points raises on these, so only the two Lisp
     oracles can be compared -- and this is coverage the suite never had. */
  check("item 25b: c=0, one root per x (x*y = 6)",
        %fast_points([0, 1, 0, 0, 0, -6], box),
        dio_brute_force(0, 1, 0, 0, 0, -6, box)),
  check("item 25b: c=0 with linear terms (3x^2+xy-x)",
        %fast_points([3, 1, 0, -1, 0, 0], box),
        dio_brute_force(3, 1, 0, -1, 0, 0, box)),

  /* The whole-column case: c = 0 AND b*x+e = 0 AND a*x^2+d*x+f = 0, so every y
     in the box satisfies the equation at that x.  Here b=1, e=0 makes b*x+e=0
     only at x=0, and a=d=f=0 makes the rest vanish -- so x=0 contributes the
     entire column and no other x contributes anything. */
  check("item 25b: c=0 whole column (x*y = 0)",
        %fast_points([0, 1, 0, 0, 0, 0], box),
        dio_brute_force(0, 1, 0, 0, 0, 0, box)),
  check("item 25b: whole column has 2*box+1 points at x=0, plus the y=0 row",
        length(sublist(%fast_points([0, 1, 0, 0, 0, 0], box),
                       lambda([p], p[1] = 0))),
        2*box + 1),

  /* 3. A double root must be emitted ONCE, not twice.  (x-y)^2 = 0 has
     discriminant zero at every x, so every x contributes exactly one point. */
  check("item 25b: double roots are not duplicated",
        %fast_points([1, -2, 1, 0, 0, 0], box),
        dio_brute_force(1, -2, 1, 0, 0, 0, box)),
  check("item 25b: (x-y)^2 gives exactly one point per x",
        length(%fast_points([1, -2, 1, 0, 0, 0], box)),
        2*box + 1),

  /* 4. Ordering is contract, asserted directly rather than inferred. */
  check_bool("item 25b: output is its own sort",
             block([s], s : %fast_points([5, -13, 1, -4, -4, -15], 200),
                   is(s = sort(s)))),

  /* 5. The property the whole design rests on: box is nearly free.  A budget
     rather than a timing assertion -- 2 s is ~600x the measured 0.003 s, so
     this fails only if the scan has become superlinear, not on machine noise. */
  t0 : elapsed_real_time(),
  r1 : %fast_points([5, -13, 1, -4, -4, -15], 20000),
  check_bool("item 25b: box 20000 completes within 2 s",
             is(elapsed_real_time() - t0 < 2)),
  check("item 25b: box 20000 finds the four known points",
        length(r1), 4),

  true
)$
```

Register it in `run_all_tests` immediately after `test_lisp_oracle_item25(),`:

```maxima
  test_fast_oracle_item25b(),
```

- [ ] **Step 2: Run the suite to verify the new block fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -40`

Expected: **the run dies mid-block with a Maxima type error, printing no
`Results:` line.** `dio_points` is undefined, so `%fast_points` returns an
unevaluated noun; `=` and `#` compare against a noun happily and fail, but
`sublist` **type-checks its first argument** and raises, so the block aborts at
the `whole column has 2*box+1 points at x=0` assertion.

*(Measured during implementation. An earlier draft of this step predicted
`805 passed, 10 failed` on the theory that a noun never errors — true of the
comparisons, false of `sublist`.)*

What matters is what you see **before** the abort: every new assertion reached
must print `FAIL:`. Do not proceed if any of them PASSes.

**One of the eleven would pass vacuously if reached:** `box 20000 completes
within 2 s` is a time *budget*, and building a noun takes no time. It sits after
the abort point, so you will not see it in RED — but do not "fix" it if you do.
It is paired with `box 20000 finds the four known points`, which does fail.

Do **not** edit the test block to make RED tidier. The abort is a property of
the missing implementation, not a defect in the test.

- [ ] **Step 3: Implement the oracle in `dio_oracle.lisp`**

Append to `dio_oracle.lisp`:

```lisp
;;; ---------------------------------------------------------------------------
;;; The O(box) scan
;;;
;;; dio_brute_force above tests every lattice point: O(box^2), ~5 ns each.
;;; This one scans x and SOLVES for y, which is %brute_points' algorithm
;;; (test_diophantine_solver.mac) rather than a sweep -- O(box), so it beats
;;; both the sweep and the Maxima original everywhere.  Measured: box 20000 in
;;; 0.003 s, of which the ~0.85 ms compile is most.
;;;
;;; No fixnum variant, deliberately.  dio_brute_force has one because its inner
;;; loop runs per lattice point, where declared arithmetic pays.  This runs per
;;; ROW and is dominated by compile time, so a fixnum path would buy nothing and
;;; cost the overflow guard's complexity.  Generic bignum arithmetic only.
;;;
;;; ONE STATED LIMIT, not a guard: the all-zero equation is satisfied by every
;;; lattice point, so dio_points(0,0,0,0,0,0,box) correctly returns (2*box+1)^2
;;; points -- 1.6 billion at box 20000, which is the right answer and an
;;; unusable amount of memory.  No threshold is imposed because any choice would
;;; be arbitrary; dio_brute_force already behaves the same way, and the suite's
;;; assertion for that shape uses box 2.
;;; ---------------------------------------------------------------------------

(defun %oracle-points-form-quadratic (a b c d e f box)
  "Body form for the c /= 0 case: at each x, solve the quadratic IN Y

    c*y^2 + (b*x+e)*y + (a*x^2+d*x+f) = 0

whose leading coefficient is therefore C, not A, and whose discriminant is
(b*x+e)^2 - 4c*(a*x^2+d*x+f).

ANAPHORIC: the returned form pushes onto RESULT, which it does not bind -- the
caller splices it inside (let ((result '())) ...).  Same for the linear form
below.  This keeps both forms to one job, building the scan, but it does mean
neither is usable on its own."
  `(loop for x from ,(- box) to ,box do
     (let* ((bb (+ (* ,b x) ,e))
            (dy (- (* bb bb) (* ,(* 4 c) (+ (* ,a x x) (* ,d x) ,f)))))
       (when (>= dy 0)
         (let ((rt (isqrt dy)))
           ;; isqrt truncates, so squaring back is the perfect-square test.
           (when (= (* rt rt) dy)
             (let ((ys '()))
               ;; A double root (rt = 0) must be emitted ONCE.  %brute_points
               ;; instead de-duplicates with a member check against everything
               ;; accumulated so far, which is what makes it quadratic.
               (dolist (s (if (zerop rt) '(1) '(1 -1)))
                 (multiple-value-bind (q r) (truncate (+ (- bb) (* s rt))
                                                      ,(* 2 c))
                   ;; truncate's remainder is the exact-divisibility test, and
                   ;; it is correct for negative numerator or denominator --
                   ;; a floor-based test would not be.
                   (when (and (zerop r) (<= (abs q) ,box))
                     (push q ys))))
               ;; x ascends in the loop, so sorting WITHIN the row is what makes
               ;; the whole result ascending lexicographic.  Which sign gives
               ;; the larger y depends on the sign of c, so this cannot be
               ;; decided when the code is generated.
               (dolist (y (sort ys #'<))
                 (push (list '(mlist simp) x y) result)))))))))

(defun %oracle-points-form-linear (a b d e f box)
  "Body form for the c = 0 case, where the equation is LINEAR in y:
(b*x+e)*y + (a*x^2+d*x+f) = 0.  Still O(box) -- not a fallback to the sweep."
  `(loop for x from ,(- box) to ,box do
     (let ((bb (+ (* ,b x) ,e))
           (aa (+ (* ,a x x) (* ,d x) ,f)))
       (if (zerop bb)
           ;; No y term at this x: either every y works or none does.
           (when (zerop aa)
             (loop for y from ,(- box) to ,box do
               (push (list '(mlist simp) x y) result)))
           (multiple-value-bind (q r) (truncate (- aa) bb)
             (when (and (zerop r) (<= (abs q) ,box))
               (push (list '(mlist simp) x q) result)))))))

(defun make-points-oracle (a b c d e f box)
  "Return a COMPILED niladic function that scans x,y in [-box, box] and returns
every integer solution of a*x^2+b*x*y+c*y^2+d*x+e*y+f = 0 as a Maxima list of
Maxima pairs, ascending lexicographic by (x, y).

Same contract as dio_brute_force, different algorithm: O(box) rather than
O(box^2).  Arithmetic is generic, so it is correct at any coefficient size."
  (unless (every #'integerp (list a b c d e f box))
    (merror "dio_points: a, b, c, d, e, f and box must all be integers; got a=~a b=~a c=~a d=~a e=~a f=~a box=~a" a b c d e f box))
  (when (< box 0)
    (merror "dio_points: box must not be negative, got ~a" box))
  (compile nil
    `(lambda ()
       (declare (optimize (speed 3) (safety 1)))
       (let ((result '()))
         ,(if (zerop c)
              (%oracle-points-form-linear a b d e f box)
              (%oracle-points-form-quadratic a b c d e f box))
         (cons '(mlist simp) (nreverse result))))))

(defun $dio_points (a b c d e f box)
  "Maxima entry point: dio_points(a, b, c, d, e, f, box).

The working oracle.  dio_brute_force is retained as the reference it is checked
against -- see test_fast_oracle_item25b."
  (funcall (make-points-oracle a b c d e f box)))
```

- [ ] **Step 4: Run the suite to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -30`

Expected: `Results: 815 passed, 0 failed` — 804 plus 11 new assertions.

If the agreement assertion fails, the printed `MISMATCH` line names the
equation and both answers. Check the `c = 0` rows first: the linear branch is
the part with no Maxima counterpart to have been cross-checked against before.

- [ ] **Step 5: Commit**

```bash
git add dio_oracle.lisp test_diophantine_solver.mac
git commit -m "feat: dio_points, an O(box) compiled oracle

Scans x and solves the resulting quadratic in y -- %brute_points' algorithm
rather than dio_brute_force's lattice sweep -- so it is O(box) AND compiled and
beats both existing oracles everywhere.  Measured: box 20000 in 0.003 s, mostly
the ~0.85 ms compile.

c = 0 gets its own linear branch rather than falling back to the sweep, which
is coverage %brute_points never had: it raises on c = 0, since its formula
divides by 2c.

Checked three ways -- against the dumb O(box^2) sweep, and against %brute_points
where that one can run at all.  No call site is converted yet."
```

---

### Task 2: Convert the call sites

**Files:**
- Modify: `test_diophantine_solver.mac` (12 call sites)

**Interfaces:**
- Consumes: `%fast_points(coeffs, box)` from Task 1.
- Produces: nothing new. `%brute_points` and `dio_brute_force` remain defined and
  are called only from `test_lisp_oracle_item25` and `test_fast_oracle_item25b`.

**Deviation from the spec, deliberate.** Spec §5 says each call site splats the
coefficient list into six scalar arguments. Using the `%fast_points` wrapper
instead makes every site a **one-word rename** with arguments untouched, rather
than twelve hand-written rewrites of the form `dio_points(cf[1], cf[2], …)`.
Same result, far less room for a transcription slip, and the suite keeps the
`(coeffs, box)` convention it already uses everywhere. The Lisp API is unchanged
and still takes six scalars, matching `dio_brute_force`.

- [ ] **Step 1: Rename the twelve call sites**

Each is a bare `%brute_points` → `%fast_points` rename; arguments are unchanged
because the wrapper takes the same `(coeffs, box)` shape. The twelve sites, with
the text as it currently stands:

| line | current text |
|---|---|
| 2171 | `      miss : sublist(%brute_points(cc, 120),` |
| 2354 | `  bf  : %brute_points([-3, 1, 1, 2, -1, 1], 300),` |
| 2365 | `  bf  : %brute_points([5, -13, 1, -4, -4, -15], 300),` |
| 2838 | `              missing : sublist(%brute_points(cf, box),` |
| 3047 | `          sublist(%brute_points([-6,-6,6,2,-2,-4], box),` |
| 3051 | `          length(%brute_points([-6,-6,6,2,-2,-4], box)), 6)),` |
| 3062 | `          sublist(%brute_points([-4,4,4,1,-2,-3], box),` |
| 3066 | `          length(%brute_points([-4,4,4,1,-2,-3], box)), 4)),` |
| 3080 | `          sublist(%brute_points([-3,-6,6,1,1,0], box),` |
| 3084 | `          %brute_points([-3,-6,6,1,1,0], box), [[0, 0]])),` |
| 3094 | `          sublist(%brute_points([3,6,-6,1,1,0], box),` |
| 3098 | `          %brute_points([3,6,-6,1,1,0], box), [[0, 0]])),` |

**Do NOT touch line 3981**, inside `test_lisp_oracle_item25` — it is the
cross-check, and converting it would make that assertion compare `dio_points`
against `dio_points`. Likewise leave every occurrence inside
`test_fast_oracle_item25b`.

Line numbers shift as you edit. Verify with
`grep -n '%brute_points(' test_diophantine_solver.mac` afterwards: exactly
**three** call sites must remain — the definition at `:2267`, the cross-check in
`test_lisp_oracle_item25`, and the one in `test_fast_oracle_item25b`'s agreement
grid. (Comment mentions of the name are fine and are not call sites.)

- [ ] **Step 2: Update the two comments that describe the old arrangement**

At `:2406` the comment reads `GROUND TRUTH IS %brute_points, NOT the old path.`
and at `:2873` `test_hyperbolic_sweep already carries that (%brute_points, 576
equations)`. Both now name the wrong function. Change each to `%fast_points`,
and at `:2419` — `excluded because %brute_points solves a quadratic in y and
divides by 2c` — note that this exclusion reason **no longer applies**, since
`dio_points` has a `c = 0` branch. Leave the exclusion itself in place (removing
it is a coverage change, which belongs in Task 3, not here) but say in the
comment that it is now a historical limit rather than a current one.

- [ ] **Step 3: Run the suite**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -30`

Expected: `Results: 815 passed, 0 failed` — **unchanged from Task 1**. This
task converts implementations, not assertions; a changed count means a call site
was altered rather than renamed.

This is the load-bearing check of the whole conversion: the same assertions, on
the same equations, at the same boxes, now answered by a different oracle. If any
assertion changes verdict, the two oracles disagree somewhere the cross-check
grid does not reach — investigate rather than adjusting the test.

- [ ] **Step 4: Confirm the suite got no slower**

Run: `/usr/bin/time -f "SUITE_WALL=%e s" maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -3`

Expected: at or below the 35.9 s baseline. Record the number — Task 3 spends
against it.

- [ ] **Step 5: Commit**

```bash
git add test_diophantine_solver.mac
git commit -m "refactor: point the suite's oracles at dio_points

Twelve call sites move from %brute_points to %fast_points, the list-taking
wrapper over dio_points.  Same assertions, same equations, same boxes, answered
by a different oracle -- so the assertion count is unchanged by design.

%brute_points and dio_brute_force stay defined and keep their cross-check role;
neither is called by any other test now."
```

---

### Task 2b: Drop `dio_points`' per-call compile

**Added mid-execution, 2026-08-01, on the human's decision.** Task 2 measured
the conversion as a **0.7 s regression**, not a saving. Cause: `dio_points`
compiles a fresh lambda per call, and `test_hyperbolic_sweep` calls it 576 times
with different coefficients, so nothing can be cached.

**Measured over the 336-equation grid at box 60:**

| | time |
|---|---|
| per-call `compile` with coefficients spliced as literals | **0.663 s** |
| one generic function, coefficients as arguments, compiled at load | **0.001 s** |

663×, identical results (1560 points). Literal-splicing amortises its ~0.85 ms
compile only when the inner loop runs box² times. **This scan runs box times, so
the compile is the entire cost** — the technique that made `dio_brute_force` fast
makes `dio_points` slow.

`dio_brute_force` **keeps** its per-call compile: its inner loop does run box²
times. (Measured for the record: at box 60 the generic version wins, 0.000 s
against 0.002 s; at box 300 the spliced one wins, 0.002 s against 0.003 s. The
crossover is around box 300, and it is called only by the cross-check at box 12
— so this is a follow-up worth considering, not a change made here.)

**Files:**
- Modify: `dio_oracle.lisp`

**Interfaces:**
- Consumes: nothing.
- Produces: `dio_points(a, b, c, d, e, f, box)` — **unchanged signature and
  unchanged behaviour**, different construction. `make-points-oracle` ceases to
  exist.

- [ ] **Step 1: Replace the constructor with a single function**

Delete `%oracle-points-form-quadratic`, `%oracle-points-form-linear` and
`make-points-oracle`. Replace with one plain function holding the same
algorithm, coefficients as arguments:

```lisp
(defun dio-points-scan (a b c d e f box)
  "Scan x in [-box, box], solving for y at each x.  Returns every integer
solution of a*x^2+b*x*y+c*y^2+d*x+e*y+f = 0 with both coordinates in the box, as
a Maxima list of Maxima pairs, ascending lexicographic by (x, y).

NOT built by splicing coefficients into a compiled lambda, unlike
dio_brute_force above -- deliberately.  That technique amortises its ~0.85 ms
compile over an inner loop running box^2 times.  This scan runs box times, so
the compile IS the cost: measured over 336 equations at box 60, per-call compile
took 0.663 s against 0.001 s for this version.  Same answers, 663x."
  (declare (optimize (speed 3) (safety 1)))
  (unless (every #'integerp (list a b c d e f box))
    (merror "dio_points: a, b, c, d, e, f and box must all be integers; got a=~a b=~a c=~a d=~a e=~a f=~a box=~a" a b c d e f box))
  (when (< box 0)
    (merror "dio_points: box must not be negative, got ~a" box))
  (let ((result '()))
    (if (zerop c)
        ;; Linear in y: (b*x+e)*y + (a*x^2+d*x+f) = 0.  Still O(box).
        (loop for x from (- box) to box do
          (let ((bb (+ (* b x) e))
                (aa (+ (* a x x) (* d x) f)))
            (if (zerop bb)
                ;; No y term at this x: every y works, or none does.
                (when (zerop aa)
                  (loop for y from (- box) to box do
                    (push (list '(mlist simp) x y) result)))
                (multiple-value-bind (q r) (truncate (- aa) bb)
                  (when (and (zerop r) (<= (abs q) box))
                    (push (list '(mlist simp) x q) result))))))
        ;; Quadratic in y: c*y^2 + (b*x+e)*y + (a*x^2+d*x+f) = 0, so the
        ;; leading coefficient is C and the discriminant is as below.
        (loop for x from (- box) to box do
          (let* ((bb (+ (* b x) e))
                 (dy (- (* bb bb) (* 4 c (+ (* a x x) (* d x) f)))))
            (when (>= dy 0)
              (let ((rt (isqrt dy)))
                ;; isqrt truncates, so squaring back is the perfect-square test.
                (when (= (* rt rt) dy)
                  (let ((ys '()))
                    ;; rt = 0 is a double root: emit it ONCE.
                    (dolist (s (if (zerop rt) '(1) '(1 -1)))
                      (multiple-value-bind (q r)
                          (truncate (+ (- bb) (* s rt)) (* 2 c))
                        ;; truncate's remainder is the exact-divisibility test.
                        (when (and (zerop r) (<= (abs q) box))
                          (push q ys))))
                    ;; x ascends in the loop, so sorting WITHIN the row is what
                    ;; makes the whole result ascending lexicographic.  Which
                    ;; sign gives the larger y depends on the sign of c.
                    (dolist (y (sort ys #'<))
                      (push (list '(mlist simp) x y) result))))))))) 
    (cons '(mlist simp) (nreverse result))))

(defun $dio_points (a b c d e f box)
  "Maxima entry point: dio_points(a, b, c, d, e, f, box).

The working oracle.  dio_brute_force is retained as the reference it is checked
against -- see test_fast_oracle_item25b."
  (dio-points-scan a b c d e f box))
```

Leave `make-oracle`, `$dio_brute_force`, `%oracle-poly-form`,
`%oracle-delta-form` and `%oracle-fixnum-safe-p` exactly as they are.

- [ ] **Step 2: Run the suite**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -30`

Expected: `Results: 815 passed, 0 failed` — **unchanged**. This is a
construction change with identical behaviour; every existing assertion,
including the three-way agreement grid and the `box 20000` budget, must still
pass untouched. A changed count means the algorithm was altered in the move.

- [ ] **Step 3: Confirm the regression is gone**

Run: `/usr/bin/time -f "SUITE_WALL=%e s" maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -3`

Expected: **at or below 35.9 s**, the pre-conversion baseline — Task 2 measured
36.7 s with the per-call compile. Record the number; Task 3 spends against it.

- [ ] **Step 4: Commit**

```bash
git add dio_oracle.lisp
git commit -m "perf: drop dio_points' per-call compile

Splicing coefficients into a compiled lambda amortises its ~0.85 ms compile over
an inner loop running box^2 times. dio_points' loop runs box times, so the
compile was the entire cost -- and the sweep calls it 576 times with different
coefficients, so nothing could be cached. Measured over 336 equations at box 60:
0.663 s before, 0.001 s after, identical results.

dio_brute_force keeps its per-call compile; its inner loop does run box^2 times."
```

---

### Task 3: Measure, then raise the boxes

**Files:**
- Modify: `test_diophantine_solver.mac` (box values only)

**Interfaces:**
- Consumes: `%fast_points` and the converted call sites from Task 2.
- Produces: nothing new.

**The oracle is no longer the cost.** At these sites the oracle's output is
compared against `%points_in_box(r, box)`, which instantiates the solver's
parametric families over the box. Raising the box makes the **solver** work
harder, and that is the binding constraint. So this task measures before it
edits.

- [ ] **Step 1: Measure what each box increase actually costs**

The four sites with a box worth raising, and their current values:

| block | line | current box |
|---|---|---|
| `test_legendre_non_primitive` | 2171 | 120 |
| `test_hyperbolic_differential` | 2354, 2365 | 300 |
| `test_hyperbolic_sweep` | 2838 | 60 |
| `test_class_coverage_item9` | 3036 | 120 |

*(Block names corrected 2026-08-01 — an earlier draft attributed 2171 and
2354/2365 to the wrong blocks. The line numbers and code patterns were right and
are what to match on.)*

Write `/tmp/claude-1000/-home-serge-src-diophantine/5c071f04-5fda-4f84-871f-88d7e0bd6d74/scratchpad/box_cost.mac`
timing **both halves** at each candidate box — the oracle call and the
`%points_in_box` call — for one representative equation per block:

```maxima
display2d : false$
load("diophantine_solver.mac")$
load("dio_oracle.lisp")$
%fast_points(coeffs, box) :=
  dio_points(coeffs[1], coeffs[2], coeffs[3],
             coeffs[4], coeffs[5], coeffs[6], box)$
for cf in [[-3, 1, 1, 2, -1, 1], [5, -13, 1, -4, -4, -15],
           [-6, -6, 6, 2, -2, -4], [1, 1, -1, 0, 0, -1]] do
  for box in [60, 120, 300, 1000, 3000] do
    block([t0, r, torc, tpib],
      t0 : elapsed_real_time(),
      r  : %fast_points(cf, box),
      torc : elapsed_real_time() - t0,
      t0 : elapsed_real_time(),
      %points_in_box(%solve_hyperbolic_legendre(cf, [x, y]), box),
      tpib : elapsed_real_time() - t0,
      print(sconcat(string(cf), " box ", box,
                    ": oracle ", torc, " s | points_in_box ", tpib, " s")))$
```

Run it and record the table. The `%points_in_box` column is what decides each
box; the oracle column should stay near-flat and is the control.

- [ ] **Step 2: Raise each box as far as the budget allows**

Budget: **the suite's total wall time stays roughly flat** against the number
Task 2 Step 4 recorded. Raise each of the four boxes to the largest candidate
whose measured `%points_in_box` cost fits, leaving the others' shares intact.

Sites where `%points_in_box` grows steeply keep their current box. That is a
legitimate outcome, not a failure — record it in the commit message with the
measurement, so the next person does not re-derive it.

Edit only the box literals:
- `:2171` — the two `120` arguments on the `%fast_points` and `%points_in_box`
  lines. **Both must change together**; they describe the same region and the
  assertion is meaningless if they differ.
- `:2354` and `:2365` — the `300` arguments, and the matching `%points_in_box`
  bound in the same assertions.
- `:2818` (the `box : 60` in `test_hyperbolic_sweep`).
- `:3036` (the `box : 120` in `test_class_coverage_item9`).

- [ ] **Step 3: Run the suite**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -30`

Expected: `Results: 815 passed, 0 failed`.

**A larger box can legitimately turn an assertion red**, and that is the point
of raising it: a solution outside the old box that the solver misses is a real
finding, not a test problem. If that happens, STOP and report it rather than
lowering the box back — it is exactly the class of defect items 9, 10 and 20
were, and the plan's author wants to know.

- [ ] **Step 4: Confirm the budget held**

Run: `/usr/bin/time -f "SUITE_WALL=%e s" maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -3`

Expected: within a couple of seconds of Task 2 Step 4's number. If it is
substantially higher, lower the most expensive box until it fits and record
which one and why.

- [ ] **Step 5: Commit**

```bash
git add test_diophantine_solver.mac
git commit -m "test: raise oracle box sizes now that the oracle is not the cost

The binding constraint is %points_in_box, which instantiates the solver's
parametric families over the box -- not the oracle, which is near-flat in box.
Boxes raised to what that measured cost allows within a flat suite-time budget;
the measurements, including the sites that could NOT be raised, are in the plan's
Task 3."
```

---

### Task 4: Record the result

**Files:**
- Modify: `docs/TODO.md` (item 25)
- Modify: `docs/superpowers/specs/2026-08-01-fast-oracle-conversion-design.md`

**Interfaces:**
- Consumes: the measurements from Tasks 2 and 3.
- Produces: nothing code-facing.

- [ ] **Step 1: Update TODO item 25**

Change the item 25 heading from `— PARTIALLY RESOLVED` to `— RESOLVED`, update
its status paragraph, and add a subsection recording what the conversion
actually taught. Use the real numbers from Tasks 2 and 3; the bracketed slots
below are for those measurements.

```markdown
**Resolved (2026-08-01).** The conversion is done, and it did not go the way
this item predicted.

**The obvious conversion was a regression, and measuring it is what caught
that.** `%brute_points` is not a naive sweep — it scans `x` and solves the
quadratic in `y`, so it is **O(box)**. Pointing the suite at the O(box²)
`dio_brute_force` would have been ~2× slower at the boxes the suite actually
uses: measured over a 336-equation grid at box 60, 0.278 s against 0.318 s for
identical results. The crossover is near box 150; the sweeps run at 60 and 120,
and the `ratsimp` loops at 6. **The 650× headline in this item was measured at
box 300 on a shape the suite does not use.**

**What shipped instead** is `dio_points` — that same O(box) algorithm compiled,
so it beats both. Box 20000 costs 0.003 s, essentially all of it the ~0.85 ms
compile. `c = 0` gets a linear branch rather than the error `%brute_points`
raises, which is coverage the suite never had.

**Both old oracles are kept as cross-check fixtures**, not deleted:
`dio_brute_force` because a dumb O(box²) sweep is obviously correct by
inspection, and `%brute_points` because it is the only oracle not written in
Lisp, so a shared misconception in `dio_oracle.lisp` cannot pass unnoticed.

**Boxes raised: [per-site list from Task 3].** The binding constraint turned
out not to be the oracle at all but `%points_in_box`, which instantiates the
solver's parametric families over the box. Suite: **815 passed, 0 failed**,
wall time [N] s against 35.9 s before.

**The lesson worth carrying:** the first part of this item measured the oracle
in isolation and got a real number that was irrelevant, because it profiled a
shape the caller does not use. The conversion was gated on "per-call compile
cost", which turned out not to be the deciding factor either — the algorithm
was.
```

- [ ] **Step 2: Update the spec's status line**

```markdown
**Status:** implemented 2026-08-01 per
`docs/superpowers/plans/2026-08-01-fast-oracle-conversion-impl.md`.
```

- [ ] **Step 3: Verify the suite is still green**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -5`

Expected: `Results: 815 passed, 0 failed`. Documentation cannot affect it; this
confirms nothing was edited by accident.

- [ ] **Step 4: Commit**

```bash
git add docs/TODO.md docs/superpowers/specs/2026-08-01-fast-oracle-conversion-design.md
git commit -m "docs: TODO item 25 resolved -- conversion done, and it inverted the premise"
```

---

## Notes for the implementer

**The three-way agreement grid is the safety net for everything else.** If it is
green, `dio_points` matches an obviously-correct sweep and an independent Maxima
implementation. Do not weaken it to make something else pass.

**`%brute_points` raises on `c = 0`** — that is why the agreement grid guards its
call with `if cc # 0`. The two Lisp oracles still compare on those rows.

**The `c = 0` linear branch is the part with no prior art in this codebase.**
`%brute_points` never handled it, so there is no existing implementation to have
been checked against. It gets its coverage from `dio_brute_force` alone, which is
why the `c = 0` assertions in Task 1 compare against that one specifically.

**Ordering is contract and it is easy to break.** Within a row the two roots must
be sorted, because which of `±rt` gives the larger `y` depends on the sign of `c`.
Task 1's "output is its own sort" assertion is the direct check.
