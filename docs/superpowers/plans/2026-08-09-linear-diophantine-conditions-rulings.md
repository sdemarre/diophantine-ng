# linear_diophantine_conditions — rulings against the plan

**This file overrules the plan.** Where
`2026-08-09-linear-diophantine-conditions.md` and this document disagree, this
document is what was built and why. The plan was written before the module
existed and turned out to be wrong in eleven places; each one below was
measured, not argued, and decided by the plan owner during execution.

The design spec `../specs/2026-08-09-linear-diophantine-conditions-design.md`
was corrected in place for rulings 10 and 11, so it and the code agree. The
plan file was left as written — it is a historical document, and rewriting it
would destroy the record of what was originally intended.

Shipped: 16 commits on `linear-diophantine-conditions`, `257bc2b..9aaf3b4`.
Suite: `maxima --very-quiet -b test_linear_diophantine_conditions.mac` →
129 passed, 0 failed, 0 skipped. The pre-existing gate
`maxima --very-quiet -b test_diophantine_solver.mac` is untouched at 912
passed, 0 failed, ~48s, and gained no dependency on qepcad.

---

## Ruling 1 — `searched` for system 2 is 7, not 5

**Plan:** Task 6's test asserts
`check("system 2 searched exactly the five candidates", assoc('searched, r), 5)`.

**Measured:** `%ldc_walk` increments `searched` at *every* level. `%z1` is
confined to `(1811845, 38048867/21)` — five candidates, 1811846..1811850 — and
of those, `%z1 = 1811847` and `%z1 = 1811849` each admit exactly one integer
`%z2` while the other three admit none. Five nodes at level 1 plus two at
level 2 is 7.

**Governs:** `%ldc_walk` stays exactly as the plan writes it; the expectation
becomes 7, with a comment naming the split.

## Ruling 2 — `%ldc_check_input`'s doubled loops are dead code

**Plan:** Each of the four validation checks is written as a *pair* of loops —
a first loop ending in `return(0)`, then a near-identical loop that captures the
offender — justified by "Maxima's `return` inside a `for` exits only that loop,
so a single pass cannot both detect and report."

**Measured:** The claim about `return` is true; the conclusion drawn from it is
not. `return` inside a `for` breaks only that loop and the enclosing block
*continues to the next statement*, so the first loop of each pair accomplishes
nothing and the second already does the whole job.

**Governs:** One capture loop per check. Check order, the
`['error, reason, detail]` shape, the reason symbols and the final `false` are
unchanged.

## Ruling 3 — `%ldc_clear_denoms` binds the denominator once

**Plan:** `d : lcm(denom(ratsimp(e)))`, then `d` is used only in a `d = 0` test
while the else branch recomputes `denom(ratsimp(e))`.

**Measured:** `lcm` of a single argument is a no-op.

**Governs:** `d : denom(ratsimp(e))` once, multiply by `d`. (The `d = 0` guard
was later removed entirely — `denom` never returns 0. See ruling 9's fix wave.)

## Ruling 4 — `%and` / `%or`, never `and` / `or`; `ev()` is banned

**Plan:** `%ldc_read` returns formulas built with Maxima's `and` / `or`, and
`%ldc_conjuncts` / the top level dispatch on `op(f) = "and"`.

**Measured:** `and` and `or` evaluate their operands through `is`. A
source-level `(d1 # 0) or (d2 >= 0)` collapses to plain `true` before anything
can inspect it, because `is(d1 # 0)` is `true` for an unbound `d1`. The plan's
own Task 2 test could therefore never pass as written — it compared a parsed
formula against an expectation that had already evaluated to `true`.

**Governs:** the module uses `%and` / `%or` from `to_poly_solve` — infix *noun*
operators that stay symbolic. **`ev()` is banned project-wide in this module:
it is an interactive tool, not a programming construct.**

Mechanics, all measured:

- `load(to_poly_solve)$` sits beside `load(stringproc)$` (~1s load).
- `%ldc_read`'s final line is
  `subst("%and", "and", subst("%or", "or", parse_string(%ldc_join(toks))))`.
  The tokenizer is **unchanged** — it still maps `/\`→`and`, `\/`→`or`. The
  conversion must happen *after* the parse: `parse_string` cannot parse `%or`
  between bare relations, failing with "Found LOGICAL expression where
  ALGEBRAIC expression expected" unless each relation is parenthesised.
- `op()` of such an expression returns the **string** `"%and"` / `"%or"`, so
  the plan's `op(f) = "and"` comparisons become `op(f) = "%and"`.
- `%and` is a simplifying nary operator: it **canonically reorders** its
  arguments and absorbs ground relations —
  `subst(z1 = 0, (3*z1+2 < 0) %and (11*z1+8 > 0))` is `false`. Expectations
  that list conjuncts must use the canonical order; measure it.
- `subst` on `true` / `false` is a no-op, so `%ldc_read`'s TRUE/FALSE early
  returns are unaffected.

## Ruling 5 — the both-ends-open walk alternates outward

**Plan:** when a level bounds a variable on neither side, candidates come from
`c : if lo # false then start + k else start - k`. With no lower bound that is
`c = -k`: the walk tries 0, -1, -2, … and never the positive side, contradicting
its own comment ("from 0 when both ends are open").

**Governs:**

```maxima
c : if lo # false then start + k
    elseif hi # false then start - k
    else (if evenp(k) then start + k/2
                      else start - (k+1)/2),
```

giving 0, -1, +1, -2, +2, …. The failure it removes is a real-unbounded level
whose integer solutions all sit above 0 being reported `'exhausted`.

## Ruling 6 — `%ldc_recession` respects the atom's relation

**Plan:** homogenise every atom to `e >= 0`, whatever its original relation.

**Measured:** an equality's recession condition is `a.d = 0`, and relaxing it to
`a.d >= 0` admits directions that leave the region. The plan's code returned
`true` — "infinite, PROVEN" — for `%ldc_recession([%z1 = 0], [%z1])`, a region
that is a single point. Reachable in practice: the top level passes the
unfiltered atom set straight in, so any caller condition like `[x1 = 5]` hits it.

**Governs:** equalities get `e = 0`; **any disequality makes the function
return `'unknown`** rather than guess, because the cone does not decide that
case at all — the ray `witness + n*d` can cross the excluded hyperplane.
`'unknown` costs an `'exhausted` downstream, never a false `'infinite`.

## Ruling 7 — the error result carries `'free_vars`

**Plan:** `%ldc_error` supplies empty placeholders for `'constraints`,
`'solutions`, `'values` and `'searched`, but omits `'free_vars` — so
`assoc('free_vars, r)` on an error returns `false`, indistinguishable from "no
free variables were derived". The plan's own interface section lists
`'free_vars` among the always-present keys.

**Governs:** `%ldc_error` carries `'free_vars = []`. `'real_status` stays
deliberately **absent** on error and that absence is asserted.

Note for readers: `'free_vars` is an *output* key, derived from the equations by
`%ldc_free` (`listofvars` of the right-hand sides, minus the left-hand sides,
sorted). The entry point takes no free-variable argument and must not.

## Ruling 8 — the `'values` assertion compares variables, not multisets

**Plan:** `sort(map(lambda([v], sort(map(rhs, v))), assoc('values, r)))` against
`sort([sort([5, 16, 11, 12]), sort([7, 6, 6, 24])])`.

**Measured:** dropping the variable names and sorting within each solution makes
the assertion blind to which variable produced which value — and system 2's
second solution has `K = 6` and `L = 6`, so a bug swapping those two
computations would still produce {6, 6, 7, 24} and pass.

**Governs:** compare the assoc lists as returned, equations in equation order:
`[J = 5, K = 16, L = 11, M = 12]` and `[J = 7, K = 6, L = 6, M = 24]`. The outer
sort across the two solutions stays — that order is legitimately not contractual.

## Ruling 9 — `'none` requires a *complete* enumeration (CRITICAL)

Found by the final whole-branch review, after all ten per-task reviews passed.

**Plan:** the Manual Verification section prescribes ordering the status ladder
so `emptyp(sols)` precedes the unbounded branch, anticipating the failure
"`'status` comes back `'finite` with zero solutions instead of `'none`".

**Measured:** that prescription produces the *inverse* and far worse failure.
When a level had an open end, `%ldc_walk` enumerated `span : budget` candidates,
and the guard `if searched > budget` let a loop of exactly `budget` iterations
finish with `truncated = false` — so the ladder fell through to
`emptyp(sols) → 'none`:

```maxima
linear_diophantine_conditions([x1 = %z1, x2 = 100*%z2 - %z1],
                              [x1 > 0, x2 = 0], ['budget = 5]);
/* => status = none, real_status = satisfiable */
```

`%z1 = 100, %z2 = 1` satisfies both conditions — with `['budget = 200]` the same
call returns `'infinite` and finds it. `[x1 = %z1]` with `['budget = 0]`
returned `'none` for a half-line with infinitely many solutions. A caller acting
on `'none` + `'real_status = 'satisfiable` concludes "the reals allow it,
integrality killed it" — the module's headline claim — when the walk simply
stopped early. **That is a wrong answer, not a missing feature**, and it is
exactly the collapse the design forbids in three separate places.

**Governs:** `'none` requires **both** an empty solution set **and** a provably
complete enumeration. The plan states only the first half, which is why ten
implementers and ten reviewers all read the ladder as correct. The invariant now
encoded in `%ldc_walk` is *"an open-ended level's budget-limited loop completing
is a truncation"*:

- in `%ldc_walk`, at a level whose `lo` or `hi` was `false`, set
  `truncated : true` after the `for k` loop unless `early` fired;
- in the ladder, `elseif truncated = true or (emptyp(sols) and unbounded = true)
  then 'exhausted` — inert belt-and-braces once the first half is in place.

Tightening `searched > budget` to `>=` was explicitly rejected: it fixes the
reproduction but not the concept, since a zero or negative budget walks zero
candidates and would still report `'none`.

Why no earlier review caught it: **no test exercised an unbounded region in
which no solution was found.** The regression pair now does.

Consequence worth knowing: `'exhausted` is much easier to reach than before.
Every `'none` it replaced was wrong. The genuine case is intact — the plan's
system 1 under default positivity still returns `'none` with
`'real_status = 'satisfiable`, verified after the fix.

## Ruling 10 — a disjunction contributes no bound, and is not a "hull"

**Plan (and the spec, and the test name):** `%ldc_conjuncts` reduces an `%or` to
"the HULL of its disjuncts".

**Measured:** it returns `[]`, which is all of **R**, not a hull. Sound — the
original atoms are re-checked at the leaf — but the cost is not "extra
enumeration": `[]` forces `lo = hi = false`, so a bounded region behind a
disjunction enumerates as if open-ended.

**Governs:** keep `[]`; correct the code comment, the spec line and the test
name to say plainly that a disjunction contributes no bound at this level. A
real hull (min of the disjuncts' lower bounds, max of the uppers) was considered
and rejected as new logic on the correctness-critical path for a case no current
input reaches.

## Ruling 11 — the code matches the spec's error vocabulary

**Measured, two mismatches:**

- `'unreadable_output` is listed in the spec's error table but nothing emitted
  it — `%ldc_levels`' `errcatch` parse-failure path folded into
  `'qepcad_failed`. Separately, `%ldc_levels` discarded the detail `%ldc_run`
  had built, returning the constant `"level projection failed"`, so
  `'qepcad_failed` never carried qepcad's own words.
- A condition that is not a relation at all, like `[x1]`, reported
  `'all_misuse` — which is not what happened.

**Governs:** emit `'unreadable_output` carrying the raw text that failed to
parse; propagate `%ldc_run`'s detail out of `%ldc_levels`; give the non-relation
case its own reason `'malformed_condition`. The spec's error table was updated
to match.

---

## Measured facts that contradict the plan's prose

Not rulings — the plan simply asserts these wrongly, and anyone re-reading it
should not be misled:

- **A call to an undefined Maxima function yields a noun form, not an error.**
  The plan predicts each task's RED step will "abort with `%ldc_xxx` undefined"
  and print no `Results:` line. It does not: the suite completes and prints
  `Results:` with the new assertions *failing*. Failing assertions are equally
  valid RED evidence.
- **`inf` is a reserved Maxima constant** and cannot be used as a block-local.
  The plan's `%ldc_run` declares one; assigning to it errors. Renamed `inpf`.
- `%and`'s canonical reordering (ruling 4) means a conjunct list's order is the
  simplifier's, not the author's.

## Known gaps carried forward

Reviewed, judged non-blocking, and deliberately left:

- **A non-atomic non-relation condition still passes validation.**
  `%ldc_check_input([x1 = %z1], [x1 + 1])` returns `false`, and `%ldc_atoms`
  then yields the bare expression `-%z1 - 1` posing as an atom. The
  `'malformed_condition` arm catches only *atomic* non-relations. Pre-existing;
  now a one-liner given the `%ldc_relation_p` helper added in ruling 11's fix
  wave.
- `%ldc_run` captures only the first non-blank line after qepcad's marker, so a
  wrapped answer would truncate silently. Measured: the longest formula in this
  corpus (system 2's full region) comes back on one line, 99 characters. Latent
  for larger systems only.
- `%ldc_recession` rebuilds the qepcad header instead of calling
  `%ldc_emit_input` with `nfree = 0` — two builders that can drift. Its dangling
  `/\` on an empty atom list is unreachable from current callers.
- `%ldc_conjuncts`' non-relation filtering (ruling 11's fix wave) is latent:
  qepcad flattens disjunctions out of this module's linear inputs, and four
  attempts to provoke a nested `\/` all failed. The filter is defence in depth.
- `'unreadable_output` is code-reviewed, not execution-tested — no way was found
  to make a real qepcad both succeed and emit unparseable text. Its precondition
  is asserted directly (`errcatch(%ldc_read("3 + + > 0")) = []`); mocking
  `%ldc_run` was rejected as testing the stub.
- Empty `eqns` returns `'finite` with `solutions = [[]]` — vacuous but harmless.
