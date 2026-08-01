# Compiled Lisp Brute-Force Oracle Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a compiled-Lisp brute-force oracle to the test suite — one Maxima
function `dio_brute_force(a,b,c,d,e,f,box)` that returns every integer solution
in the box, three orders of magnitude faster than the Maxima-interpreter oracles
it will eventually replace.

**Architecture:** A Lisp function `make-oracle` splices the six coefficients
into a `lambda` form as literals, compiles it with `(compile nil …)`, and
returns the closure. `$dio_brute_force` funcalls it. The generated inner loop
uses forward differencing — one `incf` per lattice point instead of
re-evaluating the polynomial.

**Tech Stack:** Common Lisp (SBCL, as shipped inside Maxima 5.49), Maxima. The
new file is the first `.lisp` in this repo.

**Spec:** `docs/superpowers/specs/2026-08-01-lisp-brute-force-oracle-design.md`

## Global Constraints

- **Branch is `item25-lisp-oracle`. The default branch is `master`; there is no
  `main` and no remote.**
- **This is test infrastructure only.** `diophantine_solver.mac` must not be
  modified by any task in this plan. No existing oracle is converted and no
  existing assertion changes.
- **The whole suite is the gate for every change:**
  `maxima --very-quiet -b test_diophantine_solver.mac`, which ends with
  `Results: <n> passed, <m> failed`. Read that line. A run can also die mid-way
  with a Maxima error, in which case **no `Results:` line is printed at all** —
  that is a failure, not a pass.
- **Baseline before this plan starts: `783 passed, 0 failed`** (measured 2026-08-01, not taken from the TODO — item 3 recorded 770 and assertions have been added since). Every task must
  end at `0 failed`, with the passed count risen by exactly the number of
  assertions that task adds.
- **`most-positive-fixnum` on this platform is `4611686018427387903`** (64-bit
  SBCL, measured).
- **`:lisp` in a Maxima batch file reads a single LINE.** A multi-line `defun`
  after `:lisp` fails with `incorrect syntax` on line 2. All Lisp lives in
  `dio_oracle.lisp` and arrives via `load`.
- Ordering of the returned solution list is **contract**: ascending
  lexicographic by `(x, y)`. Verified to equal `sort(%brute_points(…))` exactly.

---

## File Structure

| File | Status | Responsibility |
|---|---|---|
| `dio_oracle.lisp` | **create** | All Lisp. Form construction (`%oracle-poly-form`, `%oracle-delta-form`), the fixnum bound check (`%oracle-fixnum-safe-p`), `make-oracle`, and the single Maxima entry point `$dio_brute_force`. |
| `test_diophantine_solver.mac` | modify | `load("dio_oracle.lisp")` near the top; new `test_lisp_oracle_item25()` block; one line registering it in `run_all_tests`. |
| `docs/TODO.md` | modify | Item 25 status. |
| `docs/superpowers/specs/2026-08-01-lisp-brute-force-oracle-design.md` | modify | Status line. |

---

### Task 1: The oracle, with generic bignum arithmetic

**Files:**
- Create: `dio_oracle.lisp`
- Modify: `test_diophantine_solver.mac` (add `load`, add test block, register it)

**Interfaces:**
- Consumes: nothing.
- Produces:
  - `(make-oracle a b c d e f box &optional fixnump)` → a compiled closure of no
    arguments returning `((mlist simp) ((mlist simp) x y) …)`. `fixnump` is
    accepted and **ignored** in this task; Task 2 implements it.
  - Maxima: `dio_brute_force(a, b, c, d, e, f, box)` → a Maxima list of pairs.

- [ ] **Step 1: Write the failing test**

Add this block to `test_diophantine_solver.mac`. Put it immediately before the
final `run_all_tests()` definition, next to the other item-numbered blocks.

```maxima
/* ITEM 25 — compiled Lisp brute-force oracle.
 *
 * The oracle is what every other test is believed against, so it is verified
 * against the incumbent Maxima oracles before anything is converted to use it.
 * Agreement is asserted as exact LIST EQUALITY, not set equality: ascending
 * lexicographic order is part of dio_brute_force's contract (see the design
 * doc's section 3), and it is measured to equal sort(%brute_points(...)).
 *
 * Two oracles are compared against, because neither covers everything:
 *   - %brute_points solves the quadratic in y, so it cannot do c = 0 at all
 *     (it raises).
 *   - the ratsimp(subst(...)) double loop handles any shape but is O(box^2)
 *     in the Maxima interpreter, so the box must stay small.
 */
test_lisp_oracle_item25() := block(
  [box, cf, bp, orc, eq, brute, xi, yi],
  print(""),
  print("=== Item 25: compiled Lisp brute-force oracle ==="),

  box : 12,

  /* 1. Agreement with %brute_points, on the c # 0 equations it can handle.
     These are real equations from the suite: item 2's linear-terms
     reproducer, x^2-y^2=24, the 149-case, and the regression anchor. */
  for cf in [[1, 10, -11, -12, -1, -1],
             [1, 0, -1, 0, 0, -24],
             [5, -13, 1, -4, -4, -15],
             [-3, 1, 1, 2, -1, 1]] do (
    bp  : %brute_points(cf, box),
    orc : dio_brute_force(cf[1], cf[2], cf[3], cf[4], cf[5], cf[6], box),
    check(sconcat("item 25: oracle = %brute_points for ", string(cf)),
          orc, bp)
  ),

  /* 2. Agreement with the ratsimp(subst(...)) loop, INCLUDING c = 0 shapes
     that %brute_points raises on: x*y-6 and 3x^2+xy-x (item 2's f = 0 case). */
  for cf in [[1, 10, -11, -12, -1, -1],
             [0, 1, 0, 0, 0, -6],
             [3, 1, 0, -1, 0, 0],
             [0, 0, 0, 2, 0, -6]] do (
    eq : cf[1]*x^2 + cf[2]*x*y + cf[3]*y^2 + cf[4]*x + cf[5]*y + cf[6],
    brute : [],
    for xi : -box thru box do
      for yi : -box thru box do
        if ratsimp(subst([x = xi, y = yi], eq)) = 0 then
          brute : cons([xi, yi], brute),
    brute : sort(brute),
    orc : dio_brute_force(cf[1], cf[2], cf[3], cf[4], cf[5], cf[6], box),
    check(sconcat("item 25: oracle = ratsimp loop for ", string(cf)),
          orc, brute)
  ),

  /* 3. Bignum correctness.  Item 13's 11y^2+18xy+73x^2-4512273113 is the
     motivating real case, but its solutions are (+-7299, -+15580) and the box
     is symmetric about the origin, so reaching them needs 213 million points.
     Large coefficients over a TINY box are the same arithmetic affordably:
     intermediates here reach 8*10^18 against most-positive-fixnum 4.6*10^18. */
  check("item 25: bignum coefficients, 10^18 x^2 + 10^18 y^2 = 2*10^18",
        dio_brute_force(10^18, 0, 10^18, 0, 0, -2*10^18, 2),
        [[-1, -1], [-1, 1], [1, -1], [1, 1]]),

  /* 4. Degenerate shapes. */
  check("item 25: box 0 scans exactly the origin",
        dio_brute_force(1, 1, 1, 1, 1, 0, 0), [[0, 0]]),
  check("item 25: no solutions gives the empty list",
        dio_brute_force(1, 0, 1, 0, 0, -3, 5), []),
  check("item 25: every lattice point, all coefficients zero",
        length(dio_brute_force(0, 0, 0, 0, 0, 0, 2)), 25),

  true
)$
```

Register it by adding one line to `run_all_tests`, immediately after
`test_single_variable_item3(),`:

```maxima
  test_lisp_oracle_item25(),
```

- [ ] **Step 2: Run the suite to verify the new block fails**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -30`

Expected: the suite **completes** and reports `Results: 783 passed, 12 failed`.
An undefined Maxima function is a *noun*, not an error, so `dio_brute_force(…)`
comes back unevaluated and each `check` prints `FAIL:` with `actual:` showing
the noun form. The run does not die.

Do not proceed if any new assertion PASSes — that would mean it is vacuous.

- [ ] **Step 3: Write `dio_oracle.lisp`**

```lisp
;;; Compiled brute-force oracle for the test suite.
;;;
;;; TODO item 25 / docs/superpowers/specs/2026-08-01-lisp-brute-force-oracle-design.md
;;;
;;; This file is TEST INFRASTRUCTURE.  Nothing in diophantine_solver.mac uses
;;; it and nothing in it is part of the library's public API.
;;;
;;; The point is that the Maxima interpreter, not simplification, is what makes
;;; the existing oracles slow: on x^2+10xy-11y^2-12x-y-1 over a +-300 box,
;;; ratsimp(subst(...)) per point takes 1.30 s, hand-inlining the arithmetic
;;; still in Maxima takes ~1.0 s, and this file takes 0.001 s.

(in-package :maxima)

;;; ---------------------------------------------------------------------------
;;; Form construction
;;;
;;; Coefficients are spliced in as LITERALS and zero terms are omitted
;;; entirely, so x^2 - y^2 compiles to a two-term loop body rather than a
;;; six-term one with four multiplications by zero.  XFORM and YFORM are Lisp
;;; forms (a variable name, or a literal integer at loop entry).
;;; ---------------------------------------------------------------------------

(defun %oracle-poly-form (a b c d e f xform yform)
  "Build a form for a*x^2 + b*x*y + c*y^2 + d*x + e*y + f, dropping zero terms."
  (let ((terms '()))
    (unless (zerop a) (push `(* ,a ,xform ,xform) terms))
    (unless (zerop b) (push `(* ,b ,xform ,yform) terms))
    (unless (zerop c) (push `(* ,c ,yform ,yform) terms))
    (unless (zerop d) (push `(* ,d ,xform) terms))
    (unless (zerop e) (push `(* ,e ,yform) terms))
    (unless (zerop f) (push f terms))
    (if terms `(+ ,@(nreverse terms)) 0)))

(defun %oracle-delta-form (b c e xform yform)
  "Build a form for f(x,y+1) - f(x,y) = c*(2y+1) + b*x + e, dropping zero terms.
The constant c + e is folded into a single literal."
  (let ((terms '())
        (k (+ c e)))
    (unless (zerop c) (push `(* ,(* 2 c) ,yform) terms))
    (unless (zerop b) (push `(* ,b ,xform) terms))
    (unless (zerop k) (push k terms))
    (if terms `(+ ,@(nreverse terms)) 0)))

;;; ---------------------------------------------------------------------------
;;; The oracle
;;; ---------------------------------------------------------------------------

(defun make-oracle (a b c d e f box &optional fixnump)
  "Return a COMPILED closure of no arguments that scans x,y in [-box, box] and
returns every integer solution of a*x^2+b*x*y+c*y^2+d*x+e*y+f = 0 as a Maxima
list of Maxima pairs, in ascending lexicographic order by (x, y).

The closure is compiled with the coefficients baked in as literals.  Arithmetic
is generic, so it promotes to bignum and is correct at any coefficient size."
  (declare (ignore fixnump))            ; Task 2
  (compile nil
    `(lambda ()
       (declare (optimize (speed 3) (safety 1)))
       (let ((result '()))
         (loop for x from ,(- box) to ,box do
           ;; fxy starts at f(x, -box) and is stepped by the forward
           ;; difference, so the polynomial is evaluated once per ROW rather
           ;; than once per lattice point.
           (let ((fxy ,(%oracle-poly-form a b c d e f 'x (- box))))
             (loop for y from ,(- box) to ,box do
               (when (zerop fxy)
                 (push (list '(mlist simp) x y) result))
               (incf fxy ,(%oracle-delta-form b c e 'x 'y)))))
         ;; x ascends in the outer loop and y in the inner, and push reverses,
         ;; so one nreverse restores ascending lexicographic order -- which is
         ;; contract, not incidental: callers compare with list equality.
         (cons '(mlist simp) (nreverse result))))))

(defun $dio_brute_force (a b c d e f box &optional fixnump)
  "Maxima entry point: dio_brute_force(a, b, c, d, e, f, box).

Deliberately a single call that builds and runs the oracle.  A constructor plus
a runner would let a caller reuse a compiled closure, but no caller wants to --
every call site has different coefficients -- so the second step would be
ceremony at every one of them."
  (funcall (make-oracle a b c d e f box fixnump)))
```

- [ ] **Step 4: Load the new file from the suite**

In `test_diophantine_solver.mac`, immediately after the existing
`load("diophantine_solver.mac")$`, add:

```maxima
/* Item 25: compiled brute-force oracle for the tests.  Test infrastructure
   only -- the library does not use it.  Must be a separate .lisp file loaded
   this way: `:lisp` in a batch file reads a single LINE, so a multi-line defun
   written after it fails with `incorrect syntax` on line 2. */
load("dio_oracle.lisp")$
```

- [ ] **Step 5: Run the suite to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -30`

Expected: `Results: 795 passed, 0 failed` — the 783 baseline plus 12 new
assertions (4 + 4 + 1 + 3). If the count differs, one of the loops is not
running the number of iterations you expect; do not adjust the expectation
without finding out why.

- [ ] **Step 6: Commit**

```bash
git add dio_oracle.lisp test_diophantine_solver.mac
git commit -m "feat: compiled Lisp brute-force oracle for the test suite

make-oracle splices the six coefficients into a lambda form as literals,
compiles it, and returns the closure; dio_brute_force funcalls it.  The
generated inner loop uses forward differencing, so the polynomial is evaluated
once per row rather than once per lattice point.

Arithmetic is generic and so bignum-correct at any coefficient size.  The old
implementation's fixnum declarations under (safety 0) are deliberately not
copied: they wrap silently, and an oracle is the last place to accept a silent
wrong answer.

Verified against both incumbent oracles as exact list equality, including the
c = 0 shapes %brute_points raises on."
```

---

### Task 2: The opt-in fixnum path and its construction guard

**Files:**
- Modify: `dio_oracle.lisp`
- Modify: `test_diophantine_solver.mac` (extend `test_lisp_oracle_item25`)

**Interfaces:**
- Consumes: `make-oracle`, `%oracle-poly-form`, `%oracle-delta-form`,
  `$dio_brute_force` from Task 1.
- Produces: `(%oracle-fixnum-safe-p a b c d e f box)` → boolean; `make-oracle`'s
  `fixnump` argument becomes live; Maxima's `dio_brute_force` takes an optional
  8th argument.

- [ ] **Step 1: Write the failing test**

Append these assertions to `test_lisp_oracle_item25`, immediately before its
closing `true`. `cf` and `box` are already in the block's local-variable list
from Task 1, so no new locals are needed.

```maxima
  /* 5. The opt-in fixnum path.  It must agree exactly with the default path
     wherever it is allowed to run at all. */
  for cf in [[1, 10, -11, -12, -1, -1],
             [1, 0, -1, 0, 0, -24],
             [0, 1, 0, 0, 0, -6]] do
    check(sconcat("item 25: fixnum path = generic path for ", string(cf)),
          dio_brute_force(cf[1], cf[2], cf[3], cf[4], cf[5], cf[6], box, true),
          dio_brute_force(cf[1], cf[2], cf[3], cf[4], cf[5], cf[6], box)),

  /* 6. The guard.  This is the whole reason the fixnum path is opt-in rather
     than default: the same call WITHOUT the flag is correct (assertion 3
     above), and with it the answer would silently wrap -- so it must raise
     instead.  errcatch returns [] when its argument raised. */
  check("item 25: fixnum path refuses a box that would overflow",
        errcatch(dio_brute_force(10^18, 0, 10^18, 0, 0, -2*10^18, 2, true)),
        []),

  /* The guard must not be trigger-happy: an ordinary equation is fine. */
  check_bool("item 25: fixnum path accepts an ordinary box",
             is(dio_brute_force(1, 0, -1, 0, 0, -24, 12, true)
                = dio_brute_force(1, 0, -1, 0, 0, -24, 12))),

  /* The bound is on the ACCUMULATOR, not just the emitted values, and the
     accumulator steps one past the box -- so a c*y^2 form with box 1 must be
     refused even though |c| itself is under most-positive-fixnum.  This is
     the case that the obvious bound (|a|+..+|e|)*box^2+|f| accepts and that
     then overflows on the first incf. */
  check("item 25: guard covers the difference term, not only the polynomial",
        errcatch(dio_brute_force(0, 0, 4611686018427387000, 0, 0, 0, 1, true)),
        []),
```

- [ ] **Step 2: Run the suite to verify the new assertions fail**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E 'item 25|Results:'`

Expected: the three `errcatch`/agreement assertions involving the flag FAIL.
Specifically, with `fixnump` still ignored, the two `errcatch` assertions get a
non-empty list back (no error was raised) instead of `[]`. The
`fixnum path = generic path` assertions will already pass, since the argument is
ignored — that is expected and they are still worth having, because they must
keep passing once the flag is live.

- [ ] **Step 3: Implement the guard and the fixnum form**

In `dio_oracle.lisp`, add this before `make-oracle`:

```lisp
;;; ---------------------------------------------------------------------------
;;; Fixnum safety
;;;
;;; The old implementation (~/src/diophantine-old/dio_lisp_helpers.lisp:80)
;;; declares fixnum under (safety 0), which WRAPS SILENTLY.  Silent wrong
;;; answers are this project's recurring failure mode and an oracle is the last
;;; place to accept one, so the fast path is opt-in and checked once here, at
;;; construction -- never per lattice point.
;;;
;;; Two subtleties, both cases where the obvious bound
;;; (|a|+|b|+|c|+|d|+|e|)*box^2 + |f| ACCEPTS a box that overflows:
;;;
;;;   1. The accumulator runs one step past the box.  The inner loop incf's fxy
;;;      after processing y = box, so it transiently holds f(x, box+1).  Hence
;;;      box+1 throughout.
;;;   2. The difference term is not covered by the polynomial bound.  For c*y^2
;;;      with box = 1 the polynomial bound is |c| while the increment c*(2y+1)
;;;      reaches 3|c| -- so a c just under most-positive-fixnum passes and then
;;;      overflows on the first incf.
;;;
;;; The two parts are SUMMED rather than maxed, which also bounds the
;;; intermediate fxy + delta.  The result is loose; that is the safe direction.
;;; ---------------------------------------------------------------------------

(defun %oracle-fixnum-safe-p (a b c d e f box)
  "True when no intermediate of the generated fixnum loop can leave fixnum range."
  (let* ((n     (1+ box))
         (poly  (+ (* (+ (abs a) (abs b) (abs c) (abs d) (abs e)) n n) (abs f)))
         (delta (+ (* (+ (* 2 (abs c)) (abs b)) n) (abs c) (abs e))))
    (< (+ poly delta) most-positive-fixnum)))
```

Then replace `make-oracle` with this version. The only differences from Task 1
are the guard, the two `declare` forms, and dropping `(declare (ignore fixnump))`:

```lisp
(defun make-oracle (a b c d e f box &optional fixnump)
  "Return a COMPILED closure of no arguments that scans x,y in [-box, box] and
returns every integer solution of a*x^2+b*x*y+c*y^2+d*x+e*y+f = 0 as a Maxima
list of Maxima pairs, in ascending lexicographic order by (x, y).

Arithmetic is generic by default, so it promotes to bignum and is correct at any
coefficient size.  FIXNUMP requests the declared-fixnum fast path, which is
refused with an error when the box could overflow -- see %oracle-fixnum-safe-p."
  (when (and fixnump (not (%oracle-fixnum-safe-p a b c d e f box)))
    (merror "dio_brute_force: fixnum path would overflow at box ~a; omit the fixnum flag" box))
  (compile nil
    `(lambda ()
       (declare (optimize (speed 3) (safety ,(if fixnump 0 1))))
       (let ((result '()))
         (loop for x ,@(when fixnump '(fixnum)) from ,(- box) to ,box do
           (let ((fxy ,(%oracle-poly-form a b c d e f 'x (- box))))
             ,@(when fixnump '((declare (type fixnum fxy))))
             (loop for y ,@(when fixnump '(fixnum)) from ,(- box) to ,box do
               (when (zerop fxy)
                 (push (list '(mlist simp) x y) result))
               (incf fxy ,(%oracle-delta-form b c e 'x 'y)))))
         (cons '(mlist simp) (nreverse result))))))
```

Note `merror` rather than `error`: it is Maxima's error signal, so `errcatch`
on the Maxima side sees it. Keep the format string on **one line** and use
`~a` — `merror` runs its string through Maxima's `mformat`, and neither the
`~<newline>` continuation nor `~M` on a raw Lisp integer is worth relying on
here.

- [ ] **Step 4: Run the suite to verify it passes**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -30`

Expected: `Results: 801 passed, 0 failed` — 795 plus 6 new assertions
(3 + 1 + 1 + 1).

If the `guard covers the difference term` assertion fails, the bound is being
computed with `box` instead of `box+1`, or the two parts are being maxed rather
than summed.

- [ ] **Step 5: Commit**

```bash
git add dio_oracle.lisp test_diophantine_solver.mac
git commit -m "feat: opt-in fixnum path for the brute-force oracle, guarded at construction

The fixnum declarations are refused rather than trusted: make-oracle computes a
conservative bound once, at construction, and merror's if any intermediate could
leave fixnum range.  Two corrections to the obvious bound, both cases where it
would accept a box that wraps -- the accumulator steps one past the box, and the
forward-difference term is not covered by the polynomial bound (c*y^2 at box 1
reaches 3|c| against a bound of |c|).  Both parts are summed, at box+1."
```

---

### Task 3: Record the result

**Files:**
- Modify: `docs/TODO.md` (item 25)
- Modify: `docs/superpowers/specs/2026-08-01-lisp-brute-force-oracle-design.md`
  (status line)

**Interfaces:**
- Consumes: the measured suite count from Task 2.
- Produces: nothing code-facing.

- [ ] **Step 1: Measure the oracle against the incumbents, for the record**

Write `/tmp/oracle_bench.mac` and run it with
`maxima --very-quiet -b /tmp/oracle_bench.mac`:

```maxima
load("dio_oracle.lisp")$
eq : x^2 + 10*x*y - 11*y^2 - 12*x - y - 1$
for box in [100, 300] do (
  t0 : elapsed_real_time(), n : 0,
  for xi : -box thru box do
    for yi : -box thru box do
      if ratsimp(subst([x = xi, y = yi], eq)) = 0 then n : n + 1,
  print("maxima ratsimp box=", box, ":", elapsed_real_time() - t0, "s"))$
for box in [100, 300, 1000] do (
  t0 : elapsed_real_time(),
  n : dio_brute_force(1, 10, -11, -12, -1, -1, box),
  print("lisp oracle box=", box, ":", elapsed_real_time() - t0, "s"))$
```

Record the actual numbers. Do not copy the figures from the design doc — those
were taken on a prototype without forward differencing, and the real
implementation is expected to be faster.

- [ ] **Step 2: Update TODO item 25**

In `docs/TODO.md`, change the item 25 heading to end in `— PARTIALLY RESOLVED`
and insert a status paragraph directly under it, with the numbers from Step 1
substituted in place of the bracketed placeholders:

```markdown
**The oracle is built and verified (2026-08-01); no oracle is converted yet.**
`dio_oracle.lisp` provides `dio_brute_force(a,b,c,d,e,f,box[,fixnump])`, a
compiled closure with the coefficients spliced in as literals and a
forward-differenced inner loop. Measured on `x²+10xy−11y²−12x−y−1`:
**[N] s at box 300**, against 1.30 s for the `ratsimp(subst(…))` loop.
Verified against both incumbent oracles as exact list equality, including the
`c = 0` shapes `%brute_points` raises on. Suite: **801 passed, 0 failed**
(783 before).

**What remains open is the conversion**, and with it the only measurement that
decides whether it is worth doing: **per-call compile cost**. The suite's cost
is spread over many small oracles rather than one large one, so thousands of
equations means thousands of `compile` calls, and that has still not been
measured. Until it is, no suite runtime has improved.
```

- [ ] **Step 3: Update the spec's status line**

Change the spec's `**Status:**` line to:

```markdown
**Status:** implemented 2026-08-01 per
`docs/superpowers/plans/2026-08-01-lisp-brute-force-oracle-impl.md`. The
conversion of existing oracles (§6) remains out of scope and undone.
```

- [ ] **Step 4: Verify the suite is still green**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -5`

Expected: `Results: 801 passed, 0 failed`. Documentation changes cannot affect
it, so this is confirming nothing was edited by accident.

- [ ] **Step 5: Commit**

```bash
git add docs/TODO.md docs/superpowers/specs/2026-08-01-lisp-brute-force-oracle-design.md
git commit -m "docs: TODO item 25 partially resolved -- oracle built, conversion still open"
```

---

## Notes for the implementer

**Do not convert any existing oracle in this plan.** `%brute_points` and the
`ratsimp(subst(…))` loops stay exactly as they are. They are what the new oracle
is verified *against*; converting them in the same change would mean a later
suite regression could be the oracle rather than the library.

**If an agreement assertion fails, suspect the new oracle first.** The incumbent
oracles have been the suite's ground truth for the whole project. A disagreement
is far more likely to be a forward-differencing slip than a latent bug in
`%brute_points` — but confirm which by evaluating the equation directly at the
disputed point rather than assuming either way.

**The forward difference is `f(x, y+1) − f(x, y) = c·(2y+1) + b·x + e`.** If you
change `%oracle-delta-form`, re-derive it rather than adjusting it: the folded
constant is `c + e`, and getting it wrong produces answers that are right for
some equations and wrong for others — the `c = 0` cases in particular will keep
passing while the `c ≠ 0` ones drift.
