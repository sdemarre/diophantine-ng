# `linear_diophantine_conditions` — design

**Date:** 2026-08-09
**Status:** design approved, not yet implemented

## Problem

A solved linear Diophantine system arrives as a list of equations

```maxima
[x1 = 92*%z2 + 3444*%z1 - 617,
 x2 = -3*%z2 - 114*%z1 + 25,
 x4 = -12*%z2 - 450*%z1 + 80,
 x5 = -3*%z1 - 2,
 x3 = 11*%z1 + 8]
```

where the `%zi` are free integer parameters. The question is which integer
values of the `%zi` make every `xi` satisfy a set of conditions — by default,
strict positivity.

Answering it needs two different engines. Real quantifier elimination gives the
region and is done by **qepcad**. Integrality is what usually decides the
answer and qepcad cannot express it, so it is done in Maxima.

That split is not academic. For the system above the real region is a genuine
non-empty two-dimensional cell, yet there is **no** integer solution: `x3 > 0`
and `x5 > 0` confine `%z1` to `(-8/11, -2/3)`, an interval of width `2/33` that
contains no integer. Equivalently `3*x3 + 11*x5 = 2`, which is unreachable for
positive integers. A tool that reported only qepcad's `TRUE` would be wrong in
the way that matters.

## Scope

**In scope.** Each right-hand side is affine in the free variables. This is
guaranteed by the source of the input — a solved linear system — and it is what
makes the integer step exact and complete.

**Out of scope.** Non-linear right-hand sides. They are rejected with an error
rather than answered approximately.

## Public API

```maxima
linear_diophantine_conditions(eqns)
linear_diophantine_conditions(eqns, conds)
linear_diophantine_conditions(eqns, conds, opts)
```

### Arguments

- `eqns` — list of `xi = <affine expression in the free variables>`.
- `conds` — extra relations (`>`, `>=`, `<`, `<=`, `=`, `#`) over the non-free
  variables or any affine combination of them.
- `opts` — quoted-key assoc list.

Variables are **derived, not passed**:

- non-free = every left-hand side of `eqns`
- free = every symbol occurring in a right-hand side that is not a left-hand
  side

Free-variable **order is `sort` over the derived set**, using Maxima's default
ordering predicate. The order is the qepcad projection order and therefore
decides the shape of the enumeration tree, so it must be deterministic.

It is defined this way rather than as "order of appearance" because appearance
order is not well defined: Maxima canonicalises terms before anything can
observe them, and `listofvars` returns a structural rather than lexical order —
measured, `listofvars([%z9*3 + %z2, %z1])` gives `[%z2, %z9, %z1]`. Sorting is
stable against how the caller happened to write the equations.

For the example above this gives `[%z1, %z2]`. Note the ordering is
lexicographic, so `%z10` precedes `%z2`. That affects only the shape of the
enumeration tree, never correctness.

A left-hand-side symbol appearing inside a right-hand side is rejected
(`'reason = 'lhs_in_rhs`). The input contract makes this impossible; the check
is a one-line assertion, not a feature.

### Conditions

The reserved symbol **`%all`** stands for every non-free variable. Used on the
left of any relation, it expands to one condition per non-free variable before
normalisation.

| call | conditions used |
|---|---|
| `(eqns)` | `[%all > 0]` — the default |
| `(eqns, [%all < 0])` | every non-free variable negative |
| `(eqns, [%all >= 0])` | every non-free variable non-negative |
| `(eqns, [%all > 0, x1 > 100])` | all positive, and `x1 > 100` |
| `(eqns, [x1 > 100, x2 < 20000])` | exactly those two |

This replaces an earlier `'require_positive` option. That option privileged
positivity as the one uniform condition expressible without enumeration, which
contradicts the whole point of the name: positivity is *a* default set of
conditions, not a special one. Asking for "all negative" had to be written out
variable by variable. `%all` is symmetric across all six relations
(`>`, `>=`, `<`, `<=`, `=`, `#`) and composes with specific conditions.

`%all` is spelled with the `%` prefix rather than a bare `all` deliberately.
Items 16 and 18 were both about bare data symbols colliding with whatever the
caller last bound; `all` is a plausible user variable, `%all` is not.

`%all` anywhere other than the left-hand side of a relation in `conds` — on a
right-hand side, or as an equation's left-hand side — is an error
(`'reason = 'all_misuse`).

### Options

| key | default | meaning |
|---|---|---|
| `'budget` | `10^6` | maximum enumeration nodes before giving up |

There is deliberately **no** option for qepcad's `+N` cell space. Measured: the
J,K,L,M system below, the largest-coefficient case to hand, used about 18 000
of qepcad's default 500 000 cells. Exhaustion is handled by automatic
escalation (default → 8M → 64M → error), not by asking the caller for a number
they cannot estimate.

## Result

Assoc list, quoted keys on both sides, per the project house rule.

```maxima
[ 'status      = 'finite,
  'real_status = 'satisfiable,
  'constraints = [%z1 > 1811845,
                  64*%z2 + 1801499*%z1 - 3264047429229 > 0,
                  31*%z2 + 872606*%z1 - 1581031891236 < 0],
  'solutions   = [[%z1 = 1811847, %z2 = 107353], [%z1 = 1811849, %z2 = 51056]],
  'values      = [[J = 5, K = 16, L = 11, M = 12], [J = 7, K = 6, L = 6, M = 24]],
  'searched    = 5,
  'free_vars   = [%z1, %z2] ]
```

`constraints` is always in the caller's symbols; qepcad's internal names never
escape.

### Statuses

| `'status` | meaning | `'solutions` |
|---|---|---|
| `finite` | search space finite and fully covered | every solution |
| `infinite` | witness found **and** unboundedness proven | one witness |
| `none` | proven no integer solution | `[]` |
| `exhausted` | the enumeration was not completed — budget hit first, or a level had an open end so there was no completion to reach | partial, not exhaustive |
| `error` | qepcad missing/failed, or input rejected | `[]`, plus `'reason` |

`'real_status` is `'satisfiable` or `'unsatisfiable` — qepcad's verdict on the
real relaxation. It is what distinguishes the two ways of getting `'none`:

- real region empty → `'none` + `'unsatisfiable`
- real region non-empty, no integer point → `'none` + `'satisfiable`

A caller that cannot tell these apart will misdiagnose its own problem, which
is why the field is part of the contract rather than a debugging aid.

`'none` and `'exhausted` are likewise kept distinct. "Proven empty" and "gave
up" must never collapse into one answer.

Two further points the table cannot carry:

- **A completed walk that found nothing reports `'none`, not `'finite` with an
  empty list.** `'finite` always carries at least one solution. This is what
  makes `'solutions = []` unambiguous across every status.
- **`'real_status` is absent on `'status = 'error`.** An error means qepcad's
  verdict was never obtained or never trusted, so reporting one would be a
  fabrication.
- **`'infinite` is decided before `'exhausted`.** When an unbounded branch
  yields a witness the walk stops there — `'infinite` reports one witness, so
  continuing would only burn budget — and the recession-cone test then settles
  the status. Checking the budget first would report a genuinely infinite
  solution set as "I gave up".

## Pipeline

```
eqns, conds, opts
   |
   v
[1] normalise ......... derive vars; substitute xi -> rhs; clear denominators
   |                    -> integer-coefficient atoms in the free vars
   v
[2] qepcad ............ k calls: level i projects onto z1..zi,
   |                    existentially quantifying z(i+1)..zk
   |                    -> level formulas; level k ---> 'constraints
   v
[3] read .............. qepcad text -> Maxima relations, names mapped back
   |
   v
[4] walk .............. recursive integer enumeration over the LEVEL formulas,
   |                    budget-counted -> solutions
   v
[5] unbounded? ........ one more qepcad call, recession cone (only if needed)
   |
   v
status + result assoc list
```

### Why k calls and not one

An earlier draft of this design used a single qepcad call with every free
variable free, on the assumption that the resulting formula is already
cylindrical — bounds on `z1`, then bounds on `z2` given `z1`, and so on. **That
is false**, and system 2 below is the counterexample.

The full-region formula for system 2 is

```
z1 - 1811845 > 0 /\ 64 z2 + 1801499 z1 - 3264047429229 > 0
                 /\ 31 z2 + 872606 z1 - 1581031891236 < 0
```

which carries **no upper bound on `z1`** — the bound is implied by the two `z2`
atoms being jointly satisfiable, so qepcad has no reason to state it
separately. The projection onto `z1` alone, which is a different query, does
state it:

```
z1 - 1811845 > 0 /\ 21 z1 - 38048867 < 0
```

A walk over the first formula sees `z1 >= 1811846` with an open upper end,
enumerates upward until the budget runs out, and reports `'exhausted`. A walk
over the level formulas sees five candidates and reports `'finite`. The
difference is not performance; it is a wrong answer.

The cost is k subprocess calls in total, not k per enumeration node, so it
remains negligible. Level k is the full region and is what gets reported as
`'constraints`.

### [1] Normalise

Expand `%all REL expr` into one condition per non-free variable, then
replace each `xi` in the conditions by its right-hand side, giving a linear
expression in the free variables. Put each into `expr REL 0` form and multiply
through by the lcm of the denominators so qepcad receives integer
coefficients. Reject degree > 1 in any free variable here, with the offending
equation in the reason.

### [2] qepcad

**Outbound generation involves no parsing.** The input is already Maxima
expressions, and because every atom is linear the emitter pulls coefficients
with `ratcoef` and prints the term list directly:

```
atom:          92*%z2 + 3444*%z1 - 617 > 0
coefficients:  %z1 -> 3444, %z2 -> 92, const -> -617
emitted:       3444 v1 + 92 v2 - 617 > 0
```

This avoids `string()`-ing a Maxima expression and repairing the syntax
differences afterwards — qepcad uses juxtaposition for multiplication and
forbids `%` in identifiers. Coefficient extraction is exact and has no
formatting edge cases.

Free variables are mapped `%z1 -> v1`, `%z2 -> v2`, … and mapped back in [3].

The input file is a full qepcad session written to a temp path and fed on
stdin. Level `i` declares `i` free variables and existentially quantifies the
rest. Measured, level 1 of system 2:

```
[generated by linear_diophantine_conditions]
(v1,v2)
1
(E v2)[ -4 v2 - 112593 v1 + 204001718688 > 0 /\ ... ].
finish
```

returning `v1 - 1811845 > 0 /\ 21 v1 - 38048867 < 0` — both bounds, hence
exactly five integer candidates. Level k has no quantifiers and is the full
region.

Free variables must come **first** in qepcad's variable list, which the sorted
order already satisfies.

**Failure detection.** Measured: qepcad exits 0 on success and 2 on failure,
and prints a `Failure occurred in: / Reason for the failure:` block. Cell
exhaustion looks like

```
Failure occurred in:    GCSI (final check)
Reason for the failure: Too few cells reclaimed.
```

Detection is exit code non-zero **or** absence of the
`An equivalent quantifier-free formula:` marker — both, because neither alone
is known to be reliable across failure modes. On exhaustion — and **only** on
exhaustion, identified by the `Too few cells reclaimed` line — retry with the
next `+N` in the escalation ladder. Every other failure (malformed input,
missing binary, a syntax error) fails identically at every rung, so retrying it
merely spends two more doomed subprocesses to reach the same verdict; those
fail fast, carrying qepcad's captured output out as the `'qepcad_failed`
detail. Output that qepcad produced but the reader cannot parse is the
separate `'unreadable_output`, carrying the raw text.

### [3] Read

The only parser in the module, and it exists solely because qepcad answers as
text. Transform then `parse_string`:

- `TRUE` / `FALSE` short-circuit to their own results
- `/\` → `and`, `\/` → `or`
- insert `*` at number↔identifier and identifier↔identifier boundaries
- map `v1 -> %z1` back

### [4] Walk

Recursive over the free variables in order, driven by the **level formulas**
from [2] rather than by the original atoms. At level `i`, substitute the
already-fixed `z1..z(i-1)` into level formula `i`; what remains is a formula in
`z_i` alone, and its atoms give `z_i`'s bounds directly. This is what makes a
bounded region actually look bounded at every level.

The original atoms are still carried and re-checked at the leaf, so conditions
that constrain nothing at any single level — a disequality `x1 # 5`, for
instance — are still enforced on the final point.

For `a*z_i + b > 0` the bound is `z_i > -b/a` when `a > 0`, and `z_i < -b/a`
when `a < 0`. The sign flip and the strict/non-strict boundary are the module's
most likely defect:

```
a > 0, strict:      z_i >= floor(-b/a) + 1
a > 0, non-strict:  z_i >= ceiling(-b/a)
```

and mirrored for `a < 0`. All arithmetic is exact rationals; **no floats appear
anywhere in the walk**. That is what lets the enumeration stay exact at
coefficients the size of `3264047429229`.

Each candidate examined decrements the budget. On exhaustion the walk stops and
the result is `'exhausted`.

A level with an **open end** has no last candidate: its span *is* the budget,
so running that loop to completion — or never entering it at all, with a
non-positive budget — still leaves candidates unexamined. Such a level is
therefore recorded as a truncation whatever the node counter says. The
alternative is the module's worst possible bug: a walk that stopped early
reporting `'none` alongside `'real_status = 'satisfiable`, which reads as
"the reals allow it, integrality killed it" — the module's headline claim —
when nothing of the sort was proven. The one exception is the deliberate stop
on the first witness of an unbounded branch, which is what `'infinite` needs
and not a shortfall.

### [5] Unboundedness

Reached only when a witness exists and some level had an infinite range.

An unbounded real region does **not** imply infinitely many integer points —
the strip `0 < z1 < 1` is unbounded in `z2` and contains no integer point at
all. Without this step the walk would search such a strip until the budget ran
out and report `'exhausted` where a truthful answer was available.

Drop the constant terms and ask qepcad for a non-zero direction in the
recession cone. For each atom `a.z + c > 0` the direction must satisfy
`a.d >= 0`:

```
[recession cone: non-zero direction?]
(d1,d2)
0
(E d1)(E d2)[ d1 >= 0 /\ 1801499 d1 + 64 d2 >= 0
              /\ -872606 d1 - 31 d2 >= 0 /\ [ d1 /= 0 \/ d2 /= 0 ] ].
finish
```

Measured: this returns `FALSE` for the J,K,L,M system, correctly — that region
is bounded. Syntax `/=`, `>=` and bracketed `\/` all parse.

If a non-zero rational direction `d` exists, scale it to integers. Then
`witness + n*d` is integral and feasible for every `n >= 0`, so `'infinite` is
**proven** rather than inferred from the region looking unbounded.

## Error handling

All errors return `'status = 'error` with a `'reason`.

| condition | `'reason` |
|---|---|
| `qepcad` not on PATH | `'qepcad_not_found` |
| qepcad fails after `+N` escalation | `'qepcad_failed` + output excerpt |
| rhs not linear in a free variable | `'nonlinear` + the equation |
| condition names an unknown symbol | `'unknown_symbol` + the symbol |
| `%all` outside a condition's left-hand side, including anywhere in `eqns` | `'all_misuse` + the offending condition or equation |
| a condition that is not a relation (a bare `x1`) | `'malformed_condition` + the condition |
| output will not parse | `'unreadable_output` + the raw text |
| lhs symbol used inside a rhs | `'lhs_in_rhs` + the symbol |

**An error never degrades into `'none`.** "I could not tell" and "there is
provably no solution" are different answers and the first must never be
presented as the second.

## Special cases

| case | handling |
|---|---|
| no free variables (all rhs constant) | qepcad never invoked; evaluate conditions directly → `'finite` with one empty solution, or `'none` |
| qepcad returns `TRUE`, k >= 1 | region is all of R^k; `'constraints = []`, origin is a witness, `'infinite` |
| qepcad returns `FALSE` | `'none` + `'real_status = 'unsatisfiable`; no walk |
| equality conditions (`x1 = 5`) | lower-dimensional region; walk gets one candidate per `= 0` atom, pruned when non-integral |
| disjunctions in a level formula (from `#`) | contribute **no bound** at that level — not a hull of the disjuncts, the whole line. Safe because the original atoms are re-checked at the leaf; the cost is that a bounded region behind a disjunction enumerates as if open-ended. A non-relational conjunct of an `%and` (a nested disjunction is one) is dropped on the same footing, rather than normalised into a bound that does not follow |
| single free variable | ordinary path, k = 1 |
| budget hit | `'exhausted` with partial witnesses and `'searched` |

## Files

| file | role |
|---|---|
| `linear_diophantine_conditions.mac` | the module, standalone |
| `test_linear_diophantine_conditions.mac` | its suite, a second gate command |

`diophantine_solver.mac` and `test_diophantine_solver.mac` are **untouched**.
The existing 48-second gate keeps its exact current cost and gains no
dependency on an external binary.

## Tests

Harness mirrors the existing suite: same `check` / `check_bool` shape —
including item 19's `is`-based three-way dispatch, so a non-boolean assertion
fails loudly instead of vanishing — the same
`Results: <n> passed, <m> failed` gate line, plus a skipped counter.

### Tier 1 — no qepcad, always runs

The important tier: it covers the code most likely to be wrong.

**Reader.** Captured qepcad output strings → expected Maxima relations.
`TRUE`, `FALSE`, juxtaposition (`11 z1`), `/\`, `\/`, `>=`, `/=`, big
coefficients.

**Condition expansion.** `%all REL expr` expands to one condition per non-free
variable, for all six relations. Omitted `conds` produces exactly the same
condition list as an explicit `[%all > 0]`. `%all` on a right-hand side, or as
an equation's left-hand side, raises `'all_misuse`.

**Walk arithmetic.** Constraint lists fed in directly, bypassing qepcad.
Positive and negative divisors, strict versus non-strict, and the
exact-integer boundary — `2*z - 4 > 0` (⇒ `z >= 3`) against `2*z - 4 >= 0`
(⇒ `z >= 2`). This off-by-one is the single most likely defect in the module.

### Tier 2 — needs qepcad, skipped with a count when absent

Golden end-to-end cases, both already verified independently:

```
system 1, [%all > 0] -> 'none, 'real_status = 'satisfiable,
            constraints [11*%z1 + 8 > 0, 3*%z1 + 2 < 0]

system 1, [%all < 0] -> 'none, 'real_status = 'unsatisfiable

system 2 -> 'finite,
            solutions [[%z1=1811847, %z2=107353], [%z1=1811849, %z2=51056]]
            values    [[J=5,K=16,L=11,M=12], [J=7,K=6,L=6,M=24]]
```

where system 2 is

```maxima
[J = -4*%z2 - 112593*%z1 + 204001718688,
 K = 64*%z2 + 1801499*%z1 - 3264047429229,
 L = -31*%z2 - 872606*%z1 + 1581031891236,
 M = 6*%z1 - 10871070]
```

The two system-1 rows are the sharpest pair in the suite: the **same** system
returns `'none` under both condition sets, for opposite reasons. Under
`[%all > 0]` the real region is a genuine two-dimensional cell that contains no
integer point. Under `[%all < 0]` the real region is empty outright — `x3 < 0`
demands `%z1 < -8/11` while `x5 < 0` demands `%z1 > -2/3` (measured: qepcad
returns `FALSE`). An implementation that dropped `'real_status` would pass a
naive test on both and still have lost the distinction.

Plus: an unbounded system (`'infinite`, recession cone non-trivial), a `TRUE`
system, a zero-free-variable system, and a deliberately huge bounded one that
trips the budget — asserting it reports `'exhausted` and specifically **not**
`'none`.

### Independent verification

Tier 2's golden answers are not self-certified. System 2's two solutions are
re-substituted into the original equations and checked positive by plain Maxima
arithmetic, so a bug in the walk cannot validate itself.

## Measurements behind this design

All taken on this machine, qepcad B 1.74, Maxima 5.49/SBCL:

- qepcad default cell space is 500 000; the J,K,L,M system used ~18 000. The
  `+N` option is unnecessary for linear input of this size.
- qepcad exits 0 on success, 2 on failure.
- Cell exhaustion prints `Failure occurred in: GCSI (final check)` /
  `Reason for the failure: Too few cells reclaimed.`
- `/=`, `>=` and bracketed `\/` parse in qepcad formulas.
- System 1 with all `xi > 0`: real region non-empty (`TRUE`), zero integer
  points. With all `xi < 0`: real region empty (`FALSE`).
- System 2: `%z1` confined to `(1811845, 38048867/21)` — five integer
  candidates, of which two yield an integer `%z2`. This bound appears **only**
  in the level-1 projection; the full-region formula omits the upper end.
