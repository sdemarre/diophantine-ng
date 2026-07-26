# Follow-up: harden bare-symbol `assoc` key reads against caller name collisions

> **Status: RESOLVED**, as vector A of `TODO.md` item 16. Read item 16 rather
> than this doc — the analysis below is correct but incomplete, and acting on
> it alone makes the library *worse*.
>
> **Two corrections, both recorded in item 16:**
>
> 1. This doc addresses only the `assoc` **reads**. The keys were equally bare
>    on the **construction** side (`[classes = cls, ...]`, whose LHS Maxima
>    evaluates like any other argument). The two bugs cancelled — a poisoned
>    global corrupted the written key and the read key identically, so the
>    lookup matched by accident. Quoting only the reads, exactly as recommended
>    below, took the suite from 2 failures to 4. The fix is both sides or
>    neither.
> 2. "`solution_set` itself is written correctly" and the related claim that the
>    Section L instantiation functions are safe are true only against *this*
>    pattern. Both were vulnerable to the separate `subvar` capture that item 16
>    calls vector B.
>
> The convention that replaced this doc is the HOUSE RULE block in
> `diophantine_solver.mac`'s file header. Regression tests:
> `test_symbol_hygiene_item16`.
>
> **Filed:** 2026-07-24, from the final whole-branch review of the clean-output branch.
> **Resolved:** 2026-07-26.

## TL;DR

Several functions in `diophantine_solver.mac` read association-list fields with
a **bare, unquoted key symbol** that is **not** declared in the enclosing
function's local list, e.g.:

```maxima
for cl in assoc(classes, pell) do ...   /* line 1073 */
```

Maxima block locals are **dynamically scoped**. So if *any* caller up the stack
(or a global) has a variable named `classes` bound to a non-symbol value (a list,
number, etc.) at the moment this line runs, `classes` evaluates to that value and
the call becomes `assoc(<that value>, pell)` — which finds nothing and returns
`false`. The solve then silently produces a wrong/empty result **with no error**.

The fix is a one-liner per site: **quote the key** (`assoc('classes, pell)`) or
**declare the key symbol as a local** so it self-evaluates and shadows any
caller binding. Quoting is the cleaner, uniform choice.

## How this was discovered

The anchor regression test (`test_anchor_case` in `test_diophantine_solver.mac`)
originally used a block-local named `classes`, bound to the class list during its
`details=true` assertions. Maxima's dynamic scoping kept that binding live when
the same test later called the clean `solve_diophantine(...)`, whose wrapper
**re-solves** via `%solve_diophantine_full` → `%solve_hyperbolic`. At
`diophantine_solver.mac:1073`, `assoc(classes, pell)` then read the test's list
as the key, corrupted the re-solve, and `solution_set` crashed downstream at
`classes[1]` ("found classes evaluates to false where an array was expected").

That was worked around **test-side** (commit renaming the test local
`classes` → `cls_list`, plus an explanatory comment). The production cause was
left in place — this doc.

Note: `solution_set` itself is written correctly — its hyperbolic block
**declares** `classes`, `sdata`, `seed`-reading locals, so its
`assoc(classes, sdata)` self-evaluates the symbol and is immune. Use it as the
model.

## Reproduce (before fixing)

```maxima
load("diophantine_solver.mac")$
display2d:false$
E : -3*x^2 + x*y + y^2 + 2*x - y + 1$
full : %solve_diophantine_full(E)$
classes : assoc(classes, assoc(solution_data, full))$  /* bind GLOBAL classes to a list */
solve_diophantine(E)$   /* CRASHES: re-solve's assoc(classes,pell) is poisoned */
```

After the fix, that final call returns the clean recurrence form normally.
Equivalent triggers exist for the other bare keys listed below (e.g. a global
`solutions` or `method` bound to a non-symbol).

## Sites to fix (line numbers as of this branch's HEAD)

Confirmed exposed (read during the solve, keys **not** in the enclosing locals):

| File:line | Function | Bare key(s) | Notes |
|-----------|----------|-------------|-------|
| `diophantine_solver.mac:1073` | `%solve_hyperbolic` | `classes` | **the confirmed crash site** |
| `diophantine_solver.mac:1074` | `%solve_hyperbolic` | `seed` | same block |
| `diophantine_solver.mac:1297` | `%solve_diophantine_full` | `infinite_p` | on `sol_result` |
| `diophantine_solver.mac:1310` | `%solve_diophantine_full` | `method` | on `sol_result` |
| `diophantine_solver.mac:1313` | `%solve_diophantine_full` | `solutions` | on `sol_result` |
| `diophantine_solver.mac:1327` | `%solve_diophantine_full` | `method` | on `sol_result` |

Lower risk but worth the same treatment for uniform robustness (these run on an
already-returned struct, in `solution_set` / `print_solutions`, so they only
break if a caller has a **global** of that name bound — the outer blocks do not
declare these keys as locals): the `assoc('soluble/variables/type/infinite_p/
solutions/solution_form/solution_data/recurrence_matrix/shift/recurrence/seeds/
solution_count/obstruction` ...)` reads in `solution_set` (lines ~1373–1451) and
`print_solutions` (lines ~1471–1516). Note the already-declared locals in
`solution_set`'s hyperbolic block (`classes`, `sdata`, `c0`, …) are already safe;
don't double-fix those.

Line numbers will drift — re-locate with:

```bash
grep -nE "assoc\('?[a-zA-Z_]+," diophantine_solver.mac
```

For each hit, check whether the key symbol is in the enclosing function's
`block([...])` local list. If not, quote it.

## Recommended fix

Prefer quoting the key at every read site — it is local, uniform, and cannot be
shadowed:

```maxima
/* before */   for cl in assoc(classes, pell) do ...
/* after  */   for cl in assoc('classes, pell) do ...

/* before */   seedXY : assoc(seed, cl),
/* after  */   seedXY : assoc('seed, cl),
```

Do the same for every bare-key `assoc` read enumerated above. This changes no
behavior for correct callers (an unbound symbol already self-evaluates); it only
removes the dynamic-scope shadowing hazard. **No solving-math changes.**

This complements — but is distinct from — the existing *write*-side guard
documented in the code (`obstr`/`sols`/`is_inf` locals aliased so a returned
`[key = value, ...]` literal doesn't collapse `key = key` into `value = value`,
see `diophantine_solver.mac:~1161-1168`). That guard protects list-literal
*construction*; this issue is about list *reads*.

## Verify after fixing

1. Full suite still green:
   `maxima --batch-standard-input < test_diophantine_solver.mac 2>&1 | grep Results:`
   (expect `248 passed, 0 failed`, unchanged).
2. The reproduction above no longer crashes — `solve_diophantine(E)` returns the
   clean recurrence form even with a global `classes` (or `solutions`, `method`,
   `infinite_p`) bound to a list.
3. Optional: add a regression test that binds a global `classes : [1,2,3]`, calls
   `solve_diophantine` on a hyperbolic equation, and asserts the clean recurrence
   output is still correct — then unbinds it (`kill(classes)`).
