# Handover: Clean Solution Output + Verbosity Control

> **Created:** 2026-07-24
> **Stage:** Design (spec) complete and committed; **awaiting user review of the
> 4 open sub-choices**, then plan → implement → verify.
> **Branch:** work lives on `master`; implementation should happen in an
> isolated worktree (see "Workflow").

---

## What we're doing

Make `solve_diophantine` produce a **clean, directly usable** description of the
solution set by default, keep the detailed internal struct available on demand,
and stop printing unless explicitly asked.

Three changes:
1. **Silent by default** — a global `diophantine_verbose` (default `false`) gates
   all trace prints.
2. **Clean default return** — `solve_diophantine(eqn)` returns the clean form;
   `solve_diophantine(eqn, true)` returns today's full struct.
3. **Public transformer** — `solution_set(result)` converts the detailed struct
   into the clean form (also what the wrapper calls internally).

**The authoritative design is the spec — read it first:**
`docs/superpowers/specs/2026-07-24-solver-output-and-verbosity-design.md`
(commit `61dc28a`). This handover summarizes; the spec governs.

### Clean output shapes (from the spec)
- No solutions → `[]`
- Finite → `[[x=a,y=b], ...]` (integer RHS)
- Infinite parametric (linear/parabolic) → `[[x=f(t),y=g(t)], ...]` with free
  integer parameter `t` (and `s` for the whole-plane case)
- Infinite recurrence (hyperbolic) → `[recurrence=[x[n+1]=..., y[n+1]=...],
  seeds=[[x=a,y=b], ...]]` — **one shared recurrence + a list of seeds**, `n∈ℤ`

---

## What is already done

- **Whole solver is feature-complete** (Sections A–K), 212/212 tests pass on
  `master`. Public API: `solve_diophantine(eqn)`, `classify_form(eqn)`,
  `test_solubility(eqn)`, plus `print_solutions(result)`.
- **Equation-form input** already landed (`cbfed72`): the public functions
  accept `A = B` via `%normalize_eqn` (rewrites to `A - B`). Do **not** redo this.
- **Design brainstorming done.** Key conclusion, verified three independent ways
  (JETIR §5.1/§7, Alpertron §6.2/§6.4, and empirically against our own solver):
  a hyperbolic equation has **exactly one** recurrence (matrix + shift), shared
  by all classes; the multiplicity is entirely in the **seeds**. What looks like
  "multiple recurrences" in Alpertron is (a) the same matrix repeated per class,
  (b) forward+inverse shown as two relations, or (c) the `u²` second-automorph
  fallback splitting each class into more *seeds* (still one matrix).
- **Spec written and committed** (`61dc28a`).

### User decisions already locked
- Verbosity via a **global flag** `diophantine_verbose` (not a per-call arg).
- Infinite sets: **parametric closed-form** for linear/parabolic, **recurrence**
  for Pell/hyperbolic.
- Hyperbolic packaging: **shared recurrence + seed list** (not recurrence-per-seed).

---

## Next steps (in order)

1. **Confirm the 4 open sub-choices** with the user (spec's "Open sub-choices for
   review" section). Each has a recommendation:
   - Backward direction: document `n∈ℤ` only *(rec.)* vs. also emit explicit inverse.
   - `details` arg: positional boolean `true` *(rec.)* vs. also `details=true` keyword.
   - Zero shift: omit `+K/+L` when `K=L=0` *(rec.)* vs. always show.
   - Transformer name: `solution_set` *(rec.)* vs. alternative.
2. **Write the implementation plan** — invoke `superpowers:writing-plans` against
   the spec. Task-decompose (roughly): (a) `diophantine_verbose` flag + gate all
   prints + rename body to `%solve_diophantine_full`; (b) `solution_set` for
   finite/empty; (c) parametric (linear/parabolic) formatting; (d) recurrence
   (hyperbolic) formatting; (e) `solve_diophantine(eqn,[opt])` wrapper +
   `print_solutions` accepting both; (f) migrate existing struct-asserting tests
   to `details=true` and add clean-output tests incl. the anchor case.
3. **Implement** — `superpowers:subagent-driven-development` (same-session,
   fresh subagent per task, task review after each, whole-branch review at end).
   Subagents follow `superpowers:test-driven-development`.
4. **Verify** — `superpowers:verification-before-completion`; run the full suite:
   `maxima --batch-standard-input < test_diophantine_solver.mac 2>&1 | tail`.
5. **Finish** — `superpowers:finishing-a-development-branch` (merge to `master`).

---

## Impact / gotchas the plan must handle

- **Changing the default return BREAKS existing tests.** `test_solve_diophantine`
  and `test_full_integration` call `solve_diophantine(eqn)` and assert on struct
  fields (`assoc(type,...)`, `assoc(solution_count,...)`, ...). Under the new
  clean default these must switch to `solve_diophantine(eqn, true)` (keep the
  struct checks) and gain new checks for the clean output.
- **Result struct nesting:** for hyperbolic, the classes live at
  `assoc(classes, assoc(solution_data, result))`, not at top level. `infinite_p`
  IS top-level. `solution_set` reads `solution_data` for the recurrence form.
- **Per-branch payload keys** `solution_set` must handle: elliptic/xy-only/
  hyperbolic-finite → `solutions` (list of `[x,y]`); linear → `solution_form`
  (`[all|fixed_v1|fixed_v2|parametric, ...]` from `_solve_linear`); parabolic →
  `solution_form` (list of `[param,[cx0,cx1,cx2],[cy0,cy1,cy2]]` or `[all]`
  branches); hyperbolic-infinite → `solution_data` with `classes`.
- **Parameter/index symbols:** parametric uses `t`/`s`; recurrence index is `n`
  with subscripted real var names `x[n]`, `y[n]`. Guard against a variable
  literally named `t`/`s`/`n` (fall back to `t1`/`gensym`).
- **Maxima specifics (already established in this codebase):** use `mod`, never
  `rem` (rem errors here); access assoc-lists with `assoc(key, list)`, never
  `list[key]`; `power_mod` exists; equations are `op(eqn) = "="`, split with
  `lhs`/`rhs`.

---

## The anchor test case (must be in the suite)

`-3*x^2 + x*y + y^2 + 2*x - y + 1 = 0` (hyperbolic, Δ=13, infinite):
- Exactly **6** classes, all sharing **one** recurrence:
  - matrix `[[608761,-467280],[-1401840,1076041]]`, shift `[-90360,208080]`
  - seeds: `(1,0) (-3,-4) (-3,8) (37,-84) (-399,920) (4357,-10032)`
- Assert (via `details=true`): 6 classes, 1 distinct matrix, 1 distinct shift
  (regression guard for the "single shared recurrence" property).
- Assert (clean output): `recurrence=` + those 6 `seeds=`.
- Assert correctness: each seed and its forward image satisfy `F(x,y)=0`, where
  `F(x,y) = -3x^2 + x*y + y^2 + 2x - y + 1`.

Reproduce/inspect with a script like the ones used during design (load the
`.mac`, call `solve_diophantine(eqn)`, walk `assoc(solution_data,...)`/`classes`).

---

## Relevant skills

- `superpowers:writing-plans` — turn the spec into the task plan (next step).
- `superpowers:subagent-driven-development` — execute the plan same-session.
- `superpowers:test-driven-development` — subagents write tests first.
- `superpowers:using-git-worktrees` — isolate the work (native `EnterWorktree`
  tool preferred over raw `git worktree`).
- `superpowers:requesting-code-review` — whole-branch review at the end.
- `superpowers:verification-before-completion` — evidence before "done".
- `superpowers:finishing-a-development-branch` — merge/cleanup.
- (`superpowers:brainstorming` already used to produce the spec — no need to redo.)

## Workflow notes

- Do the implementation in a worktree off `master` (prior work used the native
  `EnterWorktree` tool → `.claude/worktrees/<name>`; baseline tests must pass
  before starting).
- The SDD progress ledger lives at `.superpowers/sdd/progress.md` (tracked);
  task briefs/reports/diffs under `.superpowers/sdd/` are gitignored scratch.
- Commits: no `Co-Authored-By` trailers (repo/user convention).

## Reference documents

- **Spec (authoritative):**
  `docs/superpowers/specs/2026-07-24-solver-output-and-verbosity-design.md`
- **Seeds/recurrence theory:** `docs/pell-algorithms-jetir2202033.md` (§5.1
  recurrence form; §7 LMM = one seed per class + the unit)
- **Alpertron methods:** `docs/alpertron-methods.md` (§6.2 homogeneous
  recurrence/automorph; §6.4 general recurrence + shift + second-automorph)
- **Main project handover:** `HANDOVER.md` (whole-solver status, deferred items,
  Maxima capability notes)
- **Code:** `diophantine_solver.mac` (public fns near lines: `classify_form`
  ~189, `test_solubility` ~250, `solve_diophantine` ~1131, `%solve_hyperbolic`
  ~1013, `_solve_linear` ~270, `%solve_parabolic`/branches ~600–720,
  `print_solutions` ~1310); tests `test_diophantine_solver.mac`
  (`run_all_tests` near end; `test_solve_diophantine`, `test_full_integration`,
  `test_equation_input`).
