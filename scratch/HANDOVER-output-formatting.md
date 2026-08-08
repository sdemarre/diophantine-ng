# Handover: Clean Solution Output + Verbosity Control — ✅ COMPLETE

> **Created:** 2026-07-24
> **Status:** **DONE.** Designed, planned, implemented (6 tasks, TDD +
> subagent review per task + whole-branch review), and **merged to `master`**
> (fast-forward, HEAD `8e7372f`). Suite **248/248** green.
> **Worktree:** `clean-output` worktree used during implementation, now removed;
> branch merged and deleted.

---

## What shipped

`solve_diophantine` now produces a **clean, directly usable** description of the
solution set by default, keeps the detailed struct on demand, and prints nothing
unless asked.

1. **Silent by default** — global `diophantine_verbose` (default `false`) gates
   every trace print. `print_solutions` is the explicit pretty-printer and is
   not gated.
2. **Clean default return** — `solve_diophantine(eqn)` returns the clean form;
   `solve_diophantine(eqn, true)` returns the full internal struct (today's
   behavior, unchanged).
3. **Public transformer** — `solution_set(result)` converts the detailed struct
   into the clean form (also what the wrapper calls internally).
4. **`print_solutions`** accepts either the clean output or the detailed struct.

### Clean output shapes (as implemented, per the spec)
- No solutions → `[]`
- Finite → `[[x=a,y=b], ...]` (integer RHS)
- Infinite parametric (linear/parabolic) → `[[x=f(t),y=g(t)], ...]`, free integer
  parameter `t` (and `s` for the whole-plane case)
- Infinite recurrence (hyperbolic) → `[recurrence=[x[n+1]=..., y[n+1]=...],
  seeds=[[x=a,y=b], ...]]` — one shared recurrence + a seed list, `n∈ℤ`,
  zero shift (`K=L=0`) omitted.

### Public API (final)
```
solve_diophantine(eqn)        — clean solution-set form (default)
solve_diophantine(eqn, true)  — full detailed struct
solution_set(result)          — detailed struct -> clean form
classify_form(eqn)            — classification without solving
test_solubility(eqn)          — local solubility test only
print_solutions(result)       — pretty-print either shape
diophantine_verbose           — global trace switch (default false)
```

### Resolved design sub-choices (all took the recommended option)
1. Recurrence: forward-only, document `n∈ℤ` (no explicit inverse emitted).
2. `details` arg: positional boolean only — `solve_diophantine(eqn, true)`.
3. Zero shift: omit `+K/+L` when `K=L=0`.
4. Transformer name: `solution_set`.

---

## Notable things found during implementation

- **`%free_param` latent bug (fixed).** Its `return()` inside a `for` loop only
  exits the loop in Maxima, so it always fell through to `gensym()`. Now uses a
  found-flag; parametric/recurrence output uses the intended `t`/`s`/`n` symbols
  (with collision fallback to `t1`/gensym).
- **Anchor-test dynamic-scope collision (fixed test-side).** A test local named
  `classes` collided — via Maxima's dynamic scoping — with the solver's bare
  `assoc(classes, pell)` key read during the clean re-solve. Renamed the test
  local; production untouched.

## Open follow-up (deferred by user, 2026-07-24)

**Bare-symbol `assoc` key reads in the solver** (`%solve_hyperbolic`,
`%solve_diophantine_full`) are vulnerable to caller/global name collisions via
Maxima dynamic scoping. Pre-existing; out of this plan's output-formatting scope.
Fully documented — site list, repro, and the quote-the-key fix — in
**`docs/bare-symbol-assoc-key-cleanup.md`**.

---

## Reference documents

- **Plan (executed):**
  `docs/superpowers/plans/2026-07-24-solver-output-and-verbosity.md`
- **Spec (authoritative, sub-choices resolved):**
  `docs/superpowers/specs/2026-07-24-solver-output-and-verbosity-design.md`
- **Follow-up:** `docs/bare-symbol-assoc-key-cleanup.md`
- **SDD progress ledger:** `.superpowers/sdd/progress.md` (per-task commits + reviews)
- **Main project handover:** `HANDOVER.md` (whole-solver status, deferred items)
- **Code:** `diophantine_solver.mac` — `solution_set` and `%free_param` near the
  end (before `print_solutions`); `%solve_diophantine_full` (renamed body);
  `solve_diophantine(eqn,[opt])` wrapper. Tests: `test_diophantine_solver.mac`
  (`test_verbosity`, `test_solution_set`, `test_clean_output`, `test_anchor_case`).

## Commit trail (merged to master, fast-forward)
```
8e7372f chore: SDD progress ledger for clean-output plan
60f5dbb docs: follow-up note on bare-symbol assoc-key dynamic-scope hazard
63bb0af fix: rename anchor-test local classes->cls_list (assoc-key collision)
bfeae68 test: clean-output integration + anchor single-shared-recurrence guard
e5b3f59 feat: solve_diophantine clean default + details=true; print_solutions dual-shape
53cb76d fix: use %free_param for recurrence index (restore collision guard)
632d4f6 feat: solution_set hyperbolic recurrence family (shared recurrence + seeds)
5a928bb feat: solution_set parametric families (linear + parabolic)
4cee42d feat: solution_set clean transformer — empty and finite point shapes
8fb683c feat: diophantine_verbose flag + rename solver body to %solve_diophantine_full
ea85158 docs: implementation plan + resolved sub-choices
```
