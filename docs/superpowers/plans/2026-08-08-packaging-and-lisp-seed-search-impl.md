# Packaging + Lisp Fused Seed Search Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the library into a loadable Maxima package (TODO item 33, folding in item 31), then replace `%form_norm1_seeds` with hand-written Lisp that fuses the PQa walk into it (TODO item 37), gated by a differential oracle.

**Architecture:** Part 1 (tasks 1–4) moves 44 scratch files out of the package root, replaces the hand-rolled `load_pathname` sibling load with one resolver that verifies its target actually defined itself, deletes the `display2d` global side effect, and ships a `.asd` for ASDF `load-source-op`. Part 2 (tasks 5–8) harvests a real tuple corpus, retires the Maxima implementation into the suite as an oracle, proves the corpus catches the known prototype bug by mutation, and only then lands the Lisp.

**Tech Stack:** Maxima 5.49 (`branch_5_49_base_796_g60186bb22_dirty`) on SBCL, hand-written Common Lisp in the `:maxima` package, ASDF 3.3.1 via `(require :asdf)`, plus `maxima-file.lisp` from robert-dodier/maxima-asdf.

## Global Constraints

- **The default branch is `master`. There is no `main`.** There is no remote; `git push` has nothing to push to.
- **The gate for every change is the full suite**, run from the project directory:
  `maxima --very-quiet -b test_diophantine_solver.mac`
  It ends with `Results: <n> passed, <m> failed`. **Read that line.** A run can also die mid-way with a Maxima error, in which case **no `Results:` line is printed at all** — that is a failure, not a pass.
- **Baseline measured 2026-08-08 immediately before this plan: `Results: 908 passed, 0 failed`, 64.9 s wall.** No task may reduce the passing count or introduce a failure.
- **Timing baselines, same session:** `x^2-1621*y^2-39729690000` solves in **12.74 s** interpreted and **2.63 s** after `compile_diophantine_core()`.
- **Never `load()` a sibling `.lisp` by bare name from library code.** Use `%dio_load_sibling` (Task 2) so a miss is loud.
- **Redefining a function after `compile()` breaks it silently.** Any function swap happens in source, never after `compile_diophantine_core()`.
- **Order is contract** for `%form_norm1_seeds`' return value: negation-closure appended, then dedup first-seen-wins. Downstream `%solve_hyperbolic_legendre` depends on it.
- Maxima manual lookups go through the running Maxima, not the web: `maxima --very-quiet --batch-string='describe("isqrt", exact);'`. `?`/`??` swallow the rest of the line — see `CLAUDE.md`.
- Commit messages: no `Co-Authored-By` trailers.

---

## File Structure

**Created:**
- `scratch/` — 44 files moved out of the package root (Task 1)
- `diophantine_solver.asd` — ASDF system definition, `load-source-op` only (Task 4)
- `test_seed_tuples.mac` — harvested `(a,b,c,n',T,D)` corpus, test data (Task 5)
- `dio_hyperbolic_seed_search.lisp` — fused Lisp `$%form_norm1_seeds` (Task 7)
- `scratch/harvest_seed_tuples.mac` — one-shot harvest script, kept for reproducibility (Task 5)

**Modified:**
- `diophantine_solver.mac` — `:103` display2d removed; `:136-145` sibling load replaced; `:2037-2127` `%form_norm1_seeds` removed; `:4425` core list; `:4392` stale cross-reference; `:2134` scratch path
- `test_diophantine_solver.mac` — gains `%form_norm1_seeds_oracle` and `test_seed_search_differential()`
- `README.md` — Install section, Performance numbers
- `docs/TODO.md` — items 31, 33, 37 resolved

---

### Task 1: Move scratch files out of the package root

**Files:**
- Create: `scratch/` (44 files moved by `git mv`)
- Modify: `diophantine_solver.mac:2134`, `docs/hyperbolic-interesting-details.md`, `docs/superpowers/plans/2026-07-25-hyperbolic-legendre-impl.md`, `docs/superpowers/specs/2026-08-01-item9-suborbit-closure-design.md`, `HANDOVER-hyperbolic-legendre.md`, `HANDOVER.md`
- Test: `test_diophantine_solver.mac` (unchanged — it is the gate)

**Interfaces:**
- Consumes: nothing
- Produces: a package root containing only `diophantine_solver.mac`, `dio_elliptic.lisp`, `dio_oracle.lisp`, `test_diophantine_solver.mac`, `hyperbolic_examples.mac`, `README.md`, `CLAUDE.md`, `.gitignore`, `docs/`

**`hyperbolic_examples.mac` MUST NOT move.** `test_diophantine_solver.mac:3222` does `load("hyperbolic_examples.mac")` — it is the pinned 125-equation corpus and part of the gate.

- [ ] **Step 1: Confirm the pre-move baseline**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -3`
Expected: `Results:  908  passed,  0  failed`

- [ ] **Step 2: Move the 44 files**

```bash
mkdir -p scratch
git mv HANDOVER-hyperbolic-legendre.md HANDOVER-output-formatting.md HANDOVER.md \
       MATH_BASED_SOLVER.txt QUADRATIC_DIOPHANTINE_WORKFLOW.md QUICK_START_GUIDE.mac \
       batch_test.mac clean_final.mac equation_analysis.mac execute_demo.mac \
       final_computation.mac final_large_solution.mac final_real_solve.mac \
       final_show.mac final_test.mac final_verification.mac \
       generate_large_solutions.mac good.mac infinite_solutions.mac \
       linear_algebra_solver.wxm minimal_diophantine_library.wxm \
       pos_def_9.mac pos_def_9_now.mac positive_definite_solver.mac \
       proper_analysis.mac quadratic_diophantine.wxm quadratic_form_solver.wxm \
       quick_analysis.mac real_diophantine_solver.wxm real_solve.mac \
       recurrence_discovery.mac recurrence_result.mac show_the_full.mac \
       solutions_21xy.txt solutions_list.mac solve_21xy.mac solve_21xy_param.mac \
       solve_3x2_17y2_19.mac solve_recurrence_now.mac solve_x2_3y2_6.mac \
       test_suite.wxm verify.mac verify_automorph_ladder.mac verify_pell_unit_4.mac \
       scratch/
```

- [ ] **Step 3: Verify the root is now exactly the package**

Run: `git ls-files | grep -v '^docs/\|^scratch/'`
Expected exactly these 8 lines: `.gitignore`, `CLAUDE.md`, `README.md`, `dio_elliptic.lisp`, `dio_oracle.lisp`, `diophantine_solver.mac`, `hyperbolic_examples.mac`, `test_diophantine_solver.mac`

- [ ] **Step 4: Repath the inbound references**

```bash
grep -rln --exclude-dir=.git --exclude-dir=scratch \
     'verify_automorph_ladder\.mac\|verify_pell_unit_4\.mac\|MATH_BASED_SOLVER\.txt' .
```

Edit each hit so the filename is prefixed `scratch/`. Known hits: `diophantine_solver.mac:2134` (`Reproduce with verify_automorph_ladder.mac` → `scratch/verify_automorph_ladder.mac`), plus `docs/hyperbolic-interesting-details.md`, `docs/superpowers/plans/2026-07-25-hyperbolic-legendre-impl.md`, `docs/superpowers/specs/2026-08-01-item9-suborbit-closure-design.md`, and the `HANDOVER*` files now under `scratch/`.

Leave references *inside* `scratch/` alone — those files sit next to each other and their relative names still resolve.

- [ ] **Step 5: Run the full suite**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -3`
Expected: `Results:  908  passed,  0  failed`

This is the real check on Step 2: if `hyperbolic_examples.mac` had moved, `corpus: hyperbolic_examples.mac loads` would fail and the count would drop.

- [ ] **Step 6: Commit**

```bash
git add -A
git commit -m "refactor: move 44 scratch files to scratch/, leaving only the package at the root

The documented install route pushes <dir>/\$\$\$.mac onto file_search_maxima,
which makes every .mac in the package directory loadable by bare name in the
caller's session.  A directory where load(good) and load(verify) resolve is
not a package.

hyperbolic_examples.mac stays: test_diophantine_solver.mac:3222 loads it as
the pinned 125-equation corpus.  Suite: 908 passed, 0 failed."
```

---

### Task 2: The sibling loader with a witness check

**Files:**
- Modify: `diophantine_solver.mac:136-145` (the `load(if load_pathname = false ...)` block and the comment above it)
- Test: manual load-mode matrix below, then the full suite

**Interfaces:**
- Produces: `%dio_load_sibling(fname, witness)` — `fname` a string like `"dio_elliptic.lisp"`, `witness` a Lisp function symbol like `?$%elliptic_scan`. Returns nothing useful; raises if the file did not define `witness`. Task 7 calls it a second time for `dio_hyperbolic_seed_search.lisp`.

The defect being fixed: today a missed sibling load prints a `file_search1` line and **carries on**, leaving `%elliptic_scan` undefined and every elliptic solve broken. That is the item 9/10/20 silent-wrong-answer class.

- [ ] **Step 1: Write the failing test — a deliberately unfindable sibling**

There is no in-suite harness for this; the test is a shell one-liner that hides the file and asserts the library refuses to load quietly.

```bash
mv dio_elliptic.lisp dio_elliptic.lisp.hidden
cd /tmp && maxima --very-quiet --batch-string='load("/home/serge/src/diophantine/diophantine_solver.mac")$ print("REACHED THE END")$' 2>&1 | tail -20
cd /home/serge/src/diophantine && mv dio_elliptic.lisp.hidden dio_elliptic.lisp
```

- [ ] **Step 2: Run it to confirm the current silent failure**

Expected **before** the fix: a `file_search1: dio_elliptic.lisp not found` line, and then `REACHED THE END` is printed anyway — the load carried on with `%elliptic_scan` undefined. That printed `REACHED THE END` is the bug.

- [ ] **Step 3: Replace the load block**

Replace `diophantine_solver.mac:143-145` (the two-line `load(if load_pathname = false ...)$` form) with the resolver, and rewrite the comment above it. Keep the existing comment's substance — why a separate `.lisp` and not inline `:lisp`, why not `dio_oracle.lisp`, and the measured failure — but retarget it at the new mechanism:

```maxima
/* Resolve a sibling .lisp shipped with this file, and PROVE it loaded.
 *
 * Four ways this library gets loaded, all of which must work:
 *
 *   loaded by bare name from the project dir   load_pathname set
 *   loaded by absolute path from elsewhere     load_pathname set
 *   loaded after the file_search push idiom    load_pathname set
 *   BATCHED (maxima -b diophantine_solver.mac) load_pathname is FALSE
 *
 * The first three resolve against load_pathname's directory; the fourth falls
 * back to a bare name, which file_search or the working directory answers.
 *
 * THE WITNESS CHECK IS THE POINT.  Before this existed, a missed sibling load
 * printed `file_search1: dio_elliptic.lisp not found` and then CARRIED ON,
 * leaving %elliptic_scan undefined and every elliptic solve broken — measured,
 * and silent, which is the TODO item 9/10/20 defect class.  ?fboundp returns
 * the Lisp function object or false, so a miss becomes a loud error here
 * instead of a wrong answer later. */
%dio_load_sibling(fname, witness) := block([dir, ok],
  dir : if load_pathname = false then "" else pathname_directory(load_pathname),
  ok : errcatch(load(sconcat(dir, fname))),
  if ok = [] then ok : errcatch(load(fname)),
  if ?fboundp(witness) = false then
    error("diophantine_solver: could not load the sibling file ", fname,
          ", so its entry point is undefined and every solve that needs it ",
          "would be silently broken.  Make the file findable in one of these ",
          "ways: (1) load this library by its full path so load_pathname ",
          "resolves it, (2) run from the directory holding it, (3) push ",
          "\"<dir>/$$$.lisp\" onto file_search_lisp, or (4) install the ",
          "package under ~/.maxima/.  See README.md, Install."))$

%dio_load_sibling("dio_elliptic.lisp", ?$%elliptic_scan)$
```

- [ ] **Step 4: Re-run the hidden-file test**

Run the Step 1 shell block again.
Expected **after** the fix: the `diophantine_solver: could not load the sibling file dio_elliptic.lisp ...` error, and **no** `REACHED THE END`.

- [ ] **Step 5: Run the load-mode matrix**

All four must load and solve:

```bash
# 1. bare name from the project directory
maxima --very-quiet --batch-string='load("diophantine_solver.mac")$ print(solve_diophantine(x^2+y^2-25))$' 2>&1 | tail -3
# 2. absolute path from elsewhere
cd /tmp && maxima --very-quiet --batch-string='load("/home/serge/src/diophantine/diophantine_solver.mac")$ print(solve_diophantine(x^2+y^2-25))$' 2>&1 | tail -3
# 3. after the push idiom, by bare name
cd /tmp && maxima --very-quiet --batch-string='push("/home/serge/src/diophantine/$$$.mac", file_search_maxima)$ push("/home/serge/src/diophantine/$$$.lisp", file_search_lisp)$ load(diophantine_solver)$ print(solve_diophantine(x^2+y^2-25))$' 2>&1 | tail -3
# 4. batched (load_pathname is false)
cd /home/serge/src/diophantine && maxima --very-quiet -b diophantine_solver.mac 2>&1 | tail -3
```

Expected: modes 1–3 print the 12 points of `x²+y²=25`; mode 4 completes with no `file_search1` line and no error.

- [ ] **Step 6: Run the full suite**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -3`
Expected: `Results:  908  passed,  0  failed`

- [ ] **Step 7: Commit**

```bash
git add diophantine_solver.mac
git commit -m "fix: sibling .lisp loads now prove they loaded, instead of failing silently

A missed sibling load printed file_search1 and CARRIED ON, leaving
%elliptic_scan undefined and every elliptic solve broken -- the item 9/10/20
silent-wrong-answer class.  %dio_load_sibling checks ?fboundp on the file's
entry point and raises, naming the four ways to make the file findable.

Verified against all four load modes, including batched, where load_pathname
is false.  Suite: 908 passed, 0 failed."
```

---

### Task 3: Delete the `display2d` global side effect (TODO item 31)

**Files:**
- Modify: `diophantine_solver.mac:103` (delete), `diophantine_solver.mac:4392` (stale cross-reference)
- Test: `print_solutions` read once under 2-D, then the full suite

**Interfaces:**
- Consumes: nothing
- Produces: nothing. Task 4 depends on this only in that `$translate_file` cannot get past this line.

Loading a library must not reconfigure the caller's session. It is also the first thing that kills `$translate_file` — measured, a file containing only `display2d : false$` and `foo(x) := x+1$` reproduces `#<function (lambda (var val)) ...> cannot be printed readably`, and the same file without the line translates clean.

- [ ] **Step 1: Read `print_solutions` output under 2-D, before the change**

```bash
maxima --very-quiet --batch-string='load("diophantine_solver.mac")$ display2d : true$ print_solutions(solve_diophantine(x^2+y^2-25))$ print_solutions(solve_diophantine(x^2-3*y^2-1))$' 2>&1 | tail -40
```

Record what it looks like. The 77 `print`/`sconcat`/`string` sites were all written and eyeballed under 1-D.

- [ ] **Step 2: Delete the line**

Delete `diophantine_solver.mac:103`, the sole `display2d : false$`. It is the only top-level `sym : val$` assignment in the file.

- [ ] **Step 3: Fix the now-stale cross-reference**

`diophantine_solver.mac:4392`, in `compile_diophantine_core`'s header, reads:

```
 * definitions, which is a side effect on their session in the same sense as
 * TODO item 31's `display2d : false`; it is theirs to ask for.
```

`display2d : false` is no longer in this file, so rewrite to state the principle without pointing at a line that is gone:

```
 * definitions, which is a side effect on the caller's session — the same
 * reason the library no longer sets `display2d` on load (TODO item 31); it is
 * theirs to ask for.
```

- [ ] **Step 4: Re-read `print_solutions` under 2-D and confirm merely different, not broken**

Run the Step 1 command again (now without the library forcing 1-D). Expected: the solution rows render in 2-D. Item 31's bar is *different rather than broken* — line breaks and spacing may change; a row that no longer shows its `x = …, y = …` pair, or output that is truncated or garbled, is a failure and must be fixed before proceeding.

- [ ] **Step 5: Run the full suite**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -3`
Expected: `Results:  908  passed,  0  failed`

The suite is unaffected because `test_diophantine_solver.mac:2` sets `display2d : false$` itself, before loading the library.

- [ ] **Step 6: Commit**

```bash
git add diophantine_solver.mac
git commit -m "fix: stop setting display2d on load -- TODO item 31

Loading a library must not reconfigure the caller's session, and this was the
file's only top-level assignment.  Nothing depended on it: the suite sets it
itself at line 2, before loading, and the library never reads it.

It is also what makes the file untranslatable -- a two-line file containing
only 'display2d : false\$' reproduces the \$translate_file abort
'#<function (lambda (var val))> cannot be printed readably', and the same
file without it translates clean.  Items 31 and 33 are one defect.

print_solutions re-read under 2-D: different, not broken.
Suite: 908 passed, 0 failed."
```

---

### Task 4: Ship `diophantine_solver.asd` and a README Install section

**Files:**
- Create: `diophantine_solver.asd`
- Modify: `README.md` ("Requirements" and "Loading the library" sections)
- Test: ASDF `load-source-op` from `/tmp`, then the full suite

**Interfaces:**
- Consumes: `%dio_load_sibling` from Task 2 (the `.mac` still loads its own siblings under `load-source-op`, harmlessly re-loading what ASDF already loaded)
- Produces: the `.asd` file that Task 7 adds one component line to

**The `.asd` lists only `dio_elliptic` at this point.** `dio_hyperbolic_seed_search` does not exist until Task 7 and an `.asd` naming a missing file would break `load-source-op`.

- [ ] **Step 1: Fetch `maxima-file.lisp`, which the `.asd` depends on**

```bash
mkdir -p /tmp/asdf-spike && cd /tmp/asdf-spike && \
  git clone -q https://github.com/robert-dodier/maxima-asdf.git
```

Only `maxima-file.lisp` (33 lines) is used. It is a standalone ASDF system with **no Quicklisp dependency** — `install_github`/`asdf_load` are the parts that need Quicklisp and drakma, and we do not use them.

- [ ] **Step 2: Write the failing test — load the system before the `.asd` exists**

```bash
cd /tmp && maxima --very-quiet --batch-string=':lisp (require :asdf)
:lisp (progn (push #p"/tmp/asdf-spike/maxima-asdf/" (symbol-value (find-symbol "*CENTRAL-REGISTRY*" :asdf))) (push #p"/home/serge/src/diophantine/" (symbol-value (find-symbol "*CENTRAL-REGISTRY*" :asdf))) t)
:lisp (funcall (intern "OOS" :asdf) (intern "LOAD-SOURCE-OP" :asdf) "diophantine_solver")
print(solve_diophantine(x^2+y^2-25))$' 2>&1 | tail -10
```

Expected: an ASDF `MISSING-COMPONENT` / "system not found" error.

- [ ] **Step 3: Write the `.asd`**

```lisp
;;; ASDF system definition for diophantine_solver.
;;;
;;; SUPPORTED OPERATION: load-source-op ONLY, i.e. maxima-asdf's
;;; asdf_load_source, or plain (asdf:oos 'asdf:load-source-op "diophantine_solver").
;;;
;;; load-op / compile-op / asdf_load are REFUSED, not merely untested.
;;; compile-op runs $translate_file over the whole .mac, and that was measured
;;; on 2026-08-08 (Maxima 5.49, SBCL, ASDF 3.3.1) to fail three separate ways:
;;;
;;;   1. `display2d : false$` at top level aborted translation outright with
;;;      "#<function (lambda (var val)) :in globals.lisp> cannot be printed
;;;      readably" -- display2d carries an assign-hook the translator cannot
;;;      dump.  That line has since been removed (TODO item 31), so this one
;;;      no longer bites, but it is why the two items are linked.
;;;   2. load_pathname is FALSE under $translate_file, so the sibling .lisp
;;;      load misses and the compilation unit aborts.
;;;   3. Top-level globals do not survive what does get through:
;;;      x^2-991y^2-1 came back "form_automorph: kbound must be a positive
;;;      integer, got %automorph_kbound".
;;;
;;; That third one is TODO item 36's finding -- compiling everything returns
;;; silently wrong answers -- at whole-file scale.  Item 36's
;;; compile_diophantine_core() is the supported way to get native speed: it
;;; compiles fifteen named pure-integer functions, a list gated by a green
;;; suite, not the whole file.
;;;
;;; :defsystem-depends-on ("maxima-file") is what makes this a maxima-asdf
;;; system.  maxima-file.lisp is 33 lines and needs plain ASDF only; Quicklisp
;;; and drakma are needed for install_github, which we do not use.
;;;
;;; dio_oracle.lisp is deliberately NOT a component: it is the test suite's
;;; independent oracle and the library must not load it.  See its header.

(defsystem diophantine_solver
  :defsystem-depends-on ("maxima-file")
  :name "diophantine_solver"
  :author "Serge De Marre"
  :description "Solver for binary quadratic Diophantine equations a*x^2+b*x*y+c*y^2+d*x+e*y+f = 0"
  :components ((:file "dio_elliptic")
               (:maxima-file "diophantine_solver")))
```

- [ ] **Step 4: Re-run the test**

Run the Step 2 shell block again.
Expected: the 12 points of `x²+y²=25`, printed from `/tmp`.

- [ ] **Step 5: Confirm the refusal is real, so the header is not speculation**

```bash
cd /tmp && maxima --very-quiet --batch-string=':lisp (require :asdf)
:lisp (progn (push #p"/tmp/asdf-spike/maxima-asdf/" (symbol-value (find-symbol "*CENTRAL-REGISTRY*" :asdf))) (push #p"/home/serge/src/diophantine/" (symbol-value (find-symbol "*CENTRAL-REGISTRY*" :asdf))) t)
:lisp (funcall (intern "LOAD-SYSTEM" :asdf) "diophantine_solver")
print(solve_diophantine(x^2-991*y^2-1))$' 2>&1 | tail -15
```

Expected: it fails. If the observed failure differs from reasons 2 and 3 in the header, **update the header to say what actually happened** — the file must record measurement, not prediction.

- [ ] **Step 6: Rewrite README "Requirements" and "Loading the library"**

Replace the current two-line "From a Maxima session started in this directory" with an **Install** section giving three routes in this order, and keep the existing `## Public API` table below it untouched:

1. **Search-path push (recommended, no dependencies).** Put in `maxima-init.mac`:
   ```maxima
   diophantine_source_dir : "/path/to/diophantine/"$
   push(sconcat(diophantine_source_dir, "$$$.mac"),  file_search_maxima)$
   push(sconcat(diophantine_source_dir, "$$$.lisp"), file_search_lisp)$
   ```
   then `load(diophantine_solver)$` from anywhere.
2. **Drop-in under `~/.maxima/`.** Both `file_search_maxima` and `file_search_lisp` already start there, so `load(diophantine_solver)$` works with no configuration at all.
3. **ASDF (optional).** Needs plain ASDF — `(require :asdf)` gives 3.3.1 on this Maxima — plus `maxima-file.lisp` from robert-dodier/maxima-asdf on `asdf:*central-registry*`. **`load-source-op` only**; state that `asdf:load-system` is refused and point at the `.asd` header for the three measured reasons.

Also correct the "Why this exists" bullet that calls the library "a single loadable `.mac` file" — it is now a package of one `.mac` and one `.lisp` (two after Task 7).

- [ ] **Step 7: Run the full suite**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -3`
Expected: `Results:  908  passed,  0  failed`

- [ ] **Step 8: Commit**

```bash
git add diophantine_solver.asd README.md
git commit -m "feat: ship diophantine_solver.asd and document three install routes

TODO item 33.  Verified from /tmp: (asdf:oos 'asdf:load-source-op
\"diophantine_solver\") loads and solves, needing only plain ASDF 3.3.1 plus
maxima-file.lisp -- no Quicklisp, no drakma, which corrects what item 33
assumed the dependency was.

load-op/compile-op are refused, not untested, and the .asd header carries the
three measured failures so nobody re-tries it hopefully.

Suite: 908 passed, 0 failed."
```

---

### Task 5: Harvest the tuple corpus and stand up the differential test

**Files:**
- Create: `scratch/harvest_seed_tuples.mac`, `test_seed_tuples.mac`
- Modify: `test_diophantine_solver.mac` (add `%form_norm1_seeds_oracle`, add `test_seed_search_differential()`, register it in `run_all_tests`)
- Test: the full suite

**Interfaces:**
- Consumes: the library's `%form_norm1_seeds(a, b, c, np, T, D)` → Maxima list of `[X, Y]` pairs
- Produces:
  - `test_seed_tuples.mac` defining `%seed_tuples : [[a,b,c,np,T,D], ...]$`
  - `%form_norm1_seeds_oracle(a, b, c, np, T, D)` in the suite — same signature, same return
  - `test_seed_search_differential()` — a suite test function taking no arguments

At this point the oracle is a **verbatim copy** of the live implementation, so the differential test is trivially green. That is expected: this task builds the harness and the corpus; Task 6 proves the corpus discriminates and Task 7 makes the comparison mean something.

**The oracle is copied rather than aliased, deliberately, and this is not the duplication a reviewer should flag.** Task 7 deletes the library's `%form_norm1_seeds`, at which point the suite's copy is the *only* Maxima implementation left — an alias of a function that no longer exists would be nothing at all. So this is a move staged across two tasks, not a duplicate. The harvest script's probe, by contrast, *is* aliased, for exactly the drift reason. And the trivially-green run is not worthless: comparing the copy against the live original over the whole corpus is what proves the transcription is faithful before Task 7 removes the thing it was copied from.

- [ ] **Step 1: Write the harvest script**

`scratch/harvest_seed_tuples.mac`. It shadows `%form_norm1_seeds` with a record-and-delegate wrapper, then drives the two grids the suite already uses.

```maxima
/* One-shot harvest of the (a,b,c,n',T,D) tuples that actually reach
 * %form_norm1_seeds, for the TODO item 37 differential gate.  Kept for
 * reproducibility: re-run it to widen test_seed_tuples.mac.
 *
 * Random tuples are useless here -- the arguments are constrained (P must be
 * integral, Q^2-4PR must equal D), so only the T-reduction ladder produces
 * valid ones.  Hence: harvest from real solves. */
display2d : false$
load("diophantine_solver.mac")$

%seed_tuple_log : []$

/* Clone the library's %form_norm1_seeds under a second name, so the shadow
 * below can delegate to the real algorithm.  ALIASED, NOT COPIED: pasting the
 * body here would be a third copy of it, free to drift from the one this
 * script is supposed to be recording.  Verified on 2026-08-08 that the clone
 * reproduces the original exactly, including the 90-digit
 * (5,-13,1,287719,28505,149) case. */
%dio_probe_def : fundef(%form_norm1_seeds)$
define(funmake(%form_norm1_seeds_probe, args(lhs(%dio_probe_def))),
       rhs(%dio_probe_def))$

%form_norm1_seeds(a, b, c, np, T, D) := (
  %seed_tuple_log : cons([a, b, c, np, T, D], %seed_tuple_log),
  %form_norm1_seeds_probe(a, b, c, np, T, D))$

/* Grid 1: test_hyperbolic_sweep's pinned 576 equations. */
for aa in [-3, -2, -1, 1, 2, 3] do
  for bb in [-3, -2, -1, 0, 1, 2, 3] do
    for cc0 in [-3, -2, -1, 1, 2, 3] do
      if bb^2 - 4*aa*cc0 > 0 and not %is_perfect_square(bb^2 - 4*aa*cc0) then
        for tr in [[0,0,-1], [0,0,2], [0,0,-4], [1,1,0], [1,-2,-3], [-2,1,1]] do
          errcatch(%solve_hyperbolic_legendre([aa, bb, cc0, tr[1], tr[2], tr[3]],
                                              [x, y]))$

/* Grid 2: the pinned 125-equation corpus, through the public entry point. */
load("hyperbolic_examples.mac")$
for eq in nice_eqs do errcatch(solve_diophantine(eq))$

/* Dedup, preserving first-seen order. */
%seed_tuples : block([uniq : [], t],
  for t in reverse(%seed_tuple_log) do
    if not member(t, uniq) then uniq : endcons(t, uniq),
  uniq)$

print("harvested ", length(%seed_tuple_log), " calls, ",
      length(%seed_tuples), " unique tuples")$

with_stdout("test_seed_tuples.mac",
  print("/* Harvested (a,b,c,n',T,D) tuples reaching %form_norm1_seeds, for the"),
  print("   TODO item 37 differential gate.  GENERATED by"),
  print("   scratch/harvest_seed_tuples.mac -- re-run that to widen it."),
  print("   Source grids: test_hyperbolic_sweep's pinned 576 equations and the"),
  print("   pinned 125-equation hyperbolic_examples.mac corpus. */"),
  print(sconcat("%seed_tuples : ", string(%seed_tuples), "$")))$
```

- [ ] **Step 2: Run the harvest**

Run: `maxima --very-quiet -b scratch/harvest_seed_tuples.mac 2>&1 | tail -5`
Expected: a `harvested N calls, M unique tuples` line with **M ≥ 200**. If M is under 200 the corpus is too thin — add a third grid over `aa, bb, cc0` in `[-5..5]` before continuing.

- [ ] **Step 3: Sanity-check the generated file**

Run: `head -6 test_seed_tuples.mac && maxima --very-quiet --batch-string='load("test_seed_tuples.mac")$ print(length(%seed_tuples), first(%seed_tuples))$' 2>&1 | tail -3`
Expected: the file loads and prints the tuple count and a six-element first tuple.

- [ ] **Step 4: Add the oracle and the differential test to the suite**

In `test_diophantine_solver.mac`, immediately before `test_compile_core_item36`'s definition, add:

```maxima
/* ===== TODO item 37: the retired Maxima %form_norm1_seeds, kept as oracle =====
 *
 * This was the library's implementation until dio_hyperbolic_seed_search.lisp
 * replaced it.  It is retained here rather than deleted, following item 25's
 * precedent, because dio_oracle.lisp's rule applies: an oracle that shares an
 * implementation with the thing it checks has stopped being an oracle.  It
 * still works from here — it calls %pqa_periods, which stays in the library.
 *
 * WHY A DIFFERENTIAL GATE AND NOT PINNED EXPECTATIONS.  The Lisp prototype's
 * first version negated Q and R for the second expansion — walk start AND test
 * parameters — where only the starting point should be negated.  It returned 2
 * seeds where the truth is 4: no error, correct shape, plausible values, first
 * element identical.  Pinned expectations over a handful of inputs would not
 * have caught it; diffing against this implementation did. */
%form_norm1_seeds_oracle(a, b, c, np, T, D) := block(
  [prm, P, Q, R, rows, row, out, Y, kk, sgn, expansion, u],
  prm : %form_norm1_params(a, b, c, np, T),
  P : prm[1],  Q : prm[2],  R : prm[3],
  if R = 0 then error("%form_norm1_seeds_oracle: R = a·n' = 0"),
  if not integerp(P) then error("%form_norm1_seeds_oracle: P is not an integer"),
  if Q^2 - 4*P*R # D then error("%form_norm1_seeds_oracle: Q²−4PR /= D"),
  out : [],
  for expansion in [[Q, 2*R], [-Q, -2*R]] do (
    rows : %pqa_periods(expansion[1], expansion[2], D, 2),
    for row in rows do (
      Y : row[6],
      for sgn in [1, -1] do (
        u : sgn*row[5],
        if integerp((u - Q*Y)/(2*R)) then (
          kk : (u - Q*Y)/(2*R),
          if P*Y^2 + Q*Y*kk + R*kk^2 = 1 then
            out : endcons([T*Y - np*kk, Y], out))))),
  out : append(out, map(lambda([p], [-p[1], -p[2]]), out)),
  block([uniq, p], uniq : [],
    for p in out do if not member(p, uniq) then uniq : endcons(p, uniq),
    uniq))$

test_seed_search_differential() := block(
  [loaded, ntup, bad, first_bad, t, got, want],
  print("--- item 37: seed search vs the retired Maxima oracle ---"),

  /* errcatch, not a bare load: a missing corpus must fail ONE assertion, not
     kill the run before the Results line (TODO item 22's lesson). */
  loaded : errcatch(load("test_seed_tuples.mac")),
  if loaded = [] then (
    check_bool("item37: test_seed_tuples.mac loads", false),
    return(false)),
  check_bool("item37: test_seed_tuples.mac loads", true),

  ntup : length(%seed_tuples),
  check_bool("item37: corpus has at least 200 tuples", ntup >= 200),

  bad : 0,  first_bad : false,
  for t in %seed_tuples do (
    got  : %form_norm1_seeds(t[1], t[2], t[3], t[4], t[5], t[6]),
    want : %form_norm1_seeds_oracle(t[1], t[2], t[3], t[4], t[5], t[6]),
    /* FULL LIST equality, order included.  Order is contract: it feeds
       %solve_hyperbolic_legendre's canonicalise-and-dedup, which item 28
       measured removes about half the points.  Comparing as sets would hide
       exactly the reordering that breaks downstream. */
    if got # want then (
      bad : bad + 1,
      if first_bad = false then first_bad : [t, got, want])),

  check("item37: every tuple agrees with the oracle", bad, 0),
  if bad > 0 then (
    print("    first disagreement, tuple ", first_bad[1]),
    print("      lisp:   ", first_bad[2]),
    print("      oracle: ", first_bad[3])),
  print("    ", ntup, " tuples compared"),
  print("")
)$
```

- [ ] **Step 5: Register the test in the runner**

In `run_all_tests`, add `test_seed_search_differential(),` immediately **before** the `test_compile_core_item36()` line. It must come before it, because `test_compile_core_item36` compiles the core and everything after it would be testing the compiled build.

- [ ] **Step 6: Run the full suite**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -3`
Expected: `Results:  911  passed,  0  failed` — three new assertions (corpus loads, corpus size, every tuple agrees). If the count differs from 911, reconcile before continuing.

- [ ] **Step 7: Commit**

```bash
git add test_seed_tuples.mac test_diophantine_solver.mac scratch/harvest_seed_tuples.mac
git commit -m "test: harvest a real tuple corpus and stand up the item 37 differential gate

The arguments to %form_norm1_seeds are constrained -- P integral,
Q^2-4PR = D -- so random tuples are useless and the corpus is harvested from
real solves: test_hyperbolic_sweep's pinned 576 equations plus the pinned
125-equation corpus.

The oracle is the library's own implementation, copied verbatim, so this is
trivially green today.  That is the point: the harness and corpus land first,
the corpus is proved to discriminate next, and only then does the Lisp land.

Suite: 911 passed, 0 failed."
```

---

### Task 6: Prove the corpus catches the known bug

**Files:**
- Modify: `test_diophantine_solver.mac` (temporary mutation, reverted within this task)
- Test: the full suite, expected to **fail**, then to pass again

**Interfaces:**
- Consumes: `test_seed_search_differential()` and `%form_norm1_seeds_oracle` from Task 5
- Produces: evidence recorded in the commit message; possibly a widened `test_seed_tuples.mac`

A corpus that does not catch the one bug we know about is decoration, not a gate. The bug to reproduce is the prototype's: negating `Q` and `R` in the **test parameters** for the second expansion, where only the walk's starting point should be negated. It returned 2 seeds where the truth is 4.

- [ ] **Step 1: Mutate the oracle to reproduce the prototype bug**

In `%form_norm1_seeds_oracle`, replace the expansion loop body so the seed test uses the expansion's negated parameters instead of the originals:

```maxima
  for expansion in [[Q, 2*R], [-Q, -2*R]] do block([Qe, Re],
    Qe : expansion[1],  Re : expansion[2]/2,   /* MUTATION: bug reproduction */
    rows : %pqa_periods(expansion[1], expansion[2], D, 2),
    for row in rows do (
      Y : row[6],
      for sgn in [1, -1] do (
        u : sgn*row[5],
        if integerp((u - Qe*Y)/(2*Re)) then (
          kk : (u - Qe*Y)/(2*Re),
          if P*Y^2 + Qe*Y*kk + Re*kk^2 = 1 then
            out : endcons([T*Y - np*kk, Y], out))))),
```

For the first expansion `Qe = Q` and `Re = R`, so it is unchanged; for the second, both are negated — which is exactly the prototype's error.

- [ ] **Step 2: Run the suite and require it to FAIL**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -20`
Expected: `FAIL:  item37: every tuple agrees with the oracle`, a printed first disagreement showing the Lisp side with **more** seeds than the mutated oracle, and a non-zero failed count.

**If it passes, the corpus is inadequate.** Do not proceed. Widen `scratch/harvest_seed_tuples.mac` with a larger coefficient grid (`aa, bb, cc0` over `[-5..5]`, translations extended), re-run the harvest, regenerate `test_seed_tuples.mac`, and repeat this step until it fails.

- [ ] **Step 3: Record how many tuples the mutation moved**

Add a temporary `print("    mutation moved ", bad, " of ", ntup, " tuples")$` reading, or read `bad` from the failure output. Note the number — it goes in the commit message as the corpus's discriminating power.

- [ ] **Step 4: Revert the mutation**

Restore `%form_norm1_seeds_oracle`'s loop to the Task 5 form, using `Q` and `R` in the seed test. Confirm with `git diff test_diophantine_solver.mac` that the only remaining change is any corpus widening from Step 2.

- [ ] **Step 5: Run the suite and require it to pass again**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -3`
Expected: `Results:  911  passed,  0  failed` (higher if the corpus was widened and the count of assertions is unchanged — the tuple count is not itself an assertion).

- [ ] **Step 6: Commit**

```bash
git add -A
git commit -m "test: prove the item 37 corpus catches the prototype's known bug

Mutated the oracle to reproduce it -- negating Q and R in the seed TEST
parameters for the second expansion, not only the walk's starting point --
and confirmed test_seed_search_differential goes red on <N> of <M> tuples.
Reverted; suite green again.

The bug being guarded against produced 2 seeds where the truth is 4: no error,
correct shape, plausible values, first element identical.  A gate that cannot
detect it is decoration."
```

---

### Task 7: Land the fused Lisp seed search

**Files:**
- Create: `dio_hyperbolic_seed_search.lisp`
- Modify: `diophantine_solver.mac` — add the sibling load after the `dio_elliptic.lisp` one; delete `%form_norm1_seeds` (definition at `:2092-2127` plus its header comment from `:2037`); drop `'%form_norm1_seeds` from `%diophantine_core_functions` at `:4425`
- Modify: `diophantine_solver.asd` — add the `(:file "dio_hyperbolic_seed_search")` component
- Test: the full suite

**Interfaces:**
- Consumes: `%dio_load_sibling(fname, witness)` from Task 2; `%form_norm1_seeds_oracle` and `test_seed_search_differential()` from Task 5
- Produces: `$%form_norm1_seeds` in the `:maxima` Lisp package — same name, same signature `(a, b, c, np, T, D)`, same return as the Maxima version it replaces, so the three call sites at `:2673`, `:2679`, `:2687` are untouched

**The Maxima definition must be deleted, not merely bypassed.** It sits at `:2092`, which is evaluated *after* the sibling load near `:145`, so leaving it in place would silently shadow the Lisp function and this whole task would be a no-op that still passes its tests.

- [ ] **Step 1: Write the failing test**

No new test is needed — Task 5's `test_seed_search_differential()` becomes the gate the moment the two implementations differ. Confirm the starting state:

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | grep -E "item37|Results"`
Expected: the item37 assertions pass (the library function is still the Maxima one, identical to the oracle).

- [ ] **Step 2: Write `dio_hyperbolic_seed_search.lisp`**

```lisp
;;; The norm-1 seed search for the hyperbolic path, with the PQa walk fused in.
;;; TODO item 37; full design and measurements in docs/lisp-fused-seed-search.md.
;;;
;;; WHY LISP, AND WHY FUSED.  After compile_diophantine_core() (item 36) the
;;; hyperbolic path is 4.8x faster and what remains is almost entirely this one
;;; loop.  Translating %pqa_periods alone was measured at 117x over interpreted
;;; and 18x over Maxima-compiled IN ISOLATION, and yet bought only 2.70 -> 1.50 s
;;; in situ, because %form_norm1_seeds then became 83% of the solve.  The
;;; remaining 2.3x is NOT the language: %pqa_periods materialised 415,616 rows
;;; as Maxima lists which this function walked once and kept 2,544 of.  Fusing
;;; deletes that interface rather than speeding it up.  Measured on
;;; x^2-1621y^2-39729690000: 12.9 s interpreted, 2.70 s with item 36, 0.654 s
;;; here (0.978 s with no compile() at all).
;;;
;;; %pqa_periods STAYS in Maxima.  It is not dead: %pell_classes calls it and
;;; indexes into the materialised rows, and the suite has 9 assertions on it.
;;;
;;; FOOTGUN.  Redefining a function after compile() breaks it SILENTLY --
;;; swapping %pqa_periods for a Lisp version after compile_diophantine_core()
;;; made the solve return a wrong answer in 0.02 s.  This file is loaded from
;;; the library's source, before any compile, which is the only safe order.
;;; For the same reason '%form_norm1_seeds is NOT in %diophantine_core_functions.
;;;
;;; CONTRACT, every clause load-bearing:
;;;
;;;   1. Two expansions, [Q, 2R] and [-Q, -2R].
;;;   2. ONLY THE WALK'S STARTING POINT IS NEGATED.  P, Q, R in the seed test
;;;      stay the original %form_norm1_params values in BOTH expansions.  The
;;;      prototype got this wrong -- negating the test parameters too -- and
;;;      returned 2 seeds where the truth is 4: no error, correct shape,
;;;      plausible values, first element identical.  NORM1-SEEDS-WALK's
;;;      signature separates the two roles so it cannot recur silently, and
;;;      test_seed_search_differential is the gate.
;;;   3. SIGN CLOSURE: both signs of u = +/-G are tested at every row.  Y is
;;;      always a continued-fraction denominator B_i, so Y >= 0 and the walk can
;;;      emit only one member of each +/- pair; but a(-X)^2+b(-X)(-Y)+c(-Y)^2 =
;;;      aX^2+bXY+cY^2, and the caller's affine lift x = (X+alpha)/sc is NOT
;;;      sign-symmetric -- the surviving member can fail the integrality gate
;;;      while its negation passes.  (a=1,b=-3,c=-3,n'=-21,T=12,D=21: every
;;;      emitted seed fails the lift while [3,-5], [-18,-5], [87,-110],
;;;      [-417,-110] all lift to genuine solutions.)
;;;   4. THE NEGATION APPEND IS ALSO HALF OF TODO ITEM 9'S FIX -- do not delete
;;;      it as redundant now that %form_coset_closure exists.  The lift gate is
;;;      invariant under <Pm>, of index 2k in <+/-M0>; the closure's j-walk
;;;      covers the k POWER cosets and this append covers the SIGNS.  Measured
;;;      with the closure in place and this append removed: 66 of 464 sweep
;;;      tuples change class count, 37 of them with k > 1.
;;;   5. Negation closure THEN dedup, first-seen order preserved.  Order is
;;;      contract: it reaches %solve_hyperbolic_legendre's canonicalise-and-dedup,
;;;      and item 28 measured that dedup removes about half the points.
;;;   6. Period detection is seen[P,Q] and target = nper * period_index -- the
;;;      first repeat INDEX, not the period length.  The preperiod is included.
;;;   7. %pqa_a's asymmetric floor: floor((P+a0)/Q) for Q > 0 but
;;;      floor((P+a0+1)/Q) for Q < 0.  Lisp's two-argument FLOOR already floors
;;;      toward negative infinity for negative divisors, so this transcribes
;;;      directly.
;;;
;;; WHY ONLY ONE OF %pqa_periods' FOUR ARGUMENT CHECKS IS REPEATED HERE.
;;; Fusing inlines the walk, so those checks no longer run on this path.  Three
;;; of the four are IMPLIED by the checks below rather than dropped:
;;;   - R /= 0 (checked) => Q0 = +/-2R /= 0, which is the Q0 /= 0 precondition.
;;;   - Q^2-4PR = D (checked) => Q^2 - D = 2P*(2R) = 0 (mod 2R), which is the
;;;     P0^2 = D (mod Q0) precondition, for both expansions since the second
;;;     negates both.
;;;   - nper >= 1 is not an argument here; the walk hard-codes nper = 2.
;;; D > 0 non-square is genuinely independent and IS checked.  It is checked
;;; LAST so that inputs which trip an earlier invariant keep the more
;;; actionable diagnostic -- (0,3,1,5,1,9) is both R = 0 and D square, and
;;; "use another rung of the T-reduction ladder" is the useful thing to say.

(in-package :maxima)

(defun norm1-seeds-walk (pp qq rr dd tt np out nper p0 q0)
  "Walk PQa from (P0, Q0), testing each convergent against the form (PP,QQ,RR).
P0/Q0 are the expansion's STARTING POINT -- the second expansion negates them --
while PP/QQ/RR stay the ORIGINAL %form_norm1_params values in both.  Keeping
those two roles in separate parameters is contract clause 2 above; collapsing
them is the bug that returned 2 seeds where the truth is 4.
Accumulates onto OUT (reversed) and returns it."
  (declare (optimize (speed 3) (safety 1)))
  (let* ((a0 (isqrt dd))
         (p p0) (q q0)
         (g2 (- p0)) (g1 q0)
         (b2 1) (b1 0)
         (i 0) (period-index nil) (target nil)
         (twor (* 2 rr))
         (seen (make-hash-table :test #'equal)))
    (loop
      (let ((key (cons p q)))
        (if (gethash key seen)
            (when (null period-index)
              (setf period-index i target (* nper i)))
            (setf (gethash key seen) t)))
      (when (and target (>= i target)) (return))
      (let* ((a (if (> q 0) (floor (+ p a0) q) (floor (+ p a0 1) q)))
             (g (+ (* a g1) g2))
             (b (+ (* a b1) b2))
             (pn (- (* a q) p)))
        ;; the seed test, inlined: both signs of u = +/- G (contract clause 3)
        (dolist (u (list g (- g)))
          (multiple-value-bind (kk rem) (floor (- u (* qq b)) twor)
            (when (and (zerop rem)
                       (= 1 (+ (* pp b b) (* qq b kk) (* rr kk kk))))
              (push (list '(mlist simp) (- (* tt b) (* np kk)) b) out))))
        (setf p pn
              q (/ (- dd (* pn pn)) q)
              g2 g1 g1 g b2 b1 b1 b
              i (1+ i))))
    out))

(defun $%form_norm1_seeds (a b c np tt d)
  (unless (every #'integerp (list a b c np tt d))
    (merror "%form_norm1_seeds: all six arguments must be integers; got a=~M b=~M c=~M n'=~M T=~M D=~M"
            a b c np tt d))
  (let* ((pp (/ (+ (* a tt tt) (* b tt) c) np))
         (qq (- (+ (* 2 a tt) b)))
         (rr (* a np))
         (out nil))
    (when (zerop rr)
      (merror "%form_norm1_seeds: R = a*n' = 0, the norm-1 form has collapsed; the caller must use the dual or unimodular rung of the T-reduction ladder. a=~M n'=~M"
              a np))
    (unless (integerp pp)
      (merror "%form_norm1_seeds: P = (aT^2+bT+c)/n' is not an integer (P=~M); T=~M is not a root mod ~M -- %form_class_roots is wrong"
              pp tt np))
    (unless (= d (- (* qq qq) (* 4 pp rr)))
      (merror "%form_norm1_seeds: Q^2-4PR = ~M but D = ~M" (- (* qq qq) (* 4 pp rr)) d))
    ;; Checked last, so the diagnostics above win when both apply.
    (when (or (<= d 0) (let ((s (isqrt d))) (= (* s s) d)))
      (merror "%form_norm1_seeds: D must be a positive non-square, got ~M" d))
    (setf out (norm1-seeds-walk pp qq rr d tt np out 2 qq (* 2 rr)))
    (setf out (norm1-seeds-walk pp qq rr d tt np out 2 (- qq) (- (* 2 rr))))
    ;; negation closure, then dedup preserving first-seen order (clauses 4, 5)
    (let* ((raw (nreverse out))
           (all (append raw (mapcar (lambda (pt)
                                      (list '(mlist simp)
                                            (- (second pt)) (- (third pt))))
                                    raw)))
           (seen (make-hash-table :test #'equal))
           (uniq nil))
      (dolist (pt all)
        (let ((key (cons (second pt) (third pt))))
          (unless (gethash key seen)
            (setf (gethash key seen) t)
            (push pt uniq))))
      (cons '(mlist simp) (nreverse uniq)))))
```

- [ ] **Step 3: Load the new sibling from the library**

In `diophantine_solver.mac`, immediately after the `%dio_load_sibling("dio_elliptic.lisp", ?$%elliptic_scan)$` line from Task 2, add:

```maxima
/* The norm-1 seed search, hand-written Lisp with the PQa walk fused in (TODO
 * item 37).  Replaces the Maxima %form_norm1_seeds that used to live in
 * Section J — 2.70 s -> 0.654 s on x²−1621y²−39729690000.  The Maxima version
 * is retained in the test suite as %form_norm1_seeds_oracle and the two are
 * diffed over a harvested tuple corpus on every run; see that function's
 * header for why the gate must be differential and not pinned. */
%dio_load_sibling("dio_hyperbolic_seed_search.lisp", ?$%form_norm1_seeds)$
```

- [ ] **Step 4: Delete the Maxima implementation**

Delete `diophantine_solver.mac` lines `2037-2127` — the `/* Integer points [X,Y] with a·X² + b·X·Y + c·Y² = n' ... */` header comment through the closing `)$` of `%form_norm1_seeds`.

Leave `%form_norm1_seeds_definite` (around `:1082`) **alone** — it is the elliptic counterpart, a different function, and stays in Maxima.

Verify the deletion is complete and nothing else went with it:

```bash
grep -n '%form_norm1_seeds' diophantine_solver.mac
```
Expected: only the `%dio_load_sibling` line from Step 3, the three call sites at roughly `:2673/:2679/:2687` (line numbers now shifted down by ~91), the `%form_norm1_seeds_definite` mentions, and prose references in other functions' headers.

- [ ] **Step 5: Drop it from the compile list**

In `%diophantine_core_functions`, remove `'%form_norm1_seeds` from the second entry, leaving `'%form_norm1_params`:

```maxima
%diophantine_core_functions : [
  '%pqa_a, '%pqa, '%pqa_periods,
  '%form_norm1_params,
  ...
```

If this is missed, `compile_diophantine_core()` raises `not defined as Maxima functions: [%form_norm1_seeds]` — a Lisp `$`-function is not in `functions`. That guard firing here is the guard working, but fix the list rather than the guard.

- [ ] **Step 6: Add the component to the `.asd`**

```lisp
  :components ((:file "dio_elliptic")
               (:file "dio_hyperbolic_seed_search")
               (:maxima-file "diophantine_solver")))
```

- [ ] **Step 7: Run the full suite**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -3`
Expected: `Results:  911  passed,  0  failed` (or the Task 6 count).

The load-bearing assertions inside that run:
- `item37: every tuple agrees with the oracle` — now a real comparison of two independent implementations.
- The four pre-existing direct call sites, which transfer unchanged: `test_diophantine_solver.mac:978` and `:997` pin returned seed lists, and `:1006` / `:1010` are `errcatch` assertions that the function **raises** on `(0, 3, 1, 5, 1, 9)` and `(5, -13, 1, 287719, 28505, 148)`. Those two gate the restored argument checks for free.
- `test_compile_core_item36` — proves the shortened core list still compiles.

- [ ] **Step 8: Verify the ASDF route still loads with the new component**

```bash
cd /tmp && maxima --very-quiet --batch-string=':lisp (require :asdf)
:lisp (progn (push #p"/tmp/asdf-spike/maxima-asdf/" (symbol-value (find-symbol "*CENTRAL-REGISTRY*" :asdf))) (push #p"/home/serge/src/diophantine/" (symbol-value (find-symbol "*CENTRAL-REGISTRY*" :asdf))) t)
:lisp (funcall (intern "OOS" :asdf) (intern "LOAD-SOURCE-OP" :asdf) "diophantine_solver")
print(solve_diophantine(x^2-3*y^2-1))$' 2>&1 | tail -5
```
Expected: the hyperbolic recurrence-plus-seeds result, from `/tmp`.

- [ ] **Step 9: Commit**

```bash
git add dio_hyperbolic_seed_search.lisp diophantine_solver.mac diophantine_solver.asd
git commit -m "perf: fused Lisp norm-1 seed search -- TODO item 37

The PQa walk is inlined into %form_norm1_seeds, so the 415,616 intermediate
rows are never materialised as Maxima lists.  The Maxima implementation moves
to the suite as %form_norm1_seeds_oracle and the two are diffed over the
harvested tuple corpus on every run.

%pqa_periods stays in Maxima -- %pell_classes indexes into its materialised
rows and the suite has 9 assertions on it.

'%form_norm1_seeds leaves %diophantine_core_functions: a Lisp \$-function is
not in functions, and redefining after compile() breaks silently.

Suite: 911 passed, 0 failed."
```

---

### Task 8: Measure, and close items 31, 33 and 37

**Files:**
- Modify: `README.md` (Performance section), `docs/TODO.md` (items 31, 33, 37), `docs/lisp-fused-seed-search.md` (status line)
- Test: the timing runs below, plus a final full suite

**Interfaces:**
- Consumes: everything from Tasks 1–7
- Produces: nothing code-facing

- [ ] **Step 1: Measure the landed speedup**

```bash
maxima --very-quiet --batch-string='load("diophantine_solver.mac")$
t0:elapsed_real_time()$ r:solve_diophantine(x^2-1621*y^2-39729690000)$ print("no compile:", elapsed_real_time()-t0)$
compile_diophantine_core()$
t0:elapsed_real_time()$ r:solve_diophantine(x^2-1621*y^2-39729690000)$ print("compiled:", elapsed_real_time()-t0)$' 2>&1 | grep -E "no compile|compiled"
```

Expected, against the 12.74 s / 2.63 s baselines measured before this work: roughly **0.98 s uncompiled** and **0.65 s compiled**. Record the actual numbers — they go in the docs, not the predicted ones.

- [ ] **Step 2: Measure the second equation and the suite**

```bash
maxima --very-quiet --batch-string='load("diophantine_solver.mac")$ compile_diophantine_core()$ t0:elapsed_real_time()$ r:solve_diophantine(x^2-1621*y^2-900900)$ print("900900:", elapsed_real_time()-t0)$' 2>&1 | grep 900900
time maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -3
```

Expected: `x^2-1621*y^2-900900` around 0.09 s against its 1.76 s interpreted baseline, and the suite green. Record the suite's new wall time — item 35 tracks it.

- [ ] **Step 3: Update the README Performance section**

Replace the item-36-era numbers with the measured ladder: interpreted baseline, `compile_diophantine_core()` alone, and the current build. State that the seed search is now native regardless of `compile_diophantine_core()`, so the opt-in compile buys less on the hyperbolic path than it used to and still earns its keep elsewhere.

- [ ] **Step 4: Close the TODO items**

- **Item 31** → `RESOLVED`, recording that `display2d : false$` was also what made the file untranslatable, so it was not merely a hygiene fix.
- **Item 33** → `RESOLVED`, recording the four measured corrections: plain ASDF suffices (no Quicklisp); `load-op`/`compile-op` refused with the three failure modes; `is(x='x)` is true when *unbound*, so the item read the predecessor's guard backwards; `hyperbolic_examples.mac` is a live corpus, not scratch. Note that the `load_pathname` workaround it described is now `%dio_load_sibling` with a witness check.
- **Item 37** → `RESOLVED`, with the measured ladder from Step 1, the decision that only the fused prototype landed and `%pqa_periods` stayed Maxima, and the mutation evidence from Task 6.
- **Item 32** gains one line: maxima-asdf ships an `info-index` ASDF component that copies a `<system>.info` alongside the compiled output — the lead for its open `.info`/`describe` question, found while resolving item 33 and not pursued.

- [ ] **Step 5: Update `docs/lisp-fused-seed-search.md`'s status line**

Change `Status: prototyped and measured 2026-08-08, not landed.` to record that the fused version landed as `dio_hyperbolic_seed_search.lisp`, with the date and the measured in-tree numbers. Keep both prototypes in the document — the standalone one is the record of why the boundary was drawn where it was.

- [ ] **Step 6: Final full suite**

Run: `maxima --very-quiet -b test_diophantine_solver.mac 2>&1 | tail -3`
Expected: `Results:  911  passed,  0  failed`

- [ ] **Step 7: Commit**

```bash
git add README.md docs/TODO.md docs/lisp-fused-seed-search.md
git commit -m "docs: close TODO items 31, 33 and 37 with the measured numbers

x^2-1621y^2-39729690000: 12.74 s interpreted before this work, <N> s now
without compile_diophantine_core() and <M> s with it.

Item 33's four corrections are recorded: plain ASDF suffices, the ASDF compile
path is refused for three measured reasons, is(x='x) is true when UNBOUND so
the predecessor's guard was read backwards, and hyperbolic_examples.mac is a
live corpus rather than scratch.

Item 32 gains the lead found on the way: maxima-asdf's info-index component
is the answer to its open .info/describe question."
```

---

## Self-Review

**Spec coverage.** Every section of the spec maps to a task: repo layout → 1; sibling loader → 2; `display2d` → 3; `.asd` and README install → 4; harvest, oracle retirement, differential gate → 5; mutation validation → 6; `dio_hyperbolic_seed_search.lisp`, argument checks, core-list removal → 7; timings and item closure → 8. The spec's "out of scope" list (items 32, 34, 30, installing Quicklisp) is honoured — item 32 gets a one-line lead in Task 8, not an implementation.

**Deviation from the spec, deliberate:** the spec shows the final `.asd` carrying `dio_hyperbolic_seed_search` with a "part 2" comment. Task 4 ships it with `dio_elliptic` only and Task 7 adds the line, so the repo never contains an `.asd` naming a file that does not exist.

**Type consistency.** `%form_norm1_seeds(a, b, c, np, T, D)` keeps its exact name, arity and return shape across Tasks 5–7; the oracle is `%form_norm1_seeds_oracle` with the identical signature; `%dio_load_sibling(fname, witness)` is defined in Task 2 and called in Tasks 2 and 7 with the same argument order. The Lisp entry point is `$%form_norm1_seeds`, which is what `?$%form_norm1_seeds` witnesses.

**Assertion arithmetic.** Task 5 adds exactly three assertions (corpus loads, corpus size ≥ 200, tuples agree), so 908 → 911, and 911 is the expected count for Tasks 5 through 8.
