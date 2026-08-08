# Deferred follow-ups

Open items intentionally deferred during earlier development. Each is a
robustness/performance/coverage/maintainability gap. Preserved here after the
per-plan SDD progress ledger (`.superpowers/sdd/progress.md`) was retired.

> **The "none affect the documented spec cases" caveat that used to open this
> file is no longer true.** Investigating item 6 turned up a wrong-automorph bug
> that inflates the emitted solution-class count on spec case 2 (4 classes where
> 2 exist) and on the regression anchor (6 where 1 exists), plus a forward-only
> limitation in `diophantine_instantiate_recurrence` that reaches only 7 of the
> 11 smallest anchor solutions. Findings, with the measurements behind them, are in
> [`hyperbolic-interesting-details.md`](hyperbolic-interesting-details.md). **Both
> bugs are fixed as of the item 6 resolution below** — spec case 2 and the
> regression anchor now emit the correct 2 and 1 classes respectively — but the
> history stays here since the measurements are what justified the rewrite.

> ✅ **The hyperbolic path has no known silent wrong answer.** Items 6, 7, 8, 9,
> 10, 14 and 20 are all resolved, so every documented spec case, the regression
> anchor, and the four grid equations that used to lose a class now emit
> correct class counts. **Item 9 — the last one, and the worst-shaped: two
> equations reported `infinite_p = false` when they have infinitely many
> solutions — was fixed by the sub-orbit closure**; see that item for the
> measurements. What remains open on this path is item 1 — both the LMM
> extra-period stub, which drops a class *if reached* and has no guard proving
> it is not, and the live path's PQa **depth** question, which item 9 held as a
> placeholder and which moved to item 1 when item 9 resolved — and item 2
> (perfect-square-discriminant cases that error loudly rather than solve). **A green suite is now evidence about the cases the suite covers —
> which, per item 9's fifth reproducer, is not the same as every case.**

> **Items 10–15 come from an ad-hoc test-case sweep** (originally collected in
> `testcases.md`) and were each re-measured against the library before being
> written here — every reproducer, timing and hot-spot attribution below is
> observed, not inferred. **That guarantee held for the items as filed but not
> for the edits made to them afterwards**: when item 11 resolved, its two
> still-slow rows were reassigned to item 12 by inference from item 11's table,
> and item 26 later measured that attribution and found it wrong. If an
> attribution here was written during another item's resolution rather than
> during its own, re-measure before trusting it.
> **A second, quieter failure mode was found on 2026-08-02: a number can go
> stale because an item resolved somewhere ELSE fixed it, with nobody
> looking.** Item 5's one-line `isqrt` row silently collected ~94% of item 13's
> cost, and item 13 went on advertising 2.5 s for a 0.14 s solve. Item 15's
> magnitude claim failed the same way from the other end — it was never
> measured at all, and at the sizes it names the effect is below the clock.
> **Before working any performance item here, re-measure it first**; three of
> the four (12, 13, 15) had headline numbers that did not survive contact with
> a clock, and in each case the error pointed toward doing unnecessary work.
> Two of them were silent wrong answers on the *public* API and are now
> **both RESOLVED** together, since they were one defect seen from opposite
> sides: **item 10** (`solve_diophantine` returned `[]` for equations with
> infinitely many solutions) and **item 14** (`infinite_p = true` plus a
> recurrence for an equation whose entire solution set is one point).
> `infinite_p` is now derived from the equation's conic class — see the
> HOUSE RULE in `diophantine_solver.mac`'s header. **No item in the 10–15
> sweep is still an open silent wrong answer; item 9 below was the one to
> read first while it was open, and it is now resolved too.** That is a claim
> about *this sweep*, not about the library: **item 20** was filed afterwards,
> while reviewing item 10's fix — a silent `[]` on the homogeneous
> perfect-square-discriminant hyperbolic case, the same defect class as item
> 10 in a different solver path. It is now **RESOLVED** as well, and with
> item 9's resolution too, no known silent wrong answer remained in the
> library. **That claim was superseded on 2026-08-01 by item 23** — terms above
> degree 2 were silently dropped by `%extract_coeffs`, so the solver answered a
> different equation from the one it was given, unsound and incomplete at once.
> It was found while scoping item 3, not by a failing test: no case in the
> suite was non-quadratic. Item 23 is RESOLVED; the caveat to carry forward is
> that "no known silent wrong answer" is a statement about where anyone has
> looked.
> Items 11–13 are the performance findings; item 11 is the
> dominant cost in most of the multi-second solves measured, and item 15 is the
> cheap file-wide idiom fix that several of those same hot loops want.
> **Items 11 and 13 are now RESOLVED, leaving 12, 15 and the newly filed 27** —
> item 13's asymptotic half, which it deferred for want of a triggering case and
> which now has one. Item 13's resolution
> adds a third failure mode to the two recorded above, and it is the one most
> likely to recur: **the entry named the right symptom and the wrong cause.** It
> filed a `Θ(√|f|)` complaint about the scan's width; profiling found the width
> was fine and the cost was the Maxima interpreter's per-CALL overhead — 3.3M
> interpreted calls, with the actual arithmetic at 1 profiler sample in 11,077.
> Its own proposed fix (cheapen the inner test) was measured at 1.35× against
> 290× for compiling the loop unchanged. **Profile before designing, not just
> before scheduling**; a plausible cause written into an entry survives a
> re-measurement of the *number* untouched.

> **Item 16 is RESOLVED.** It was the third silent-wrong-answer item and the
> one a caller could trigger by accident: the library used bare symbols —
> `assoc` keys, and the user's own variable names — in a language whose block
> locals are *dynamically scoped*, so those symbols meant whatever the caller
> last bound them to. Both vectors are fixed and pinned by
> `test_symbol_hygiene_item16`; the suite was **469 passed, 0 failed** at that
> point (458 before, plus 11 new). See item 16 below for what the fix turned up
> that the original analysis had missed.

> **Item 17 is RESOLVED**, and it was item 16's fourth vector: the emitted
> parameters (`t`, `s`, and the recurrence/closed-form index `n`) were chosen
> by name, with a guard that tested collision against the unknowns but never
> *boundness*. They are allocated by `%param_sym` now — see the third HOUSE
> RULE in `diophantine_solver.mac`'s header — and no consumer may assume the
> index is `n`. Suite: **541 passed, 0 failed**. The implementation turned up
> a sixth emitted parameter the analysis had missed and left one follow-up,
> item 21(c).

> **Item 18 is RESOLVED**, closing the symbol-hygiene family that items 16 and
> 17 opened: the branch-tag vocabulary (`all`, `param`, `parametric`,
> `fixed_v1`, `fixed_v2`) is now quoted on both the produce and consume sides,
> as are the suite's 143 bare `assoc` reads and 15 `%tst_nassoc` calls. Suite:
> **825 passed, 0 failed** (818 before, plus 7 new). **It filed itself as a
> latent trap and was in fact a live public-API defect**: a caller holding
> `parametric` got `solution_form = [99, 3, -2, 1, -1]` back and
> `print_solutions` rendered it, because the symmetric cancellation the item
> reasoned from protects control flow but not the emitted answer — and does not
> survive aliasing one tag to another at all. See item 18 for both measurements
> and for why `all` was never exploitable.

## 1. PQa depth: the LMM extra-period stub, and the live path's class-enumeration depth

**Where:** `diophantine_solver.mac:2085` (the extra-period arm), inside the LMM
class-representative enumeration `%pell_classes` (`diophantine_solver.mac:2029`).

**Issue:** the branch that would handle solution classes discovered on an extra
period of the PQA/continued-fraction expansion is unimplemented. It is not
reachable for the tested spec cases (1, 2, 8, 10).

**The original wording of this item was too strong, and the correction matters.**
It used to say the branch "silently drops a solution class" if ever reached.
Reaching it is in fact a **normal, frequently-taken path**: per
[`lmm-extra-period-design.md`](lmm-extra-period-design.md) ("Correctness /
termination", second bullet), when no `Q = +1` marker with norm `+m` exists
across both periods the class is *genuinely empty* for that `(f, z)` and
emitting nothing is CORRECT. The drop condition is the narrower conjunction:
the arm is reached **and** a `Q = +1` marker with norm `+m` exists in the second
period. Measured over every branch-reaching `(D, N, f, z)`:

| scan | arm reached | real dropped class | genuinely empty class |
|---|---|---|---|
| `D ≤ 60`, `\|N\| ≤ 40` | 1359 | 0 | 1359 |
| `D ≤ 200`, `\|N\| ≤ 80` | 8601 | 0 | 8601 |

So a bare `error()` on reaching the arm — the obvious reading of "make the gap
loud" — is wrong, and would have fired ~8600 times in that window alone.

**Now guarded (2026-08-01).** The arm runs the design doc's own discriminator:
`%pqa_periods(z, mm, D, 2)`, scan past the first marker for `Q = +1`, and test
its norm. Norm `+m` ⇒ a real representative is being lost ⇒ `error()` naming
`D, N, f, z, m` and the period-2 seed. No such marker ⇒ return nothing, silently
and correctly. **This discharges the "add an explicit error/guard so the gap is
loud rather than silent" half of the Fix below**; the emission half is still
unwritten, and the guard firing is by construction the triggering case that
would justify writing it. Suite after the guard: **654 passed, 0 failed** — it
does not fire on anything the suite covers.

**Partially delivered:** the two-period PQa expansion this item calls for is
now a real building block, `%pqa_periods` (`diophantine_solver.mac:1014`),
specified in [`lmm-extra-period-design.md`](lmm-extra-period-design.md) and
consumed by `%form_norm1_seeds` in the new Legendre hyperbolic path (see item
6 below). **The stub is guarded, not implemented** — `%pell_classes`'s LMM
enumeration still does not emit the extra-period representative.
`%pell_classes` is now reachable only from the retained differential-oracle
path (`%solve_hyperbolic_old_path`, `diophantine_solver.mac:2360`) and from
direct unit tests, not from `%solve_hyperbolic`'s dispatch, so no user-facing
answer can reach the arm at all. Both `%pell_classes` and `%pell_solve` carry
an ORACLE-ONLY header saying so.

**Second question, now owned here: is a two-period PQa scan sufficient for
CLASS ENUMERATION in the *live* Legendre path?** This is distinct from the stub
above — the stub is dead code off `%solve_hyperbolic_old_path`, whereas
`%form_norm1_seeds` (`%pqa_periods(…, D, 2)`) runs on every dispatched
hyperbolic solve. Item 9's sub-orbit closure made depth 2 sufficient for
*sub-orbit* coverage within a class, and proved `kpow` exact for that; it says
nothing about a scan missing a whole `⟨±M0⟩`-orbit, which no closure can
recover. Item 9 held that risk as a placeholder and is now RESOLVED, so it is
recorded here instead — this item is the one place PQa depth is tracked.
Evidence, not proof, so far: running the closure together with an 8-period scan
changes no class count across all five item 9 reproducers and 280 sampled
`kpow > 1` tuples. What is missing is either a sufficiency argument for depth 2
or a triggering case, and the design doc's brute-force oracle is the tool for
the second.

**Fix:** ~~add an explicit error/guard if a case falls into this branch so the
gap is loud rather than silent~~ — **DONE**, see "Now guarded" above. What
remains is to implement the extra-period class emission, which needs a
triggering case first; none has ever been exhibited, and the guard is now the
detector for one. Full design (doc §7 step 4, two-period PQa, triggering-case
construction, brute-force oracle):
[`lmm-extra-period-design.md`](lmm-extra-period-design.md). The live-path depth
question above needs no code change unless a triggering case is found; it needs
an argument or a counterexample.

**The old implementation does *not* help here — it has the identical hole.**
`~/src/diophantine-old/dio_lisp_helpers.lisp:184` reaches the same fork and
handles it the same way we do: when `r² − D·s² ≠ m` it multiplies the
representative by the fundamental solution of `x² − D·y² = −1`
(`min-pos-pell-values d -1`), which is precisely our `%pell_neg_unit` branch at
`diophantine_solver.mac:948`. And it wraps that in `(when sols ...)` — so when
the negative Pell equation has no solution, the old code also silently emits
nothing. Both implementations stop at the same place; the extra period still has
to be written from the design doc, not ported.

Worth reusing from the old repo regardless: `$dio_brute_force`
(`dio_lisp_helpers.lisp:103`) is a compiled exhaustive (x,y) search over a box,
which is the oracle the design doc asks for when constructing a triggering case.

## 2. Perfect-square-discriminant hyperbolic: linear terms and `a=0` unsupported — RESOLVED

**Resolved (2026-08-01).** Both guards are gone; both shapes solve. The two
cases are unified rather than written separately, which is the main departure
from [`perfect-square-linear-design.md`](perfect-square-linear-design.md):
`%factored_split(coeffs)` returns two integer linear forms and a constant with
`L1·L2 = C`, and `%hyperbolic_factored` then has exactly the two shapes it
always had — divisor enumeration when `C # 0`, union of lines when `C = 0`.

**The design doc's §2 (`a = 0`) is implemented as the same shape, not a
separate one.** The doc specified a polynomial division emitting a parametric
family `[x = −Q(t), y = t]` for its `ρ = 0` case. Clearing denominators gives
`b²·eqn = (b·y+d)(b²x+bcy+be−cd) + ρ`, so `ρ = 0` is "left factor = 0 OR right
factor = 0" — a union of two lines, exactly item 20's shape, routed through
`_solve_linear` like every other line in the library. Writing the doc's version
would have invented a second parametric output shape for the same geometry,
which is the thing the doc itself warns against three paragraphs earlier.

**Both identities were verified symbolically before any code was written**,
and one is stronger than the doc claims: `M1·M2 − C = 4a·k²·eqn` identically
under `k² = b²−4ac`, so for `a # 0` the relation is an **equivalence** for
integer points, not merely implied by the equation — a divisor pair cannot
produce a spurious point. For `a = 0`, `T·S + ρ = b²·eqn` identically. The
`a = 0` split is genuinely necessary: the `a # 0` construction divides by `2a`.

**Content reduction, and it is load-bearing for performance.** Each form is
divided by the gcd of its coefficients and `C` by the product of the two. Both
are sound because `g1 | L1(p)` and `g2 | L2(p)` at every integer point, so any
solution has `g1·g2 | C` — which also gives a free early exit: a non-integer
reduced `C` means **no integer solutions**, and callers test `integerp`.
Without it the general formula enumerates divisors of a constant `k²` times
larger than the old homogeneous code's, and `_all_divisors` is the O(√n) trial
loop of items 5 and 11 — so it would have been a `k`-fold **slowdown on cases
that already worked**. With it, `x²−y²=24` reduces to `(x−y)(x+y)=24`,
enumerating 24 where the old path enumerated 96.

**The dispatcher's shape test moved from `f = 0` to `C = 0`,** and that is a
correctness change, not a refactor: `f = 0` was only the homogeneous
specialization. `3x²+xy−x` factors as `x·(3x+y−1)` — it has `f = 0` *and*
linear terms — while an equation can equally have `f # 0` and still be a union
of lines. `%solve_hyperbolic` and `%hyperbolic_factored` both call
`%factored_split`, so the two tests cannot drift apart.

**One case the design doc did not anticipate: a line with no integer point.**
Item 20's homogeneous lines pass through the origin, so their constant term is
`0`, every gcd divides it, and the old code discarded `_solve_linear`'s
`[true, …]` flag as provably redundant. Affine lines are different — `2x+2y+1 = 0`
has no integer point — so a branch can drop out and the list can come back
short or **empty**. An empty list is filed under `'solutions` rather than
`'solution_form`, because `%answer_infinite_p` reads that key's presence as
"infinitely many", and pairing it with `soluble = false` would rebuild exactly
the self-contradictory struct item 10 found.

**`%answer_infinite_p` needed no new row**, contrary to what its own comment
anticipated: `C # 0` emits `'solutions` (finite, correct) and `C = 0` emits
`'solution_form` (infinite, correct), both already covered. No fourth shape was
introduced.

**A bug worth recording, because it is item 18's class in a new place.**
`lreduce(gcd, L)` silently computes the wrong thing: Maxima has an **option
variable** also named `gcd` (naming the algorithm, default `spmod`), so the
bare symbol evaluates to `spmod` and the fold uses that instead of the gcd
function. Nothing errors at the fold; the failure surfaced far away as an
unevaluable predicate inside `_all_divisors`. It must be written `lreduce('gcd,
L)`. Item 18 is about bare *data* symbols; this is the same hazard for a name
that is a function and a bound variable simultaneously, and item 5's file-wide
audit should look for others.

**Measured.** Over **14,250** perfect-square-Δ equations (`|a|,|b|,|c| ≤ 3`,
`|d|,|e|,|f| ≤ 2`, excluding the xy-only layout, brute-force box 14):
**0 errors raised, 0 emitted points or sampled family points off the curve, 0
brute-force points lost.** Every reproducer in the table below now solves.

**Tests:** `test_perfect_square_linear_item2`, covering §1 finite, §1 `C = 0`,
§2 finite, §2 `ρ = 0`, the homogeneous regression, and a trimmed in-suite
version of the sweep above. Note the oracle comparison is **directional** —
"solver = brute force" is the wrong assertion and fails on correct output,
because a box search cannot enumerate solutions outside its box. Measured:
`x²+10xy−11y²−12x−y−1` has the solution `(143,−12)` and `−2y²−xy−4y+2x−2` has
`(−49,20)`, both real and both outside a ±40 box. What the oracle asserts is
soundness plus in-box completeness; out-of-box solutions are covered by exact-set
pins. Suite: **702 passed, 0 failed** (675 before).

Item 20's two guard assertions, which pinned that these shapes *still raised*,
now pin that they solve.

The rest of this entry is the original report.

**Where:** `diophantine_solver.mac:1007` (`%hyperbolic_factored`), guards at
lines 1012 and 1016.

**Issue:** the perfect-square-discriminant (linearly factorable) hyperbolic
handler only covers the homogeneous case `d = e = 0`. It raises
`"perfect-square hyperbolic with linear terms not yet supported"` when `d ≠ 0`
or `e ≠ 0`, and `"...with a=0 not yet supported"` when `a = 0`. These currently
error (loudly, by design) rather than solve.

**Fix:** extend the factorization to handle non-zero linear terms (complete the
square / shift variables before factoring) and the `a = 0` layout. Full design
(SFFT identity `(2kU−g)(2kW+g) = 4k²h−g²`, `C=0` degenerate lines, `a=0`
linear-in-`x` reduction): [`perfect-square-linear-design.md`](perfect-square-linear-design.md).

**Reproducers** (each confirmed to raise the stated error, all in well under
0.03 s — these are the *loud* half of the perfect-square gap; the silent half
was item 20, the homogeneous `f = 0` case that returned `[]` instead of the
lines, now RESOLVED. Item 20's fix is the precedent this item should follow for
its own degenerate-lines output: `%hyperbolic_factored` already has an
`n = 0` branch emitting `_solve_linear` tags, `%answer_infinite_p`'s hyperbolic
row already covers a parametric `solution_form`, and `solution_set` already
renders one through `%lines_solution_set`):

| equation | `D` | error raised |
|---|---|---|
| `4x²−y²−x+y+1` | 16 | linear terms not yet supported |
| `x²+10xy−11y²−12x−y−1` | 144 | linear terms not yet supported |
| `3x²+xy−x` | 1 | linear terms not yet supported |
| `−2y²−xy−4y+2x−2` | 1 | linear terms not yet supported |
| `−x²+a·x−2` | 1 | `a=0` not yet supported |

The last row needs its intent stated, because it is easy to misread. `−x²+a·x−2`
is **not** a one-variable equation with a symbolic parameter: it is a genuine
two-unknown equation in `(a, x)`, written that way **deliberately, to attack the
solver's symbol hygiene** — `a` is the name the library uses everywhere for the
leading coefficient, so an equation whose *unknown* is called `a` will break any
place the code uses that symbol bare instead of quoting it. It belongs in this
item because `%auto_vars` orders the variables alphabetically, making `a` the
first unknown and the `x²` coefficient zero, which is exactly the `a = 0` layout
this item does not implement. But its *purpose* is **item 16**, and the family it
comes from (`d²−2e²−1`, `d·e−6`, `seed²+classes²−25`, …) is the adversarial set
that belongs there. Item 16 records what that family actually found.

## 3. Single-variable Diophantine equations unsupported (missing feature) — RESOLVED

**Resolved (2026-08-01).** All five reproducers below solve, and both
`solve_diophantine` and `classify_form` answer about one-variable equations
instead of erroring. Suite: **770 passed, 0 failed** (723 before).

**The design doc's parametric `0 = 0` case does not exist and cannot.** The doc
specifies an all-integers family `[v = t]` for `d = f = 0`. Measured: Maxima's
simplifier erases the variable from `0*x` and from `x-x` before this library
sees either — both arrive as the **atom `0`** — so an equation whose every
coefficient vanishes cannot present as one-variable at all. It presents as
*zero*-variable, which `%auto_vars` rejects, and that is exactly the doc's own
"degree 0 is malformed input, keep an error" rule. `%solve_single_var` therefore
has no all-integers branch and needs none; the `a = 0` branch may divide by `d`
unguarded for the same reason. This is also why both `%answer_infinite_p` rows
are **`false` unconditionally** — note that is the opposite of the two-variable
`linear` row, where a soluble equation is a whole lattice line.

**Two other departures, both to avoid a second convention for one slot.**
`%extract_coeffs_1var` returns the variable in a **list** (`[[a,d,f], [v]]`),
not bare as the doc wrote it, so `%classify_full`'s fourth slot and the struct's
`'variables` key hold a list on every path. And `'solutions` holds **one-element
tuples** (`[[2],[3]]`, not `[2,3]`), so it is a list of coordinate tuples
everywhere and `solution_set`'s walk over it is the same walk.

**Item 23's residual guard is applied to this layout too**, and it matters here
for a shape the two-variable guard never sees: `x^3-1` extracts `[0,0,-1]` — the
unsatisfiable `-1 = 0` — for an equation whose solution is `x = 1`. One route in
(`%classify_full` branches on variable count) means `solve_diophantine`,
`classify_form` and `test_solubility` all inherit the guard without repeating it.

**The one-variable path deliberately skips the local solubility test.**
`%solve_single_var` enumerates every root of a degree-≤2 polynomial exactly, so
a mod-p obstruction cannot narrow an already-complete answer — it could only
re-derive the same empty list and hand back a second, differently-shaped "no
solutions" struct for it. `19r−32` is the case that makes this visible: it has a
genuine obstruction mod 19, and the emitted `method` is `single_variable_roots`,
not `local_obstruction`. `test_solubility` still answers if asked directly
(`%local_test_1var_p`, a plain scan of the p residues), and both one-variable
types go through it — unlike the two-variable `linear` skip, since the scan is
the same three lines either way and is correct for both.

**One reordering in `print_solutions`, and it was a latent hard error.** The
clean-form clause now runs *before* the `assoc('recurrence, …)` lookup. `assoc`
requires every element of its second argument to have exactly two parts, and a
one-variable clean point is the **one-element** `[v = r]` — so the old order
raised a Maxima error on that shape rather than returning `false`. The
two-variable point `[v1 = a, v2 = b]` has two parts and merely answers `false`,
which is why the old order survived until now. The detailed-struct chain got a
one-variable clause too: without it that shape printed **nothing**, the if-chain
falling through to `false`, which is the signal the new assertion pins.

**Measured.** An exhaustive sweep of all **648** one-variable equations with
`|a|,|d|,|f| ≤ 4` (excluding `a = d = 0`, which has no variable) agrees
**exactly** with brute force. Unlike the two-variable sweeps this is a set
*equality*, not a directional check: a real root satisfies
`|x| ≤ (|d| + √(d²+4|af|))/(2|a|) ≤ 5` for `a ≠ 0` and `|f/d| ≤ 4` for the
linear rows, so a box of 20 provably contains every solution and the oracle
cannot be short.

**Tests:** `test_single_variable_item3` (47 assertions).

**Found while implementing, not fixed here: item 24** — two pre-existing
defects in `test_solubility`, both on the two-variable path as well.

The rest of this entry is the original report.

**Where:** `%auto_vars` (`diophantine_solver.mac:152`) hard-errors on anything
but exactly 2 variables.

**Issue:** one-variable equations — linear `d·x + f = 0` and quadratic
`a·x² + d·x + f = 0` — are rejected outright (`solve_diophantine(2*x - 6)` and
`solve_diophantine(x^2 - 5*x + 6)` both error), though they have clean finite
answers.

**Fix:** relax `%auto_vars` to accept 1 or 2 variables and dispatch a
single-variable solver (integer root of a linear/quadratic; divisibility and
perfect-square-discriminant tests; parametric `0 = 0` case). Full design
(detection/dispatch, solver cases, one-element `[v = r]` output shape, tests):
[`single-variable-design.md`](single-variable-design.md).

**Reproducers**, all confirmed to fail with `equation must have exactly 2
variables` — from both `solve_diophantine` *and* `classify_form`, so there is
currently no way to even ask the library what shape they are. They are a useful
acceptance set for the design doc because they cover every case it enumerates:

| equation | shape | expected answer |
|---|---|---|
| `2y+12` | linear, one variable | `[y = −6]` |
| `3p−12` | linear, one variable | `[p = 4]` |
| `19r−32` | linear, no integer root | `[]` |
| `(q−3)(q+5)` | quadratic, given factored | `[q = 3], [q = −5]` |
| `7x²−4x−3` | quadratic, non-square-free roots | `[x = 1]` (the other root, `−3/7`, is not an integer) |

Note the variable is not always `x`/`y`: `%auto_vars` already discovers the
symbol, so the single-variable path must carry the discovered name through to
the output rather than assume one.

## 4. Hand-rolled coefficient algebra where Maxima substitution would do (maintainability)

**Where:** pervasive, but the clearest instances are

- `%same_orbit` (`diophantine_solver.mac:1681`) — the backward-walk branch
  hand-computes the inverse of the automorph's 2×2 block (`xx : p[1] - K, yy :
  p[2] - L, p : [S*xx - Q*yy, -R*xx + P*yy]`) instead of calling
  `%invert_recurrence` (`diophantine_solver.mac:1244`), which now exists and
  computes exactly the same inverse for `%canonical_seed`. This instance is
  **removable** — swap the inline formula for a call to `%invert_recurrence`
  — but doing so is out of scope here; `%same_orbit` itself is slated for
  retirement once the differential oracle it serves is spent (see item 6).
- `%extract_coeffs` (`diophantine_solver.mac:161`) — pulls `d` and `e` out with
  `ratcoeff(eqn, v1) - b*v2`, i.e. it corrects for a known `ratcoeff` quirk by
  hand instead of asking Maxima for the coefficient it actually wants.
- ~~`%solve_elliptic` — for each candidate `x` it rebuilds
  `Δ_y = (b·x+e)² − 4c(a·x²+d·x+f)` from the six coefficients and applies the
  quadratic formula by hand (`y_num1`, `y_num2`, `y_den`), rather than
  substituting `v1 = x_val` into `eqn` and solving the residual quadratic.~~
  **GONE with item 13** — that loop is no longer Maxima code. It is
  `dio_elliptic.lisp`, where the hand-rolled arithmetic is the point rather
  than the problem: `subst` into `eqn` is precisely the interpreter round-trip
  that cost 11 s. This site is closed, and it is the one place in this item
  where the "prefer `subst` over rebuilding the form" rule is *inverted* — a
  compiled inner loop wants the coefficients, not the expression. The rest of
  the sites below are unaffected; none of them is a per-iteration hot path.
- `%hyperbolic_factored` (`diophantine_solver.mac:1007`) — inverts the 2×2 split
  system `2a·x+(b∓k)y = d1,d2` with hand-derived `ynum`/`xnum` numerators and
  divisibility checks, where `linsolve` on the two factor equations gives the
  same answer directly.
- `%parabolic_general` (`diophantine_solver.mac:682`) — hand-normalizes the sign
  of all six coefficients, then applies Cramer's rule to a 2×2 system as
  precomputed numerator triples (`qxA..qyC`) over the determinant `A2`.
- `%hyp_recurrence` (`diophantine_solver.mac:1066`) and `%cf_split`
  (`diophantine_solver.mac:1633`) — peel affine coefficients back out of an
  expression with `ratcoeff` + `subst(vars = 0)` after Maxima had just built it.

**Issue:** the six-coefficient vector is the library's spine, and that is fine
for *classification* (the discriminant genuinely needs `a,b,c`). But several
solvers keep working in coefficient space long after that: they destructure
`[a,b,c,d,e,f]`, re-derive an expression that Maxima could have produced by
substitution, and then invert it with hand-written algebra. Each such site is a
place where an algebraic slip is invisible (nothing cross-checks the rebuilt
form against `eqn`), where degenerate denominators must be guarded manually
(`y_den # 0`, `mod(..., 4*a)`, `A2 # 0`), and where the special-case guards of
items 2 and 3 above proliferate — the `a = 0` and `d,e ≠ 0` gaps exist precisely
because the algebra was inlined for one layout.

The codebase already has the target style in places: `%recover_from_UV`
(`diophantine_solver.mac:1053`) uses `linsolve` to invert the (U,V′) map,
`%hyp_recurrence` uses `linsolve` to fix the recurrence direction rather than
deriving it, `%parabolic_branch_check` (`diophantine_solver.mac:741`) verifies by
substituting into `eqn`, and `diophantine_instantiate_recurrence`
(Section L) explicitly delegates its arithmetic to `subst`.

**Fix:** survey the file for the pattern and convert case by case — the
sites above are a starting list, not a complete one. Prefer `subst` into the
original `eqn` over rebuilding the form, and `linsolve`/`solve` over hand-
inverted linear systems and quadratic formulas. Where coefficients are still
needed, extract them once in a way that does not need manual correction. This
is a behaviour-preserving refactor, so it should be done against the existing
suite (`test_diophantine_solver.mac`) with no expected-output changes; conversions
that *do* change output indicate a latent bug in the hand-rolled version and
should be reported, not absorbed. No design doc yet — the survey is step one.

## 5. Audit the whole file for non-idiomatic Maxima (maintainability)

**Where:** file-wide. Item 4 is one instance of this — the general principle is
broader: **we are sitting on a full computer algebra system, and should not be
hand-rolling what it already does.** Hand-written loops, hand-derived formulas
and hand-inverted algebra should be replaced by the Maxima primitive that does
the same job, unless there is a documented reason not to.

**Issue:** a first pass turns up these beyond the item-5 sites. Every
replacement listed was verified present in the installed Maxima (5.49, share
tree 5.46) — no package load required unless noted:

| Site | Currently | Idiomatic |
|---|---|---|
| ~~`_all_divisors`~~ | ~~trial-division `while i*i <= absn` loop~~ | **DONE** — now `sort(listify(divisors(abs(n))))` plus the ± pass. See the note below; this row turned out to be a performance fix, not a tidy-up |
| `%extended_gcd:49` | full Euclid loop with six state variables | `gcdex(a, b)` → `[u, v, g]` with `u·a + v·b = g`. **Use `gcdex`, not `igcdex`** — despite the name, `igcdex` is *not* builtin (it lives in `share/algebra/gcdex.mac` and needs `load("gcdex")`); `gcdex` needs no load and returns the same triple. `%crt_pair:797` already uses it |
| ~~`%integer_sqrt`~~ | ~~`floor(sqrt(n))`~~ | **DONE** — now `isqrt(n)`. `inrt(n, k)` remains the answer for higher roots if one is ever needed |
| ~~`%is_perfect_square`~~ | ~~sqrt-and-compare~~ | **DONE** — now `isqrt(n)^2 = n`, via `%integer_sqrt`. Its `n = 0` early return went too: `isqrt(0) = 0` makes the general path give `true` |
| `%legendre:96` | manual Euler-criterion computation | `jacobi(a, p)` |
| `%expr_symbols:130` | walks the expression and dedupes by hand | `listofvars(expr)` |
| `%mat_all_integer:1043` | nested `for r/for c` over a 3×3 | `every(integerp, flatten(args(Mx)))` |
| `%quadratic_int_roots:563` | quadratic formula by hand (`num`/`den`, divisibility checks) | `solve(...)` + `integerp` filter |
| ~~`%solve_elliptic:489`~~ | ~~`ceiling(min(float(root1), float(root2))) - 1`, widened by ±1 to absorb float rounding~~ | **DONE** — now exact integer arithmetic via `isqrt`, no float and no widening. This row was filed as a tidy-up and was a **silent wrong answer**; see below |
| `%issquare_mod_n:107` | scans every residue mod `n` | `%sqrt_mod(a, n) # []` — `%sqrt_mod` is now sub-linear (see [`modular-sqrt-design.md`](modular-sqrt-design.md)). Note `zn_nth_root` is **not** a valid replacement here: it is only correct for units, and this is called with non-units |
| loop at `242` | scans every residue mod `n` | same — route through `%sqrt_mod` rather than `zn_nth_root` |

**Explicitly out of scope: the continued-fraction machinery.** `%pqa:842` and
`%pell_classes:899` are *not* candidates. Maxima's `cf`/`cfdisrep`/`cfexpand`
were found inadequate for this library's needs and were deliberately replaced by
PQa and LMM; that is a settled decision, not an un-idiomatic leftover. Do not
reintroduce `cf` here. The "use the primitive" rule in this item applies where
the primitive is actually adequate — this is the documented exception.

Two caveats found while checking:

- `divisors(-60)` returns the *positive* divisors, so `_all_divisors`'s sign
  handling is still ours to write.
- **`return` inside a `for` inside a `block` exits only the loop, not the
  block.** A `return` that silently falls through to the rest of the block is a
  quiet wrong-answer bug, not an error. All four alternatives were tested against
  the installed Maxima (5.49); results:

  | mechanism | escapes `for`/`while`? | notes |
  |---|---|---|
  | `return(v)` | **no** | value becomes the loop's value, block continues |
  | `go(tag)` | **no** | errors with `do loop: 'go' not within 'block'`. Usable only for a jump with no loop in between, or *as* a loop (backward jump) — **not** an escape hatch |
  | bare `break` | **no** | not a loop keyword at all: `break` is the interactive-debugger *function*, and written bare it evaluates to the symbol and does nothing. The only mechanism here that fails with **no error and no effect** — `go` at least errors. Measured live in `test_solubility`, see item 24 (RESOLVED — that site now uses the `unless` row) |
  | `for … unless flag` / `for … while flag` | **yes**, that loop | `while`/`unless` are `do`-clauses combinable with `for …  in` and `for … thru`; needs one clause per nesting level |
  | `catch` / `throw` | **yes**, any depth | crosses function boundaries; independent of `error`/`errcatch` (a `catch` does *not* intercept `error`); a bare `throw` is a loud error |

  **A bare flag does not stop the loop — it only suppresses further effect.**
  Measured on a first-hit search over 8 elements hitting at the 3rd: plain flag
  runs **8** iterations, `unless flag` runs **3**. That makes the `%issquare_mod_n`
  row above worse than stated — it scans every residue even after the answer is
  known. `%issquare_mod_n:107`, `%local_test_p:230` and `%pell_classes:940` are
  each fixed by adding `unless found` to the loop header: **one line per site, no
  restructuring.** `%sqrt_mod:816`'s `dead` flag is the same pattern but harmless
  (few prime powers).

- **`prederror` defaults to `false`**, so a non-boolean predicate proceeds
  silently instead of erroring. Keep guards on `integerp`/`is()` rather than bare
  comparisons that could go symbolic.

### The `_all_divisors` row is DONE, and it was not a tidy-up

Filed under maintainability with the parenthetical "the ± pass still needs
writing", which undersold it: measured, this row was worth **four orders of
magnitude**.

| n | trial division (old) | `divisors` (new) |
|---|---|---|
| `10^12` | 2.39 s | ~0 |
| `2^40` | 2.57 s | ~0 |
| `10^14 + 31` (prime) | **24.17 s** | **0.001 s** |

The old loop is O(√n) and `_all_divisors` sits on the hot path of
`%solve_elliptic`, `%pell_classes` and `%hyperbolic_factored`, so this is item
11's neighbour rather than item 5's — the cost was simply never measured
because nothing in the suite reached a large enough constant. It does now:
`test_all_divisors` pins the 14-digit prime with a 1 s budget, and that
assertion **failed at 24.26 s before the change**.

Output is byte-identical: verified over every n in −400..400 plus `10^12`,
`2^40`, `735134400`, `10^9+7`, `6469693230` and their negatives. The ordering
is contract, not incidental — callers index into the list — so it is pinned
exactly rather than as a set.

Three things `divisors` does **not** do, all of which stayed ours and none of
which the original row mentioned beyond the sign:

- it returns a **set**, so `listify` is required;
- it **ignores the sign** (`divisors(-24)` is the positive divisors of 24);
- at **0** it returns an unevaluated *noun* rather than erring or giving an
  empty set, so the `n = 0` guard must come first and cannot be dropped.

`_all_divisors` had **no tests at all** before this, despite three callers on
hot paths. It has eight now. Two `endcons` accumulations went with it (item 15).

### The `isqrt` rows are DONE, and the measurement that justified them

`%integer_sqrt` and `%is_perfect_square` now use `isqrt`. The row above used to
say `floor(sqrt(n))` "goes through a float for large `n`", which was right about
the outcome and understated the mechanism. Measured (Maxima 5.49):

```
n = 10^26 - 1
floor(sqrt(n))        =>  floor(3*sqrt(11111111111111111111111111))   integerp: FALSE
isqrt(n)              =>  9999999999999                               exact
float(floor(sqrt(n))) =>  10^13   -- one MORE than the true root
```

So there were **two** failures, not one, and the first is the one that bites
first: past about `n = 10^26` Maxima cannot simplify the surd, so the result
stops being an integer at all. That matters because `%integer_sqrt` is not only
used on perfect squares — it is a **loop bound** in `%form_square_scales` and
the initial term of the `%pqa` continued fraction, and neither works with a
symbolic bound. Only when something forces the expression to a number does the
float path appear, and then it rounds the wrong way. A sweep of `10^k ± 1` for
k = 5..60 disagreed with `isqrt` in **131** places, the first at k = 13.

Two things worth carrying forward:

- **`%is_perfect_square` was already returning the right answers** on these
  inputs, and its new large-`n` assertions passed *before* the change as well
  as after. Not luck exactly, but not the comparison working either: a perfect
  square's `sqrt` always simplifies exactly, and on a non-square the symbolic
  form makes `is(s*s = n)` false — the correct answer via a comparison that
  never evaluated. Those rows are pins, not reproducers. Only the three
  `%integer_sqrt` assertions were red.
- **Reachability was gated behind item 11.** `D ≈ 10^26` means coefficients
  around `10^13`, and the O(√n) loop would make such a solve intractable long
  before the wrong root mattered. This was a latent defect, not a live wrong
  answer — which is why item 5 stays filed as maintainability.

  ⚠ **That last paragraph undersold this row by a factor of 33, and item 11's
  resolution is where it came out.** `%integer_sqrt` is the BOUND of
  `%form_square_scales`'s loop, and **Maxima re-evaluates a `for` bound on every
  iteration** — so `floor(sqrt(an))`, which stays a symbolic surd for large `n`,
  was re-simplified hundreds of thousands of times per call. Measured, same loop
  body and same `n = 367869727353`, only the bound differing: **46.8 s** with
  `floor(sqrt(an))` against **1.44 s** with `isqrt(an)`. So this row was not a
  latent defect gated behind item 11 — it was **the single largest performance
  fix in the file**, delivered silently on item 11's own hot path, and item 11's
  entire measurement table was taken before it and is stale by that factor.

  The correctness half of this hazard is recorded above (a symbolic bound is not
  an integer, so it does not bound). **The performance half — a symbolic loop
  bound is re-evaluated per iteration — is the part nobody wrote down**, and it
  is the more expensive one. Look for it wherever a `for … thru` bound is
  anything but a plain integer variable.

### The `%solve_elliptic` float-widening row is DONE, and it was a silent wrong answer

Filed as the mild one — "correctness-adjacent", the row where the code was
"genuinely less correct than the primitive". That undersold it the way the
`_all_divisors` row was undersold: **it was a live silent `[]` on the public
API**, item 10's and item 20's defect class in a third place.

The old code floated both roots of the discriminant parabola, took
`ceiling`/`floor`, and widened by ±1 to absorb the rounding. The reasoning
attached to it was sound — a wider range is harmless because every `x` is
re-verified — but its premise was never checked. **A double carries ~15–16
significant digits, so past roots of ~10¹⁶ the error exceeds 1 and no fixed
widening absorbs it.** Measured over 4,000 random `(quad_A, quad_B, quad_C)`
with `|quad_B|, quad_C ≤ 10¹⁸`: the float range failed to contain the exact
range **433 times**, overshooting by as much as 11.

**Reproducer**, and note what shape it had to have. A *wide* range at large
magnitude is not scannable anyway, so the reachable case is a **narrow range
far from the origin** — both roots ≈ 10¹⁷ and half a unit apart, so exactly one
integer `x` is admissible and the float bounds miss it completely:

```
x² + y² − (2·10¹⁷+10)x + y + (10³⁴+10¹⁸+25) = 0
  exact bounds  [10¹⁷+5, 10¹⁷+5]      float bounds  [10¹⁷−1, 10¹⁷+1]
  solutions     (10¹⁷+5, 0) and (10¹⁷+5, −1), both verified by substitution
  old answer    []
```

The fix is exact integer arithmetic, which is what the row asked for — though
**not by the route it proposed.** The row said to "keep the surds exact and let
`ceiling`/`floor` work on the algebraic value". `isqrt` is better: with
`M = −2·quad_A > 0` and `s = isqrt(disc_quad)`, `ceiling((quad_B−s)/M)` and
`floor((quad_B+s)/M)` are the true ceiling and floor, because an integer lying
between the true bound and the computed one would need `k·M` strictly between
two consecutive integers. Perfect-square `disc_quad` is the equality case and
needs no branch. `ceiling`/`floor` of an exact rational were always exact in
Maxima — **only the `float()` ever made them approximate**, so no cleverness
about algebraic values is required.

This is the third row in this item where `isqrt` was the answer, after
`%integer_sqrt` and `%is_perfect_square`. **The pattern is worth naming: every
place this file reached for a float to get an integer was wrong**, and the two
that looked like tidy-ups were the two that were losing answers.

**Measured, because removing the ±1 NARROWS the scanned range and that is the
direction that can lose solutions.** Over **35,750** elliptic equations
(`|a|,|b|,|c| ≤ 3` with `Δ < 0`, `|d|,|e| ≤ 2`, `|f| ≤ 6`), checked against
`dio_points` over a box of 30: **0 in-box oracle points lost, 0 emitted points
off the curve.** The check is directional — a box cannot enumerate solutions
outside itself, and this item's own reproducer has its solutions at 10¹⁷ — so
it asserts soundness plus in-box completeness, with the out-of-box case pinned
exactly by `test_elliptic_bounds_item5`.

**Tests:** `test_elliptic_bounds_item5` (4 assertions), which pins the two
solutions by substitution *first* so the expected values do not come from the
solver being tested.

#### Centring the ellipse first: considered, measured, REFUTED

The natural alternative — translate the ellipse to the origin so the bound
arithmetic never sees large magnitudes, and float would be safe again. It is
sound geometry and it buys nothing. Recorded so nobody re-derives it.

The exact centre is **rational, not integer**: it solves
`[[2a,b],[b,2c]]·(x,y) = (−d,−e)`, so its denominator divides `4ac−b² = −Δ`.
For the reproducer above it is exactly `(10¹⁷+5, −1/2)` — and that half is not
incidental, the two solutions sit at `y = 0` and `y = −1` straddling a centre no
lattice point occupies. So one can only translate to the *nearest* lattice
point, which is still fine: an integer translation is a bijection of ℤ².

Done idiomatically that is three lines with no coefficient algebra at all — the
centre is where both partials vanish, and `subst` does the move:

```maxima
centre(eqn, vars)  := linsolve([diff(eqn,vars[1])=0, diff(eqn,vars[2])=0], vars)
shift_by(eqn,v,mn) := expand(subst([v[1]=v[1]+mn[1], v[2]=v[2]+mn[2]], eqn))
```

**Measured, and the scan width is the whole point:**

| equation | range before | range after | width (both) | solve before/after |
|---|---|---|---|---|
| dense elliptic | `[−2666, 0]` | `[−1333, 1333]` | **2667** | 0.009 / 0.010 s |
| item 13 large-`\|f\|` | `[−829135, 829135]` | unchanged | **1658271** | 0.037 / 0.038 s |
| radius-½ circle at 10¹⁷ | `[10¹⁷+5, 10¹⁷+5]` | `[0, 0]` | **1** | 0.010 / 0.009 s |

**The width is identical every time, and it has to be**: translation is an
isometry of ℤ², so the number of admissible `x` is a geometric invariant of the
ellipse. Centring moves the interval, it cannot shorten it. No speedup, in
theory or on the clock.

**It does not even reliably shrink the coefficients**, which was the other
hoped-for benefit. `f` goes `10³⁴ → 0` on the circle, but `96 → 131760` on the
dense elliptic — **1372× bigger**. Centring replaces "how far the ellipse is
from the origin" with "how big the ellipse is", and only the first of those was
ever large in the pathological case. Item 13's large-`|f|` case has `d = e = 0`,
so it is *already* centred and the transform is the identity.

What centring would genuinely have done is prevent the float bug, by keeping
the bound arithmetic small. But `isqrt` already does that **exactly and
unconditionally**, in fewer lines, without adding a shift-back contract on
every emitted solution — and a shift-back is precisely the kind of bookkeeping
whose failure mode is a silent wrong answer, which is the defect class this
file exists to track.

**Fix (remaining rows):** go over the file case by case and replace
hand-computation with the Maxima primitive. Same discipline as item 4:
behaviour-preserving, run against `test_diophantine_solver.mac`, and any
conversion that changes output means the hand-rolled version had a latent bug —
report it rather than silently adopting the new answer. With the `isqrt` and
float-widening rows done, the remaining rows are the genuinely cosmetic ones
(`%extended_gcd` → `gcdex`, `%legendre` → `jacobi`, `%expr_symbols` →
`listofvars`, `%mat_all_integer` → `every`) plus the three `unless found`
early-exit one-liners, which are the only remaining rows with a measurable
effect.

## 6. Hyperbolic orbit walk blows up when the fundamental unit is large (performance) — RESOLVED

**Resolved** by the Legendre transform + modular-quadratic-class rewrite
(`docs/superpowers/specs/2026-07-25-hyperbolic-legendre-congruence-design.md`,
implemented per `docs/superpowers/plans/2026-07-25-hyperbolic-legendre-impl.md`).
`%solve_hyperbolic` now dispatches to `%solve_hyperbolic_legendre`
(`diophantine_solver.mac:1385`), which is exactly the "stronger of the two
available fixes" described below: it replaces the O(m) orbit walk with the
congruence solve `%form_class_roots` sketches, testing integrality once per
candidate seed instead of once per orbit step. The 149-case
(`5x²−13xy+y²−4x−4y−15`) now completes **well under the suite's 2 s budget**
(`test_hyperbolic_differential`, `test_diophantine_solver.mac:1786`), against
the old path's 6.5-minute non-completion. The old orbit-walk path is retained,
unreachable from the dispatcher, as `%solve_hyperbolic_old_path` — the
differential oracle (`test_hyperbolic_differential`) that proves the new
path drops no solution the old one found. Retiring that old path (and the
helpers it alone still uses — `%reduce_to_pell`, `%recover_from_UV`,
`%same_orbit`, `%pell_solve`, `%pell_classes`, `%hyp_recurrence`,
`%mat_all_integer`) is an explicit follow-up, not done here.

**Where (original bug):** the orbit walk in `%solve_hyperbolic` (`diophantine_solver.mac:1157`,
the `while done = false and g <= m + 2` loop), and `%recover_from_UV`
(`diophantine_solver.mac:1053`) called once per step.

**Reported case:** `y² − 13xy − 4y + 5x² − 4x − 15`.

| | time |
|---|---|
| this solver | **did not finish** (killed at 6.5 min) |
| `~/src/diophantine-old` (`diophantine_solve`) | **0.29 s** |

The old solver returns a parametric closed form in `%n`, leaving the unit power
`(25801741449 + 2113761020·√149)^(2n)` **unexpanded**. That is the whole
difference: it never evaluates the orbit numerically.

**Issue — it is not the Pell machinery.** Coefficients are
`[a,b,c,d,e,f] = [5,−13,1,−4,−4,−15]`, `D = 149`, and the reduced Pell equation
is `U² − 149·V² = −154480`. A single `%pell_classes(149, -154480)` call takes
**0.023 s** and returns 12 classes, so class enumeration is fine. The cost is
downstream, and it is a bignum blowup:

- `D = 149` has a large fundamental unit, `(u₁, v₁) = (25801741449, 2113761020)`.
- `m = |2D·4a| / gcd(2D, 4a) = 2980`, so the walk runs up to **2982 steps** per
  class per sign — 12 classes × 2 signs = **24 walks**.
- Each step does `U := u₁U + D·v₁V`, multiplying magnitude by ~5·10¹⁰, i.e.
  **~10.7 decimal digits per step**. Measured: `U` has 2143 digits after 200
  steps; extrapolated to step 2982 it has **~31,945 digits**.
- `%recover_from_UV` — which calls `linsolve` — runs on those numbers at *every*
  step of *every* walk.

So the work is ~24 × 2982 symbolic solves on integers averaging tens of
thousands of digits. The loop bound itself is correct (the comment's periodicity
argument holds); what is wrong is carrying full-precision `U, V` through it.

**Also: `%pell_classes` is recomputed.** Tracing shows `%pell_classes(149,
-154480)` called at least 6 times with identical arguments during one solve.
Cheap here (0.023 s) but pure waste, and it suggests the caller re-enters a
phase it should have cached.

**Fix (direction, not yet designed):** integrality of the lift depends only on
`(U, V) mod m` — that is the loop's own stated invariant. So walk the *reduced*
state `[mod(U,m), mod(V,m)]` to find which step indices `g` yield an integral
lift, and reconstruct full-precision `U, V` only for the seed actually emitted
(one per class, not one per step). That keeps every intermediate bounded by `m`
and drops `%recover_from_UV` from ~2982 calls per walk to ~1. Memoize
`%pell_classes` while there.

> **This is the weaker of the two available fixes.** It bounds the arithmetic but
> keeps the O(m) scan. Alpertron eliminates the scan entirely: the Legendre
> transform `Dx = X+α, Dy = Y+β` turns the divisibility condition into a modulus,
> and the classes become the roots of `a·T² + b·T + c ≡ 0 (mod n)` — a congruence
> solve, which `%sqrt_mod` already does sub-linearly. Integrality is then tested
> once per candidate seed (8 times for this equation) instead of once per orbit
> step (24 × 2982). Worked numbers for this equation, and the reason the two
> fixes are not independent, are in
> [`hyperbolic-interesting-details.md`](hyperbolic-interesting-details.md) §8.
>
> Note also that the large unit quoted above is itself partly self-inflicted:
> `(25801741449, 2113761020)` is the **cube** of the true form automorph
> `(3723, 305)/2`, so the measured ~10.7 digits/step should be ~3.6 (§3–§4 there).

Worth checking whether the old solver's fully-symbolic strategy — return
`(u₁ + v₁√D)^n` unexpanded and let `diophantine_instantiate_recurrence` expand
on demand — is the better shape overall, since Section L already exists to
instantiate closed forms.

**Test to add:** this equation with a wall-clock budget, plus a small-unit
hyperbolic to pin that the reduction did not change results. Note the suite has
no large-fundamental-unit case today, which is why this never showed up.

## 7. Wrong automorph inflates the class count; Section L cannot walk backward — RESOLVED

**Resolved** by the Legendre/congruence rewrite. All three numbered bugs below
are fixed, and the statement of them is kept because the measurements are what
justified the rewrite:

1. The automorph now comes from `%pell_unit_4` (`t² − Du² = 4`) via
   `%form_automorph`, not from `_pell_fundamental`'s `=1` unit. Spec case 2 emits
   2 classes and the regression anchor 1, both correct.
2. The squaring response to a non-integral shift is gone: `%form_automorph` walks
   the `(r,s)` → `(−r,−s)` → next-power ladder and returns the rung index as
   `automorph_power`. Spec case 10 (`D=28`) still needs rung 2 and is pinned as
   the guard proving the ladder cannot be short-circuited.
3. `diophantine_instantiate_recurrence` walks backward as well as forward and
   reaches all 11 of the anchor's smallest solutions from one canonical
   orbit-minimal seed.

⚠️ **This does not mean the class contract was clean in general at the time.**
Two further instances of the same "walks a proper subgroup" defect class
surfaced after this item was written: **item 8** (non-primitive forms took the
automorph from `D` rather than `D/gcd(a,b,c)²`) and **item 9** (non-primitive
forms with `automorph_power > 1` could drop an entire class) — **both are now
resolved.**

**Where:** `_pell_fundamental` (`diophantine_solver.mac:394`) and the
integrality k-loop in `%hyp_recurrence` (`diophantine_solver.mac:1066`);
`diophantine_instantiate_recurrence` (Section L).

**Issue (two bugs, both measured):**

1. The recurrence is built from the Pell unit of `t² − Du² = 1`, but the form
   automorph is the fundamental solution of `r² + b·r·s + a·c·s² = 1`
   (⟺ `t² − Du² = 4`). The `=1` unit is a **power** of it — ×2, ×3 or, combined
   with the k-loop squaring below, ×6 — so the solver walks a proper subgroup and
   emits that many redundant classes. Spec case 2 reports 4 classes where 2
   exist; the regression anchor reports 6 where 1 exists.
2. The k-loop responds to a non-integral affine shift by **squaring** the map.
   Alpertron's documented ladder is `(r,s)` → `(−r,−s)` → second automorph;
   negating is free and usually sufficient. Squaring from an already-inflated
   base is where the anchor's ×6 comes from.
3. `diophantine_instantiate_recurrence` is forward-only, but seeds sit
   *mid*-orbit and orbits are bi-infinite, so it reaches only 7 of the anchor's
   11 smallest solutions. (`diophantine_instantiate_closed_form` does support
   `n<0` and reaches all 11, but it needs `solve_rec` and returns radicals.)
   **Collapsing to minimal seeds narrows the recurrence path to 6 of 11**, since
   today's redundant seeds accidentally buy backward coverage — so negative-index
   support belongs with fixes 1 and 2, not after them.

Do not assume shift-integrality always permits the fundamental automorph: spec
case 10 (`D=28`) genuinely requires the second automorph, and that case is the
proof the ladder cannot be short-circuited.

**Fix:** derive the automorph from `t² − Du² = 4` (reachable via `%pqa(1,2,D)`
for odd `D`, squaring a norm-`−4` hit; `2×` the `=1` unit otherwise), walk the
sign/power ladder for shift integrality, emit one canonical minimal seed per
orbit, and add negative-index support to Section L. Full measurements, the
overshoot table by `D`, the §6.4 shift formula verified against Alpertron's
published output, and the affected-spec-case table:
[`hyperbolic-interesting-details.md`](hyperbolic-interesting-details.md).

## Related (already documented separately)

- **Verified findings on seeds, recurrences and orbits** — measurements behind
  items 6 and 7, including why Alpertron's "two recurrences" are one recurrence
  and its inverse:
  [`hyperbolic-interesting-details.md`](hyperbolic-interesting-details.md).
- **Bare-symbol `assoc`-key dynamic-scope hazard** in `%solve_hyperbolic` /
  `%solve_diophantine_full` —
  [`bare-symbol-assoc-key-cleanup.md`](bare-symbol-assoc-key-cleanup.md).
  **RESOLVED as vector A of item 16.** That doc's analysis was correct as far as
  it went but incomplete in two ways, both recorded in item 16: it counted only
  the `assoc` *reads* and not the equally-bare keys on the construction side
  (fixing only the reads makes things worse, not better), and its claim that
  "the newer Section L instantiation functions were checked against this pattern
  and are safe" was false as written — they were safe against *that* pattern but
  not against vector B, the `subvar` capture on the equation's own variables.

## 8. Non-primitive forms get a power of the automorph, inflating the class count — RESOLVED

**Resolved** by moving the automorph's unit and matrix to the **primitive** form
while leaving the affine shift on the **original** coefficients
(`%form_automorph`, `diophantine_solver.mac:1351`; the coefficient half of the
content reduction now runs before stage 5 in `%solve_hyperbolic_legendre`).
The three pieces come apart as follows, and getting them apart is the whole fix:

- **Matrix and unit → primitive.** `%form_automorph` computes
  `cg = gcd(a,b,c)`, `(fa,fb,fc) = (a,b,c)/cg`, `fD = D/cg²` itself and builds
  `P=r, Q=−fc·s, R=fa·s, S=r+fb·s` from `r=(t−fb·u)/2, s=u` with
  `t²−fD·u²=4`.
- **Shift → original.** The shift is `(I−M)·x₀` with `x₀ = −A⁻¹(d,e)` the
  ORIGINAL conic's centre, so `A = [[2a,b],[b,2c]]` must be the original.
  Because `%form_shift` rebuilds `M`'s entries from the `a,b,c` it is passed, it
  must be handed the **original-parametrisation** pair `(r, s/cg)` — not `(r,s)`.
  That `s/cg` is half-integral for `cg > 1` and that is harmless: only `K` and
  `L` are integrality-tested, and `−c·(s/cg) = −fc·s`, `a·(s/cg) = fa·s`,
  `r+b·(s/cg) = r+fb·s` are all integers, so the matrix is integral either way.
- **`automorph = [r,s]` → primitive**, and `automorph_power` now counts powers
  of the form's true fundamental automorph. Reading `s` back off the matrix
  therefore divides by `fa`, not `a`.

`kbound` is now multiplied by the subgroup index `[⟨ε_fD⟩:⟨ε_D⟩]`, so
`%automorph_kbound = 4` keeps the ε_D scale its 88,040-tuple measurement was
taken on. This is not cosmetic: refining the ladder to ε_fD rungs against a flat
`kbound = 4` **exhausts** on 220 of 2,376 non-primitive tuples over
`|a|,|b|,|c| ≤ 8` — a loud error where the buggy code returned an over-large but
usable automorph. The index is measured at ≤ 1.5·cg over 10,740 (cg ≤ 24,
primitive form) pairs; `cg = 1` forces index 1, so primitive forms are
bit-for-bit unchanged, including
`%form_automorph(1,0,-7,3,-2,28,4)`'s `automorph_power = 2`.

**Measured effect.** `−2x²−2xy+2y²+2 = 0`: 6 classes → **2**;
`−4x²−4xy+2y²−2 = 0`: 4 → **2**; `−2x²−2xy+2y²+2x−2y−4 = 0` (non-primitive
*with* `d,e ≠ 0`): 6 → **2**. Across the sweep grid's 48 non-primitive
equations, the four that emitted orbit-duplicates now emit the right count and
every other equation's matrix, shift and seeds are byte-identical — only
`automorph_power`'s label changes, from ε_D rungs to ε_fD rungs.

**Bonus: it also recovered lost solutions.** Over a 3,480-equation scan
(`|a|,|c| ≤ 6`, `|b| ≤ 6`, five `(d,e,f)` triples, box 120) the number of
equations losing a brute-force point fell from **9 to 4**, all of them
non-primitive, and the post-fix lossy set is a strict subset of the pre-fix one.
The residual 4 are a *different* defect — see item 9.

**Test:** `test_legendre_non_primitive` (`test_diophantine_solver.mac:1806`).
Its load-bearing assertion is a **minimality** check, not distinctness:
distinctness under the emitted `Pm` passes even on the buggy code, because the
class list is built by canonicalising under `Pm` and deduping, so a too-large
`Pm` makes over-split classes look distinct by construction. The minimality check
enumerates every integral affine automorph independently with
`%tst_affine_automorphs` — scanning `s` and testing `fD·s²+4` for squareness
rather than walking powers of a unit, which is exactly what makes it see the
rungs the buggy ladder skipped — and asserts the emitted `|s|` is the least one,
plus that the emitted `(Pm,sh)` pair is reproduced by a from-scratch solve of
`A·k = (M⁻ᵀ−I)(d,e)`. On the pre-fix library the suite reports **435 passed, 9
failed**; after, **444 passed, 0 failed**.

The rest of this entry is the original report, kept for the derivation.

### Original report

`%solve_hyperbolic_legendre` divides the homogenized form through by its content
`cg = gcd(a,b,c)` (added to fix the `%form_unimodular_sub` exhaustion error), but
still takes the automorph from `%pell_unit_4(D)` rather than
`%pell_unit_4(D/cg²)`.

Scaling a form does not change its automorphism group, but it does change the
group's *parametrisation*: the matrix built from `(t,u)` with `t²−Du²=4` equals
the one built from `(t, cg·u)` with `t²−(D/cg²)u'²=4`. So anchoring on the
original `D` reaches only the elements whose `u'` is divisible by `cg`. Whenever
the fundamental solution of `t²−(D/cg²)u²=4` has `cg ∤ u`, the emitted recurrence
is a proper **power** of the form's fundamental automorph.

That is exactly item 7's defect — walking a proper subgroup and emitting
redundant classes — recurring for non-primitive forms. It is also the **fourth**
occurrence in this codebase of the same `D`-versus-scaled-`D` slip (after
`alpertron-methods.md` §8's `C = −D/4`, `%pell_unit_4`'s `D ≡ 0 mod 4` branch,
and the `t²−Du²=1`-vs-`=4` unit itself). Treat it as this project's signature
failure mode.

### Reproducer

`−2x² − 2xy + 2y² + 2 = 0` (`cg = 2`, `D = 20`, `D/cg² = 5`) emitted **6 classes**
where 2 suffice:

```
%pell_unit_4(20) = [18,4]   ->  emitted Pm = [[13,-8],[-8,5]]
%pell_unit_4(5)  = [3,1]    ->  M' = [[2,-1],[-1,1]],  M'^3 = Pm
```

(The index is 3, not 2: `(18,4)` in the original parametrisation is `(18,8)` in
the primitive one, and `ε₅ = (3,1)` cubes to `(18,8)` — `ε₅² = (7,3)` has odd
`u'`, so it is not reachable from `D = 20`.)

`M'` is an integral automorph of the form, and it collapses four of the six
emitted seeds: `[1,1]→[1,0]`, `[-1,-1]→[-1,0]`, `[1,0]→[2,-1]`, `[-1,0]→[-2,1]`.
`−4x² − 4xy + 2y² − 2 = 0` emitted 4 classes where 2 suffice (index 2, the same
way).

Measured over the 576-equation sweep grid: of the 48 non-primitive equations,
**24** admit a strictly smaller integral affine automorph and **4** demonstrably
emit orbit-duplicate classes.

### Why no test catches it

No solutions are lost — a subgroup over-classes, it never under-covers — so
`test_hyperbolic_sweep` (which asserts brute-force coverage) stays green. The
`legendre classes are pairwise orbit-distinct` check tests each class against its
*own* emitted `Pm`, which is precisely the too-large matrix, and all five of its
equations are primitive anyway.

This is the same blind spot item 7 records: **a count assertion cannot tell
correct from consistently wrong.**

### Fix direction

Base the ladder on `%pell_unit_4(D/cg²)` with the primitive form's matrix
parametrisation, keeping `%form_shift` on the original `a,b,c,d,e` (the shift
derivation `t = A⁻¹(M⁻ᵀ−I)L` genuinely needs the original `A`). Decide what the
emitted `automorph = [r,s]` should report: the true generator has `s = u'/cg`,
half-integral in the original coordinates, so it should report the primitive
form's `(r',s')` — the *matrix* stays integral either way.

Add a regression test asserting pairwise orbit-distinctness for a non-primitive
equation such as `[-2,-2,2,0,0,2]`. Until this lands, `alpertron-methods.md` §8's
"This is FIXED" and `_pell_fundamental`'s header are true only for primitive
forms.

*(Retrospect on the fix direction above: "asserting pairwise orbit-distinctness"
was the wrong test to reach for — it passes on the buggy code. See the RESOLVED
note at the top of this item. Since the fix landed,
`alpertron-methods.md` §8's "This is FIXED" and `_pell_fundamental`'s header hold
for non-primitive forms too.)*

## 9. Non-primitive forms with `automorph_power > 1` can lose a whole class — RESOLVED

**Resolved** by the sub-orbit closure
(`docs/superpowers/specs/2026-08-01-item9-suborbit-closure-design.md`,
implemented per
`docs/superpowers/plans/2026-08-01-item9-suborbit-closure-impl.md`).
`%solve_hyperbolic_legendre` now calls `%form_coset_closure(raw, M0, kpow)`
between seed accumulation and the lift gate, where `M0` is `%form_automorph`'s
new fourth return value — the form's fundamental matrix automorph.

The lift gate is invariant under `⟨Pm⟩`, which has index **`2·kpow`** in
`⟨±M0⟩` — not under `⟨±M0⟩`, and not under `−I` either, since the gate keeps
`(X+α)/sc` and `(Y+β)/sc` integral and that survives negation only when
`sc | 2α` and `sc | 2β` (false on all five reproducers: `[-6,-6,6,2,-2,-4]` has
`α = 12, β = 36, sc = 180`). So each orbit splits into `2·kpow` cosets, with
transversal `±M0^j` for `j = 0 … kpow−1`, and `%form_norm1_seeds` returned
whichever ones its two-period PQa scan reached.

**Both halves of the transversal are load-bearing.** The closure's `j`-walk
supplies the `kpow` **power** cosets; the `kpow` **sign** cosets come from
`%form_norm1_seeds`' pre-existing negation append (its SIGN CLOSURE note),
which every seed rung preserves because each maps seeds linearly. Deleting that
append as "now redundant" would silently reopen this item for half the cosets —
measured, with the closure in place and the append removed, **66 of 464** sweep
tuples change class count, **37** of them with `kpow > 1`; `[3,3,-4,1,1,0]`
(`kpow = 2`) falls from 3 classes to **0**, a silent `solutions = []`.

The closure is sound by construction (`M0` preserves the form value, so it only
ever adds genuine candidates and the gate still decides) and bounded by
construction (`kpow−1` 2×2 multiplies per seed), and it is a **no-op when
`kpow = 1`**. That is *not* a statement about primitivity: spec case 10
(`[1,0,-7,3,-2]`, `D = 28`) is primitive with `kpow = 2`, is in the pinned
corpus, and the closure runs on it — it changes nothing there **by
measurement**, not by construction. The mechanism depends only on `kpow`.

**`kpow` is exactly the modulus, and that is provable.** If a class had an
accepted point `p` and `M0^j·p` (`0 < j < kpow`) were accepted too, then the
affine map `T_j(x) = M0^j·x + (I−M0^j)·x₀` (with `x₀ = −A⁻¹(d,e)` the conic's
centre, and `α/sc = x₀` by construction of the homogenisation) would carry an
integral solution to an integral solution, so its shift `(I−M0^j)·x₀` — a
difference of integral vectors — would be integral. But the ladder reached rung
`kpow` precisely because `%form_shift` returned `false` at every rung below it.
Contradiction. This is stronger than the 8-period measurement below, which
speaks only to depth.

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
it. This item was the placeholder for that question while it was open; since it
is now RESOLVED, the question has been written into **item 1** explicitly, as
"the live path's class-enumeration depth" — item 1's stub itself is reachable
only from `%solve_hyperbolic_old_path`, so without that addition no open item
would own the *live* path's depth risk.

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

**Where:** `%form_norm1_seeds` (`diophantine_solver.mac:1196`), the
`%pqa_periods(…, D, 2)` scan depth, interacting with the lift gate in
`%solve_hyperbolic_legendre`.

**Issue.** For each class of the homogeneous form, `%form_norm1_seeds` returns
*whichever* representatives two PQa periods happen to reach. The lift gate then
keeps the ones satisfying `X ≡ α`, `Y ≡ β (mod sc)`. That is sound only when the
lift congruence is invariant along the class's automorph orbit — which holds
exactly when `automorph_power = 1`, because the ladder's power `k` is precisely
the least power whose affine shift is integral, i.e. the least power that
preserves the lifted lattice. When `k > 1` the class's orbit splits into `k`
sub-orbits and only some of them satisfy the congruence, so if the returned
representatives all land in the wrong sub-orbits the entire class is dropped.
No error is raised; the solver simply reports fewer classes, or `infinite_p =
false, solutions = []` for an equation that has infinitely many solutions.

### Reproducers

Over a 3,480-equation scan (`|a|,|c| ≤ 6`, `|b| ≤ 6`, `(d,e,f)` in
`{(2,−2,−4), (2,−2,−2), (1,1,0), (1,−2,−3), (0,0,−1)}`, box 120), exactly four
equations lose a brute-force point, all non-primitive and all with `k > 1`:

| equation | `cg` | `k` | classes | lost points |
|---|---|---|---|---|
| `[-6,-6,6,2,-2,-4]` | 6 | 4 | 1 (should be 2) | `[-19,12] [0,1] [16,26]` |
| `[-4,4,4,1,-2,-3]`  | 4 | 6 | 1 (should be 2) | `[-51,83] [1,1]` |
| `[-3,-6,6,1,1,0]`   | 3 | 6 | **0** — claims `infinite_p = false` | `[0,0]` |
| `[3,6,-6,1,1,0]`    | 3 | 6 | **0** — claims `infinite_p = false` | `[0,0]` |

The last two are the worst shape of this defect: a soluble equation reported
insoluble.

**Fifth reproducer, found later and much larger than the grid ones:**

```
26x² − 91xy − 26y² − 58x − 59y − 71 = 0     cg = 13,  D = 10985,  D/cg² = 65,  k = 13
```

It emits **1 class** (seed `[−2,−1]`) where **2** exist. The missing class
contains `[4611818748, 1224735049]` and
`[−487959346597421219678, 1837442362285426324051]` — both verified to satisfy
the equation exactly, and neither reachable from `[−2,−1]` in either direction
along the emitted recurrence. This one matters more than the grid four for three
reasons: its content `cg = 13` and ladder power `k = 13` are far outside anything
the sweep grid can generate; the lost points are astronomically large, so **no
brute-force oracle will ever find them** and the defect is invisible to every
box-search test in the suite; and it is a natural-looking equation with small
coefficients, which is a warning about how ordinary the triggering shape is.

### Diagnosis, confirmed experimentally

Changing the single literal `2` to `8` in `%form_norm1_seeds`'s
`%pqa_periods(expansion[1], expansion[2], D, 2)`
(`diophantine_solver.mac:1216`) makes **all four** grid reproducers emit the
right class count and lose nothing. Re-run on the fifth reproducer above, the
same one-character change makes it emit both classes, with
`[4611818748, 1224735049]` as the second seed. That is the proof that the defect
is seed *enumeration depth*, not the automorph, the content reduction, or the
lift — and the fifth reproducer extends the proof from `k ∈ {4,6}` to `k = 13`.

### Why the suite does not catch it

None of the four reproducers is in the 576-equation grid `test_hyperbolic_sweep`
sweeps at all. That grid holds `|a|,|c| ≤ 3` and `|b| ≤ 3`; the four reproducers
need `|a| = 6` (`[-6,-6,6,2,-2,-4]`), `|b| = 4` (`[-4,4,4,1,-2,-3]`), or
`|b| = 6` (both `[±3,±6,∓6,1,1,0]` cases) — each one is outside the grid on at
least one coefficient. So the sweep's greenness is not evidence about this
defect in either direction; the grid simply never generates these equations.

**The earlier claim in this section — that the grid "contains no non-primitive
equation reaching `k > 1`" — was checked directly and is false.** Of the grid's
48 non-primitive equations, **17 have `automorph_power > 1`**: six with
`cg = 3, k = 4` (`[-3,-3,3,1,1,0]`, `[-3,-3,3,-2,1,1]`, `[-3,3,3,1,1,0]`,
`[3,-3,-3,1,1,0]`, `[3,-3,-3,1,-2,-3]`, `[3,3,-3,1,1,0]`) and ten with
`cg = 2, k = 3` (the `[±2,±2,∓2,·,·,·]` rows across the `(d,e,f)` triples).
**All 17 pass** — the sweep loses no point and reports no error on any of them.
So "content > 1 AND `k > 1` AND `d` or `e ≠ 0`" is **not** the discriminating
condition for this defect: whether a class actually gets dropped depends on
which sub-orbit the `%pqa_periods` representatives land in relative to the
congruence-invariant subgroup, a property this analysis does not characterise.
The only thing established is the negative fact above — the four known
reproducers are simply absent from the grid, which is why the grid's
greenness says nothing either way about this defect.

### Fix direction

Deepening the PQa scan to 8 periods is a *symptom* fix with an unknown
sufficient depth — it was not shipped. What landed instead is the structural
fix: make the candidate set closed under the primitive form's automorph before
the lift gate runs: for each class representative, also push `M₀^j · rep` for
`j = 1 … k−1` (with `M₀` the fundamental matrix automorph and `k` the ladder
power), so every sub-orbit of the congruence-invariant subgroup gets a candidate.
That is `k−1` extra 2×2 multiplies per representative and bounded by
construction, unlike a period count.

**Tests added, at the time:** the four grid equations above were pinned as a
characterization test, `test_known_class_loss_item9`
(`test_diophantine_solver.mac`) — it asserted the *then-current, known-wrong*
class count / `infinite_p` / lost-point values, with a comment stating what the
correct values must become once the item was fixed. It existed so a change to
the affected code path would be noticed, not so the defect looked fixed. It has
since been rewritten and renamed `test_class_coverage_item9`, and now pins the
corrected values — see the RESOLVED note above.

Widening `test_hyperbolic_sweep`'s grid to `|a|,|c| ≤ 4` was previously
recommended here, but that recommendation **omitted `|b|`**: two of the four
reproducers (`[-3,-6,6,1,1,0]` and `[3,6,-6,1,1,0]`) need `|b| = 6`, so they
stay outside *any* grid capped at `|a|,|b|,|c| ≤ 4` — widening does not catch
them regardless of how the cap is written. A grid widened to
`|a|,|b|,|c| ≤ 4` would catch exactly **one** of the four
(`[-4,4,4,1,-2,-3]`, whose `(d,e,f) = (1,-2,-3)` is already one of the sweep's
six triples), at the cost of a larger sweep on every future run. The four
literal reproducers pinned above cover all four for free, so that is the
better instrument for this specific defect; grid widening is not recommended
as a substitute. The fifth reproducer should be pinned the same way — as a
class-*count* assertion, since its lost points are far outside any box a
brute-force oracle can search.

## 10. xy-only degenerate factorization: infinitely many solutions reported as `[]` — RESOLVED

**Resolved** by the `infinite_p` contract work
(`docs/superpowers/specs/2026-07-26-infinite-p-contract-design.md`,
implemented per
`docs/superpowers/plans/2026-07-26-infinite-p-contract-impl.md`).
`_solve_xy_only`'s `M = 0` branch now emits `_solve_linear`'s
`[fixed_v1, k]` / `[fixed_v2, k]` tags instead of a bespoke shape with an
English sentence in it, `%solve_diophantine_full`'s xy-only branch carries
`solution_form` when `M = 0`, and `solution_set` renders it. All three
reproducers below now return their families; `test_xy_lines_item10`
substitutes `t = −3…3` into every emitted family and checks the equation
vanishes, because a shape assertion cannot tell a correct family from a
plausible wrong one.

Two notes for the record. The struct was **already self-contradictory** —
`xy+x+y+1` reported `soluble = true` alongside a clean output of `[]` — so
this was slightly worse than filed. And the fix direction's claim that
`solution_set`'s existing clause would need "no new code" was half right:
the tag vocabulary is shared, but `_solve_linear` produces a *single* form
while `_solve_xy_only` produces a *list* of them, like the parabolic
branch, so a small clause that iterates was required.

The `infinite_p` question this item raised is settled by the case table in
the design doc, and by the HOUSE RULE now in `diophantine_solver.mac`'s
header. Item 14 was fixed with it, as this item asked.

The rest of this entry is the original report.

**Where:** the `M = 0` branch of `_solve_xy_only` (`diophantine_solver.mac:348`)
and the finite-points filter in `solution_set` (`diophantine_solver.mac:2325`).

**Issue.** `_solve_xy_only` factors `b·xy + d·x + e·y + f = 0` as
`(b·x+e)(b·y+d) = d·e − b·f = M` and enumerates divisors of `M`. When `M = 0`
the product vanishes, so the solution set is one or two *lines*
(`x = −e/b` with `y` free, and/or `y = −d/b` with `x` free) rather than a finite
point set. The branch handles this correctly and returns

```
[[fixed_v1 = -3, "v2 is any integer"]]
```

— but `solution_set`, which is what `solve_diophantine(eqn)` returns by default,
keeps only entries that are two-element lists of *integers*
(`diophantine_solver.mac:2325`). The parametric entries match neither test, so
they are dropped and the caller receives `[]`: **"no solutions" for an equation
with infinitely many.** The detailed form `solve_diophantine(eqn, true)` does
carry them, which is how the loss was localised.

### Reproducers

| equation | factors as | correct answer | `solve_diophantine` returns |
|---|---|---|---|
| `3xy+9y+4x+12` | `(x+3)(3y+4)` | `[x = −3, y = t]` | `[]` |
| `7xy+12y+7x+12` | `(y+1)(7x+12)` | `[x = t, y = −1]` | `[]` |
| `xy+x+y+1` | `(x+1)(y+1)` | `[x = −1, y = t]` **and** `[x = t, y = −1]` | `[]` |

All three are classified `["xy-only", 0]` and return in ~1 ms, so this is purely
an output-shape defect, not a solver gap. The third is the useful one to test
with: it is the only one of the three where *both* lines survive the `mod(e,b)`
/ `mod(d,b)` divisibility guards, so it exercises the two-element case.

### Fix direction

The machinery already exists and is one branch away. `solution_set`'s **linear**
clause (`diophantine_solver.mac:2338–2341`) already translates exactly these two
tags into the clean shape:

```maxima
else if form[1] = fixed_v1 then res : [[v1 = form[2], v2 = tt]]
else if form[1] = fixed_v2 then res : [[v1 = tt, v2 = form[2]]]
```

So the fix is to stop routing xy-only unconditionally through the finite-points
clause, and instead detect the parametric entries and emit `[v1 = k, v2 = t]` /
`[v1 = t, v2 = k]` with a fresh `%free_param`. Two details to get right: the
xy-only branch can return **two** lines at once (the `xy+x+y+1` case), each
needing its own free parameter; and the two lines intersect at
`(−e/b, −d/b)`, which is then reported twice — decide deliberately whether that
duplicate is acceptable in the output contract or should be folded.

**While there:** the ad-hoc `[fixed_v1 = k, "v2 is any integer"]` shape, with an
English sentence as a list element, is the reason this slipped through. The
linear path's `solution_form` tags carry the same information without the prose.
Making `_solve_xy_only` emit the linear path's shape would remove the second
representation entirely, and is probably a smaller change than teaching
`solution_set` to understand a second one.

**Also check `infinite_p`.** The detailed struct for these equations reports the
xy-only type with a `solutions` list; whatever field consumers use to decide
"finite or infinite" must say *infinite* here. Item 14 is the mirror-image bug
(infinite claimed for a one-point set), and the two should be fixed with one
consistent rule about what `infinite_p` means.

## 11. `%form_square_scales` is an O(√n) trial loop — the largest single cost in the slow hyperbolic solves — RESOLVED

**Resolved (2026-08-01).** `%form_square_scales` now factors: writing
`|n| = ∏ p^e`, the condition `g² | n` is exactly `g | ∏ p^⌊e/2⌋`, so the answer
is the divisor list of that radical-free part and `divisors` supplies it. Same
shape as item 5's `_all_divisors` row, and the same three caveats apply
(`listify` a set, sign ignored, `n = 0` guard first). `ifactors(1) = []`, so the
empty product leaves `m = 1` and `±1` needs no special case.

### ⚠ The measurement table below was STALE, and by a factor of 33

**Read this before quoting any number in the original report.** The table was
taken before item 5's `isqrt` row landed, and that row had already fixed most
of this item as an unmeasured side effect. The mechanism is not the bignum
`mod` the report blames:

```
for g : 1 thru %integer_sqrt(an) do ...
```

**Maxima re-evaluates a `for` loop's bound expression on every iteration.** The
pre-item-5 `%integer_sqrt` was `floor(sqrt(n))`, which for large `n` stays a
SYMBOLIC surd — so each of the hundreds of thousands of iterations re-simplified
`floor(sqrt(367869727353))`. Measured here, same loop body, same `n`, only the
bound differing:

| bound | time |
|---|---|
| `floor(sqrt(an))` (pre-item-5) | **46.8 s** |
| `isqrt(an)` (current) | **1.44 s** |

So the report's "61 s" row was already ~1.4 s before this item was touched, and
the "did not return" row — whose 15-minute estimate the report extrapolated —
was **26.8 s**. That 33× ratio is exactly what the report's own extrapolation
implies, which is what confirms the diagnosis rather than merely fitting it.

Two things to carry forward. **Item 5's `isqrt` row was worth far more than it
claimed**: its own write-up called the change latent, "not a live wrong answer",
and gated its reachability behind *this* item — it was in fact the single
largest performance fix in the file, on this very path, and nobody measured it.
And **a symbolic loop bound is a performance defect, not just a correctness
one**; item 5's entry records the correctness half (a non-integer bound does not
bound) but not this half.

### What the fix is actually worth, measured against the CURRENT baseline

Helper alone, `n = -68552019679610` (8,279,614 iterations): **26.8 s → 0 s**.

End to end, the item's own six equations — "before" is the report's recorded
figure, "after" is measured now:

| equation | reported | now |
|---|---|---|
| `14y²+90xy−82y+3x²−25x−26` | 2.7 s | **0.028 s** |
| `−55y²−29xy−60y+24x²−54x+85` | 2.7 s | **0.019 s** |
| `−48y²−13xy+16y+44x²−28x+20` | 4.9 s | 3.20 s → **0.42 s** (item 26) |
| `−113y²+15xy−75y+141x²+22x+78` | ≫61 s | **0.178 s** |
| `150y²−47xy−107y−196x²−18x+78` | ≫110 s | 52.0 s → **1.65 s** (item 26) |
| `−359y²+135xy−197y+298x²+152x+328` | did not return | **0.018 s** |

**Rows 3 and 5 are not this item's cost and are not fixed by it** — their
`%form_square_scales` calls are now instant. ~~The remaining 3.2 s and 52 s are
the `#scales × #roots` product of **item 12**.~~ **That attribution was wrong,
and was inferred rather than measured — see item 26, which measured it and
found the cost is per-call, not in the call count.** Row 5 makes 24
`%form_norm1_seeds` calls, not the hundreds item 12 describes; each cost 1.9 s
because of a quadratic period scan inside `%pqa_periods`. With item 26 fixed the
two rows are **0.42 s** and **1.65 s**.

### Factoring did not become the new bottleneck

That was the stated worry when this was filed, and it is measurably unfounded.
The adversarial input is a hard semiprime — no small factor, so trial division
has nothing to find and must run the full `√n`:

| n | trial loop | factoring |
|---|---|---|
| 13-digit semiprime | 3.13 s | 0.01 s |
| 25-digit semiprime | ~10⁶ s (never run) | **0.15 s** |

The 25-digit row was genuinely non-terminating on the old code: an attempt to
run it inside the suite had to be killed, which is why it is pinned as a guard
rather than as a reproducer.

**Tests.** `test_form_square_scales` gains a differential oracle —
`%tst_square_scales_trial`, the old implementation kept as test-only code —
asserted element by element (the order is contract; callers index into the
list) over every `n` in −400..400 and 13 structured large values, plus the two
budget assertions. `test_legendre_large_n_item11` pins four of the six
equations end to end, budget **plus** a soundness check on every emitted seed,
because a wall-clock assertion alone would pass on a solver that had learned to
return garbage quickly. No exact-set oracle: these seeds run to tens of digits
and a ±60 brute-force box finds nothing for either equation. Suite: **783
passed, 0 failed** (770 before).

The rest of this entry is the original report, whose timing table is superseded
by the correction above.

**Status: was open. Performance, but severe: measured at up to 110 s in a single
call, and it is the dominant cost in four of the six slow hyperbolic equations
profiled. (Of the other two, one is 35% `%form_square_scales` and the other is
item 12's hot spot instead.)**

**Where:** `%form_square_scales` (`diophantine_solver.mac:1041`).

**Issue.** The function enumerates every `g` with `g² | n` by *trial*:

```maxima
for g : 1 thru %integer_sqrt(an) do
  if mod(an, g^2) = 0 then out : endcons(g, out)
```

That is `√|n|` iterations of a bignum `mod`. The trouble is what `n` is: it is
not an input coefficient but the **Legendre-transformed constant**
(`%legendre_homogenize`), which scales roughly like `|f|·D²`. Equations with
entirely ordinary two-digit coefficients therefore produce `n` in the 10¹¹–10¹²
range, and the loop runs hundreds of thousands of times to return a list of
length 1 or 2.

### Measurements

Each row is a real reported case; `scales` is the time inside
`%form_square_scales` alone, `solve` the whole `solve_diophantine` call:

| equation | `n` | `isqrt(abs(n))` | scales | solve | result |
|---|---|---|---|---|---|
| `14y²+90xy−82y+3x²−25x−26` | 2,869,876,920 | 53,571 | **2.6 s** | 2.7 s | no solutions |
| `−55y²−29xy−60y+24x²−54x+85` | −3,306,962,065 | 57,506 | **2.5 s** | 2.7 s | no solutions |
| `−48y²−13xy+16y+44x²−28x+20` | −1,207,655,316 | 34,751 | **1.7 s** | 4.9 s | solutions found |
| `−113y²+15xy−75y+141x²+22x+78` | −367,869,727,353 | 606,522 | **61 s** | ≫ 61 s | returns `[1]` |
| `150y²−47xy−107y−196x²−18x+78` | −867,443,517,980 | 931,366 | **110 s** | ≫ 110 s | returns 2 scales |
| `−359y²+135xy−197y+298x²+152x+328` | −68,552,019,679,610 | 8,279,614 | **not measured — did not return** | — | — |

The fourth row is the clearest statement of the problem: **61 seconds of work to
discover that `n` has no square divisor above 1.** Per-iteration cost is not flat
either — it grows with the bignum width of `n`, so the lower rows are worse than
the iteration counts alone predict.

The last row is the reported "very slow (10s of seconds, probably more, only
test with timeout)" case, and it is the argument for treating this as a
correctness-adjacent defect rather than a tuning matter: **8.3 million bignum
`mod`s**, which at the ~10 k/s rate the 110 s row implies is on the order of
15 minutes *inside a single helper call*, before the solve proper begins. Its
coefficients are two- and three-digit. Nothing about the input suggests the
answer should take that long, and `ifactors(68552019679610)` is instant.

### Fix direction

Square divisors follow the factorization, exactly like item 5's `_all_divisors`
row: factor `n` once with `ifactors`, halve each exponent, and take the
divisors of the resulting radical-free part. For `n ≈ 10¹²` that is a
sub-millisecond factorization plus a handful of multiplications, against
10⁶ bignum `mod`s. This is the same "we are sitting on a full CAS and should not
be hand-rolling what it already does" principle as items 4 and 5, but unlike
those it is not a maintainability nicety — it is worth two orders of magnitude
on real inputs.

Guard the factorization cost honestly: `n` is bounded by the input coefficients,
so `ifactors` is fine here, but the function should not silently become the
bottleneck for a pathological semiprime `n`. Worth measuring before assuming.

**Test to add:** the 61 s and 110 s equations above with a wall-clock budget.
The suite currently has no hyperbolic case whose transformed `n` exceeds 10⁹, so
nothing today would notice this regressing back.

**On oracles for these equations:** their seeds run to tens and hundreds of
digits, so a brute-force box search cannot verify the answers — the usual
differential/coverage instrument does not apply. Alpertron's solver output is the
practical oracle for this group, and expected values should be captured from it
and pinned as literals rather than recomputed. The same constraint governs item
9's fifth reproducer.

## 12. `%form_norm1_seeds` is called once per class root, and the root count is unbounded

**Status: open, but MUCH smaller than this entry claims, and every timing below
is superseded by item 26. Re-profiled 2026-08-02 — read that section before the
fix directions: it refutes fix direction 1 outright and leaves only direction 2.**
The `#scales × #roots` product is real, but the
per-call cost it multiplies was itself inflated ~10× by a quadratic period scan
in `%pqa_periods` (item 26). With that fixed, this item's own reproducer
`x²−1621y²−900900` went **13.6 s → 1.76 s** and `9y²+42y−425x²+5100x−15226`
went **1.8 s → 0.47 s**, with no change to the call counts at all.

**The paragraph below claiming `150y²−47xy−107y−196x²−18x+78` "now belongs to
this item" was wrong.** It was inferred from item 11's table, never measured;
that equation makes only 2 scales × 24 roots = 24 calls, and its 52 s was
entirely item 26's per-call cost. It is now 1.65 s and is not evidence for this
item. Re-profile before doing any work here — what remains may not be worth
fixing.

### Re-profiled 2026-08-02, and it splits the item in two

The re-profile this entry asks for was done. Call counts reproduce exactly, and
the three timings above are confirmed (1.81 s / 0.49 s / 1.72 s). What the
profile adds is that **`#calls` and `cost-per-call` are separate problems, and
the two slowest equations have opposite ones**:

| equation | total | `%form_norm1_seeds` | calls | per call | bound by |
|---|---|---|---|---|---|
| `x²−1621y²−900900` | 1.81 s | 1.75 s (94%) | 216 | 8.1 ms | call **count** |
| `9y²+42y−425x²+5100x−15226` | 0.49 s | 0.44 s (90%) | 168 | 2.6 ms | call count |
| `150y²−47xy−107y−196x²−18x+78` | 1.72 s | 1.73 s (98%) | 24 | **72 ms** | **per-call cost** |

This item as filed is about the count, so **it does not describe the slowest
equation at all** — 24 calls is nothing, and its 1.72 s is per-call cost.
`%pqa_periods` is 57% / 52% / 56% of *total* on the three, at exactly two calls
per seed call, so the per-call half of the problem is the PQa expansion.

**Memoizing `%pqa_periods` is worthless — measured, not assumed.** Across the
three solves the 432 / 336 / 48 calls have **432 / 336 / 48 distinct argument
tuples**: redundancy exactly 1.0×. They do all share a single `D` (1 distinct
value each), so "share the expansion" means restructuring around `√D` with
varying `(P0, Q0)` — fix direction 2 below — not caching.

### Fix direction 1 was measured and it cannot work

The premise below — "most of the 896 emitted seeds are discarded by the lift
gate" — **is false, and attaches a real discard rate to the wrong equation.**
Those 896 seeds are `x²−1621y²−900900`'s, and its discard rate is **0%**: with
`d = e = 0`, `%legendre_homogenize` returns `sc = 1, α = β = 0`, so the gate is
an identity. Measured discard, and the quantity that actually bounds a
per-`T` pre-filter — whole calls whose *every* seed dies:

| equation | `sc` | seeds in → passed | calls with ZERO survivors |
|---|---|---|---|
| `x²−1621y²−900900` | 1 | 896 → 896 | **0 of 216** |
| `9y²+42y−425x²+5100x−15226` | 15300 | 172 → 27 | **162 of 168 (96%)** |
| `150y²−47xy−107y−196x²−18x+78` | 119809 | 96 → 48 | **0 of 24** |

So on **both** slow equations no pre-filter can skip a single call, however
good its predicate. The 96% opportunity is real but sits on the *fastest* of
the three, capping fix direction 1 at roughly 0.4 s off a 0.49 s solve and
nothing off the 1.7–1.8 s ones.

**And "expressible on `T` alone" holds only for the first T-reduction rung.**
The natural candidate is derived from `X ≡ T·Y (mod n')` plus the gate's
`g·X ≡ −α`, `g·Y ≡ −β (mod sc)`, giving

  `T·β ≡ α  (mod gcd(g·n', sc))`

which is a genuine necessary condition — and measures **sound on rung 1: 0
wrong skips**. It is **unsound in general**: the congruence lives in the
*rung's* coordinates, and the dual rung's swap and the unimodular rung's matrix
destroy it. Measured over all three rungs it would wrongly skip 4 of 41 calls
on `9y²+42y−425x²+5100x−15226` and **16 of 16** on
`150y²−47xy−107y−196x²−18x+78` — i.e. it would delete real solution classes.
Any correct version must fold the rung's coordinate map into the congruence.

**Consequence: fix direction 1 is not the whole fix, and is not worth doing
alone.** Fix direction 2 (share the PQa expansion) is the only one of the three
that addresses the per-call cost, and so the only one that can help the slowest
equation. It still needs a design doc.

<details><summary>Original status (superseded)</summary>

Performance. The second hot spot, distinct from item 11 and not
fixed by it — now confirmed by measurement rather than by prediction: with item
11 resolved, `%form_square_scales` is instant on every equation in its table and
two of them are still slow, at 3.2 s and 52 s. The 52 s one,
`150y²−47xy−107y−196x²−18x+78`, is the largest known solve time in the library
and now belongs to this item.

</details>

**Where:** `%form_norm1_seeds` (`diophantine_solver.mac:1200`), called from the
per-root loops in `%solve_hyperbolic_legendre` (`diophantine_solver.mac:1642`,
`1648`, `1656` — one per T-reduction rung).

**Issue.** The Legendre path's cost is `#scales × #roots` calls to
`%form_norm1_seeds`, each of which runs **two** two-period PQa expansions. Item
11 attacks `#scales`; this item is about the product being large even when `n`
is small and `%form_square_scales` is instant.

### Measurement

`x² − 1621y² − 900900` — the reported "10 seconds to solve, can we improve
this?" case. Here `n = 900900` is small, so item 11 does not apply:

| stage | count | time |
|---|---|---|
| `%form_square_scales` | 8 scales | 0.047 s |
| `%form_class_roots` | 216 roots | 0.027 s |
| `%form_norm1_seeds` | 216 calls → 896 seeds | **11.4 s** |
| whole solve | | 13.6 s |

So 84% of the solve is in `%form_norm1_seeds`, at ~53 ms per call, and the call
count is driven by the number of congruence roots — which is multiplicative over
the prime factorization of `n` and so grows fast with the number of distinct
primes. `900900 = 2²·3²·5²·7·11·13` is a deliberately smooth number, which is
precisely why it produces 216 roots.

**The other multiplier is the scale count.** `9y²+42y−425x²+5100x−15226` gives
`n = −5,852,250,000 = −(2⁴·3⁴·5⁶·17²)` — square-rich rather than merely smooth —
and `%form_square_scales` returns **72** scales, each of which then drives its own
root enumeration and its own batch of `%form_norm1_seeds` calls. Total solve
1.8 s, of which 0.5 s is item 11's scan and the rest is this product. It is the
cleanest demonstration that the two items multiply: fixing item 11 makes the
scale *list* cheap to compute but does not make it shorter, and 72 scales is a
72× multiplier on everything downstream.

### Fix direction

Three angles, in increasing order of ambition:

1. **Cheap pre-filter.** ~~Most of the 896 emitted seeds are discarded by the lift
   gate~~ — **MEASURED AND REFUTED, see "Fix direction 1 was measured and it
   cannot work" above.** The 896 seeds lose 0% to the gate, both slow equations
   have zero skippable calls, and the `T`-only condition is sound only on the
   first T-reduction rung. Retained for the derivation, not as a work item.
   Original text: if the `X ≡ α, Y ≡ β (mod sc)`
   congruence can be pushed *into* the root loop — testing `T` against `sc`
   before running PQa — most calls never happen. Check whether the condition is
   expressible on `T` alone; if it is, this is the whole fix.
2. **Share the PQa expansion.** All 216 calls for a given scale run PQa on
   `(Q, 2R)` and `(−Q, −2R)` derived from the *same* `D`. The expansion of `√D`
   is shared; only `Q0`/`P0` differ. Whether the per-row work can be hoisted out
   of the loop needs checking against `%pqa_periods`' interface.
   **This is now the only live direction** (2026-08-02): it is 52–57% of total
   on all three equations and the only one that touches the 72 ms/call case.
   The 2026-08-02 profile confirms the "same `D`, differing `(P0, Q0)`" premise
   exactly — 1 distinct `D`, and every `(P0, Q0)` distinct — which is also why
   plain memoization buys nothing.
3. **Reconsider the two-period depth.** ~~Item 9's fix will likely *raise* the
   work per call~~ — **this prediction was wrong and is corrected here.**
   Item 9's structural fix (`%form_coset_closure`) costs `kpow−1` 2×2 integer
   multiplies per seed and is a **no-op when `kpow = 1`**, which every one of
   this item's hot inputs is. Measured: `9y²+42y−425x²+5100x−15226` unchanged
   at 1.30 s, the 149-case 0.005 s → 0.006 s; the largest overhead seen
   anywhere is +0.006 s, on the `kpow = 13` fifth reproducer.
   (`x²−1621y²−900900` was recorded as 12.2 s → 9.8 s. That is **run-to-run
   variance, not an effect** — the equation has `kpow = 1`, so the closure is
   a provable no-op on it and cannot buy 2.4 s. It is kept here only as a note
   about how the number was produced.) **Item 9 and this item are independent** — the warning
   applied to the *rejected* deeper-PQa fix, not to what landed.

Deepening the PQa scan from 2 periods to 8 — item 9's rejected symptom fix —
would still multiply the 11.4 s above by roughly 4, which remains an
independent reason it was not shipped.

## 13. Elliptic solver scans every integer `x` in range, so cost grows with `√|f|` — RESOLVED

**Resolved (2026-08-02) by compiling the scan, not by changing it.** The
algorithm is untouched — it is still Alpertron's, still `Θ(√|f|)`, still tests
every integer in the range. Only the evaluator moved, into
[`dio_elliptic.lisp`](../dio_elliptic.lisp), called from `%solve_elliptic`.

| `\|f\|` | interpreted | compiled |
|---|---|---|
| 4.5 × 10⁹ | 0.13 s | **0.009 s** |
| 4.5 × 10¹¹ | 1.14 s | **0.013 s** |
| 4.5 × 10¹³ | 11.30 s | **0.039 s** |

**The asymptotic complaint in the heading is therefore still literally true and
no longer worth acting on**: the scan remains `Θ(√|f|)`, but at ~15 ns per
iteration rather than ~6.7 µs, so the Cornacchia rewrite in "Fix direction"
below stays unwritten and should stay unwritten until a case justifies it.

> ⚠️ **A case turned up on the same day: see item 27.** `x²+xy+y² = n` with
> `n` an eleven-prime product has 12,288 solutions and costs a billion scan
> steps (18.4 s); one more prime makes it 24,576 solutions, ~10¹⁰ steps, and
> pushes `Δ_y` into bignum. That is filed as its own item rather than reopening
> this one, because *this* entry's complaint — the interpreter — is genuinely
> fixed, and what remains is the algorithm.

### What the profiling actually found, because it was not what this entry assumed

The entry assumed the cost was the scan's width. It was not — it was the
Maxima interpreter's per-CALL overhead. Three independent methods on
`11y²+18xy+73x²−45122731130000` (1,658,273 iterations, 11.15 s):

`timer(all)` with `timer_devalue : true` — the whole library, sorted:

| function | calls | self s |
|---|---|---|
| `%is_perfect_square` | 1,658,271 | 7.62 |
| `%solve_elliptic` (own body) | 1 | 7.14 |
| `%integer_sqrt` | 1,658,273 | 2.03 |
| `%issquare_mod_n` | 147 | 0.008 |
| everything else in the library | ~25 | <0.001 |
| **total** | **3,316,721** | 16.80 |

(`timer` adds ~35% of its own: instrumented wall 17.03 s against 11.26 s.)

`sb-sprof`, same solve, puts **`$ISQRT` — the actual number theory — at 1
sample out of 11,077**. The time is `SB-IMPL::GET3` 21.5% and `GETL` 12.0%
(symbol-plist lookups resolving each call's function definition), `%MEMBER-EQ`
10.6% and `DELETE` 5.7% (block-local bind/unbind maintaining `$values`, via
`MUNBIND-MAKUNBOUND`), `MEVAL1` 7.1%. Predicate evaluation `MEVALP`→`MEVALP1`
is 66% inclusive.

Decomposing the loop body over the same iteration count confirms it:

| loop body | cumulative | delta |
|---|---|---|
| empty loop | 1.44 s | 1.44 |
| + `disc_y` arithmetic | 3.62 s | 2.18 |
| + `dy >= 0` | 4.96 s | 1.34 |
| + `%is_perfect_square(dy)` | 10.58 s | **5.62** |
| the same test written inline | 6.07 s | 1.11 |

So **~4.4 s of 10.5 s was the cost of *calling* two Maxima functions 1.66M
times**, not of what they did. `%integer_sqrt` — the one-line `isqrt` wrapper
at `diophantine_solver.mac:143` — is 0.84 s of that by itself.

**This entry's own fix direction 1 was measured and is not competitive.** A
mod-64 square-table prefilter, rejecting 75% of candidates, gives 10.29 s →
7.61 s. The prefilter *alone*, with no exact test at all, is already 6.44 s, so
a cleverer modulus cannot buy much more: the floor for any in-Maxima
rearrangement is ~5 s, since the empty loop plus `disc_y` is 3.6 s. Compiling
gives 0.039 s.

### Why a new file rather than `dio_oracle.lisp`

Item 25's `dio-points-scan` is *the same textbook scan*, already compiled, and
reusing it was the obvious move. It was rejected for two reasons, one of
principle and one measured:

- `dio_oracle.lisp` is the **independent oracle this solver is checked
  against**. An oracle that shares an implementation with the thing it checks
  has stopped being one. `test_elliptic_scan_item13` compares the solver's
  dense-elliptic output against `dio_points` precisely because the two are
  independent.
- The **contracts differ**. `dio-points-scan` bounds `|y| ≤ box`; the elliptic
  solver bounds `x` only, and every `y` found at an admissible `x` is genuine.
  Measured: at box 829,136 — the correct `x` range — `dio_points` returns `[]`
  on the 4.5×10¹³ case, because the solutions have `|y| = 1,558,000`. It also
  sorts each row ascending, where `%solve_elliptic` emits the `+√Δ` root first;
  on `x²+y²−25` that is `[-4,-3],[-4,3]` against `[-4,3],[-4,-3]`. **Order is
  contract here and is pinned exactly**, since the suite compares exact lists.

### Two notes for whoever writes the next compiled scan

- **"It errors" is not a test.** Deleting both of `%elliptic_scan`'s argument
  guards leaves `c = 0` still erroring — as a raw SBCL
  `arithmetic error DIVISION-BY-ZERO` from the `truncate` — so a bare
  `errcatch(…) = []` assertion passes against the unguarded code and pins
  nothing. What the guards buy is a *named* error, and that is only visible by
  reading the `error` variable. Note `merror` stores its **unformatted
  template plus arguments** there (nine elements for the integer guard), not a
  rendered string.
- **Exceeding fixnum range is not the property that matters for `isqrt`;
  exceeding *double* range is, and it is much further out than it looks.**
  Two candidate bignum assertions were written and discarded because both
  survived replacing `isqrt` with `floor(sqrt(float(·)))`: IEEE `sqrt` is
  correctly rounded and recovers perfect squares long past the point where the
  value itself is representable. Measured: the first `m` whose `m²` a float
  round-trip mishandles is **10¹⁶+1**, so that is the size the surviving
  assertion uses.

**Tests:** `test_elliptic_scan_item13`, 13 assertions. Every one was verified
to fail under a mutation of the specific code it claims to pin — the
double-root guard, the emitted order, the exact `isqrt`, and both argument
guards. Suite: **855 passed, 0 failed** (842 before).

The rest of this entry is the original report.

### Original report

**Status at filing: open ASYMPTOTICALLY, but its measured cost was already
fixed by item 5 and this entry's headline number is stale by 12×. Re-measured
2026-08-02.** The scan is still `Θ(√|f|)` and still tests
every integer, so the complaint stands in principle; what changed is that the
constant fell 17×, moving the pain threshold out by ~100× in `|f|`.

**Where:** the `for x_val : x_min thru x_max` loop in `%solve_elliptic`
(`diophantine_solver.mac:827`; this entry originally said `:509`, which the
file has since outgrown).

### Item 5's `isqrt` row already fixed the measured cost

The 2.5 s below is two things at once: a slower machine, and a `%is_perfect_square`
that no longer exists. Separated by measurement, on one machine:

| tree | `11y²+18xy+73x²−4512273113` |
|---|---|
| at this item's filing commit (`2298430`), as filed | **1.75 s** (not 2.5 s — machine difference) |
| same commit, with ONLY item 5's `isqrt` conversion patched in | **0.100 s** |
| today | **0.14 s** |

So the perfect-square predicate was ~94% of this item's cost, and item 5's
one-line row — `floor(sqrt(n))` → `isqrt(n)` — collected essentially all of it.
Isolated, over 16,600 calls: old `floor(sqrt(n))` **0.927 s**, new `isqrt`-based
**0.065 s** (14×), with **zero disagreements** over a 4,000-value sample, so it
is the same predicate.

The candidate rate this entry quotes — "roughly 7,000 candidates/second" — is
now about **147,000/s**. The scan width is unchanged at 16,585 iterations.

### The asymptotic complaint is intact, just 100× further out

Same form, growing constant term, measured today — clean `√|f|` scaling, 100×
in `|f|` buying 10× in time:

| `|f|` | time |
|---|---|
| 4.5 × 10⁹ | 0.13 s |
| 4.5 × 10¹¹ | 1.14 s |
| 4.5 × 10¹³ | 11.30 s |

So the fix directions below are still the right ones *if* a large-`|f|` case
ever matters; they are simply no longer urgent. **The suite additions this item
asks for are the part still worth doing** — they are cheap and they pin a cost
that is currently unpinned.

**Issue.** The elliptic path derives exact bounds on `x` from the discriminant
parabola and then tests every integer in between. The bound is correct and tight,
but its *width* is `Θ(√(|f|/|Δ|))`, so a large constant term costs proportionally,
regardless of how few solutions there are.

**Measured (as filed; superseded above — it is now 0.14 s):** `11y² + 18xy +
73x² − 4512273113 = 0` scans `x ∈ [−8292, 8292]` — about 16,600 iterations —
and takes **2.5 s** to return its two solutions
`[±7299, ∓15580]`. By contrast `−27y²−98xy+73y−89x²−65x+96` (a dense elliptic
with many solutions but a small constant term) solves in **0.12 s**: the cost
tracks `|f|`, not the answer size. (That second equation is **0.028 s** today,
and was 0.113 s at the filing commit — the same isqrt effect, smaller in
absolute terms because the scan is short.) The *ratio* the sentence is making a
point about survives both re-measurements; only the absolute numbers moved.

**Both belong in the suite regardless of whether this item is ever fixed** — the
elliptic path has no large-`|f|` case today, and `−27y²−98xy+73y−89x²−65x+96` is
a good positive test in its own right: many solutions, dense coefficients,
solved correctly and fast. Pin the first with a wall-clock budget and the second
on its solution list.

**Fix direction.** This is the algorithm Alpertron uses too, so the scan is not
wrong — but Alpertron runs it compiled, and we run it in interpreted Maxima at
roughly 7,000 candidates/second. Two options, and they are not exclusive:

- **Cheapen the inner test.** Each iteration rebuilds `Δ_y` from the six
  coefficients and applies the quadratic formula by hand — this is one of item
  4's listed sites. A cheaper rejection (e.g. a modular pre-test on `Δ_y` being
  a square mod a small fixed modulus, before the exact `%is_perfect_square`)
  would skip most candidates in a fraction of the work. This is the pragmatic
  fix and it composes with item 4's cleanup rather than fighting it.
- **Replace the scan.** For `Δ < 0` the equation is a representation problem for
  a positive/negative definite binary quadratic form, which is solvable by
  factoring `f` and descending through form-class representatives (Cornacchia)
  — cost following the factorization of `f` rather than its square root. That is
  a real project, not a tweak, and should not be started without a design doc.

Also note `%solve_elliptic`'s float-widened bounds (`diophantine_solver.mac:505`)
are item 5's other flagged correctness-adjacent site; if this loop is touched,
fix the bounds to exact arithmetic at the same time.

## 14. A one-point solution set is reported as infinite, with a meaningless recurrence — RESOLVED

**Resolved** with item 10, by the same work. `%solve_hyperbolic_legendre`
partitions its class representatives with the new `%orbit_degenerate_p` and
returns the finite shape when all of them are fixed points of their own
class map, so `x² − 1621y²` now returns `[[x = 0, y = 0]]` with
`infinite_p = false` and no recurrence at all. Pinned by
`test_degenerate_orbit_item14`, whose load-bearing assertion is the
**absence** of the `recurrence` key — `infinite_p` alone would pass on a
result that still carried the 78-digit matrix.

**The fix is smaller than this entry proposed**, because the two conditions
turned out to be one. "Seed is a fixed point of `(Pm, sh)`" and "`n = 0`"
are the same condition: `Pm` has determinant 1 and `|trace| > 2`, so 1 is
not an eigenvalue, `(I − Pm)v = sh` has the conic's centre as its unique
solution, and the centre lies on the conic exactly when `n` vanishes. So
the `n = 0` branch needed no special-casing — it produces the centre, the
partition classifies it as degenerate, and the finite shape falls out. A
mixed partition is a loud `error()`, since it would contradict that
derivation.

Both of this entry's "two things to decide" are settled: `infinite_p` is
now derived from a case table over the conic class rather than set by the
producing path, and a degenerate class is never emitted with a recurrence.

The rest of this entry is the original report.

**Where:** the `n = 0` branch of `%solve_hyperbolic_legendre`
(`diophantine_solver.mac:1624`), which produces the single candidate `[0,0]` and
then falls through to the unconditional `infinite_p = true` return at
`diophantine_solver.mac:1689`.

**Issue.** `x² − 1621y² = 0` has exactly one integer solution, `(0, 0)`: 1621 is
a non-square, so `x = ±y√1621` forces `y = 0`. The solver returns

```
infinite_p = true
classes = [[seed = [0,0], recurrence_matrix = [[6298101812…, 2535719348…], …],
            shift = [0,0]]]
```

The recurrence is a genuine automorph of the form, and iterating it from `[0,0]`
with a zero shift returns `[0,0]` forever — so the *generated set* is correct. But
`infinite_p = true` is a false statement about the equation, and the emitted
78-digit matrix is pure noise: it describes an orbit with one element. A caller
that trusts `infinite_p` to decide "enumerate or parametrise" is misled, and a
caller that pretty-prints the result gets two screens of digits describing the
point `(0,0)`.

The general condition is exactly the branch's own precondition: `n = 0` means the
homogeneous form is anisotropic over `ℚ`, so `X = Y = 0` is forced and the lift
admits at most the one point. That is a **finite** answer by construction.

**Fix.** In the `n = 0` branch, return the finite shape directly — `infinite_p =
false` with `solutions = [[xv, yv]]` (or `[]` when the lift is non-integral)
— rather than falling through to the class/recurrence machinery. The branch
already computes `xv`, `yv` and already tests their integrality, so this is a
matter of returning at the right place, not new logic.

Two things to decide while there, because they are the same question item 10
raises from the other side:

- **What does `infinite_p` mean?** Today it is set by which code path produced
  the answer, not by a property of the answer. A shift of `[0,0]` with a seed
  fixed by the automorph is detectably finite; so is item 10's parametric line,
  which is detectably infinite. One predicate over the emitted solution
  description would settle both.
- **Should a degenerate recurrence ever be emitted?** Even outside `n = 0`, a
  class whose seed is a fixed point of `(Pm, sh)` contributes one point and
  should probably be reported as such. Worth a guard.

## 15. Repeated `endcons` is quadratic — build with `cons` and reverse

**Status: open as an IDIOM item only. Its performance justification was
measured on 2026-08-02 and does not survive — see "Measured, and the magnitude
claim is wrong" below. Cheap to fix; no longer interacts with items 11–13 in
any way that shows up on a clock.**

**Where:** 60 call sites in `diophantine_solver.mac` against 4 uses of `cons`,
plus 13 in `test_diophantine_solver.mac`.

**Issue.** `endcons(x, l)` appends to the end of a list, which in Lisp means
copying the whole spine: it is `O(length(l))` per call, so accumulating `k`
elements one `endcons` at a time is `O(k²)` and allocates `O(k²)` cons cells.
The idiomatic Lisp construction is to `cons` onto the front — `O(1)` — and
`reverse` once at the end, which is `O(k)` total. Maxima's `endcons` is the same
operation with the same cost.

The library uses `endcons` as its default accumulator essentially everywhere,
including inside the loops that items 11–13 identify as hot:
`%form_square_scales` (`:1046`), the raw-seed accumulation and the lift gate in
`%solve_hyperbolic_legendre` (`:1643`, `:1649`, `:1657`, `:1667`), the CRT
recombination in `%form_class_roots` (`:1147`), the root lift in
`%form_class_roots_pp` (`:1098`, `:1114`), and the class/dedup loops at
`:1676`/`:1684`.

**Magnitude, honestly stated.** For lists of a few dozen elements this is
irrelevant, and most sites here are exactly that. It matters where `k` gets
large, and the profiling above shows those places exist: `%form_class_roots`
recombines to **216** roots on `x²−1621y²−900900` and `%form_norm1_seeds` feeds
**896** raw seeds into the lift gate — both quadratic in the current shape. This
item is therefore worth doing as a *sweep* (the pattern is mechanical and
uniform), with the loops named above done first because they are the ones on the
measured hot path.

### Measured, and the magnitude claim is wrong

The paragraph above identifies the right sites and then asserts they are large
enough to matter. **They are not.** Building a list one element at a time,
`endcons` versus `cons` + one `reverse`, at exactly the sizes named:

| `k` | `endcons` | `cons` + `reverse` |
|---|---|---|
| 216 (the `%form_class_roots` recombination) | 0.000 s | 0.001 s |
| 896 (the raw seeds into the lift gate) | 0.001 s | 0.001 s |
| 5,000 | **0.030 s** | 0.005 s |

At 216 and 896 the difference is not merely small, it is **below the clock's
resolution and occasionally the wrong sign** — the quadratic term has not
started. Against `x²−1621y²−900900`'s 1.81 s solve, converting both hot lists
buys on the order of **1 ms, ~0.05%**. The crossover where this becomes real
is somewhere near `k ≈ 5,000`, and no measured path reaches it.

**What this does and does not change.** It does not make the item wrong: 60
`endcons` sites against 4 `cons` is a real idiom inconsistency, the conversion
is mechanical, and `O(k²)` accumulation is a genuine trap for whoever next
writes a loop that *does* reach `k = 5,000`. It does mean **this item must not
be scheduled as a performance fix, or measured as one afterwards** — a sweep
that lands with "no measurable change" is the correct outcome here, not a
regression. Both cautions below (order is observable; behaviour-preserving)
still apply, and are now the *only* reasons to be careful.

**Fix.** Mechanical: `acc : endcons(x, acc)` → `acc : cons(x, acc)` in the loop,
then `reverse(acc)` at the point of return. Two cautions:

- **Order is observable.** Several of these lists feed `sort(...)` or a
  `member`-based dedup and so are order-insensitive, but not all — the class list
  at `:1684` and the seed list at `:1667` reach the user in emitted order. Add
  the `reverse`; do not assume the order does not matter.
- **Behaviour-preserving refactor**, same discipline as items 4 and 5: run
  against `test_diophantine_solver.mac` and expect zero output changes. A
  conversion that changes output means an order dependency the code did not
  document — report it rather than absorbing it.

A `%push`/`%collect` helper pair, or simply a comment in the file header
establishing `cons`+`reverse` as the house style, would stop the pattern
reappearing; 60 existing sites suggest it was never a deliberate choice.

## 16. Symbol hygiene: the library is not robust against the caller's names — RESOLVED

**Resolved.** Both vectors are fixed, the convention is recorded as a HOUSE RULE
in `diophantine_solver.mac`'s file header, and
`test_symbol_hygiene_item16` (`test_diophantine_solver.mac`) pins them. Suite:
**469 passed, 0 failed** (baseline 458, plus 11 new assertions). This item
supersedes and absorbs
[`bare-symbol-assoc-key-cleanup.md`](bare-symbol-assoc-key-cleanup.md), which
covered only the first vector and is now closed.

### What was done

1. **`subvar` → `arraymake` at the 7 sites** (vector B). Exactly as the analysis
   below predicted: mechanical, and it fixed all three vector-B rows on its own.
2. **Quoted the 37 bare `assoc` keys** (vector A) — **and the ~90 bare keys on
   the *construction* side**, which the original analysis missed. See below.
3. **File-header HOUSE RULE** stating the convention, so this does not regrow.

### The one thing the original analysis got wrong

Vector A was recorded as "37 unquoted `assoc` **reads**". Quoting only those
**made the suite worse** — 2 failures became 4. The reason is that the keys were
bare on *both* sides: the emitted association lists were built as
`[classes = cls, ...]` with a bare LHS, which Maxima evaluates like any other
argument. With a global `classes : [1,2,3]` bound, the *construction* wrote the
key as `[1,2,3]` and the *read* looked up `[1,2,3]` — two bugs that cancelled,
so the lookup matched by accident. Quoting one side alone breaks the accident
and turns a silently-working solve into a failing one.

So the fix is **both sides or neither**, and the file header now says so. This
also explains why globals named `seed` and `solution_data` appeared harmless in
the pre-fix measurements while `classes` and `recurrence` crashed: whether the
cancellation held depended on which keys were read through a path that had also
constructed them.

The existing write-side guard the old doc mentions (aliasing locals to
`obstr`/`sols`/`is_inf` so a literal does not collapse `key = key` into
`value = value`) is now belt-and-braces rather than load-bearing; the aliases
were kept and their comment corrected.

### What is NOT covered by this fix

**`%free_param` still checks names, not bindings** — the "Related weakness"
below is unchanged and remains open. It is now **tracked as item 17**, which
supersedes that note: the direction is not the `not boundp` patch suggested
below but allocating the symbol outright with `to_poly_solve`'s
`new_variable('integer)`, which cannot collide by construction and carries the
integrality declaration the emitted `t`/`n` currently lack.

Also unchanged: the `assoc` reads in `test_diophantine_solver.mac` itself are
still bare. They are test-side and run under known bindings, so they are not a
hazard, but they are not a model to copy.

### Tests added (11)

Four are true reproducers that failed before the fix and pass after:
the two hyperbolic rows and `diophantine_instantiate_recurrence` under a caller
whose parameter is named `e` (vector B), and a solve under a global
`classes : [1,2,3]` (vector A, which errored outright). Three more globals
(`seed`, `recurrence`, `solution_data`) are asserted the same way — `recurrence`
also failed pre-fix, the other two passed by the cancellation described above
and are kept as controls.

The remaining four are **pins, not reproducers**, and the test file says so:
the classification spectrum solved in `(d, e)` and `(a, b)` against `(x, y)`,
a hyperbolic whose unknowns are literally named `recurrence` and `seeds`, and an
elliptic whose unknowns are named `seed` and `classes`. **All four passed before
the fix too** — verified against `HEAD`, byte-identical output. Merely *naming*
an unknown after an internal is harmless because the symbol stays unbound and
self-evaluates; only a *bound* symbol corrupts anything. The TODO's original
prediction here was right, and the distinction is worth keeping straight.

`−x²+a·x−2` is still not testable: it errors for the unrelated reason in item 2
(`a = 0` layout unsupported). Pin it there when that lands.

### Original report

*Everything below is the entry as filed, kept for the derivation and the
measurements. Its "Fix direction" and "Tests to add" subsections are historical
— what actually landed is above, and differs in the one respect noted there
(reads alone are not enough). The `%free_param` weakness is the exception: it is
still open exactly as described.*

**Two distinct vectors, one of them newly found and verified with a working
fix.**

**The root cause is one fact about Maxima**, and it is worth quoting `? block`
directly because it is also the fix:

> If these variables are already bound `block` saves the current values of the
> variables … upon entry to the block, then **unbinds the variables so that they
> evaluate to themselves**; … If a variable is non-local in a block, its value is
> the value most recently assigned by an enclosing block, if any, otherwise, it
> is the value of the variable in the global environment. This policy may
> coincide with the usual understanding of **"dynamic scope"**.

So a symbol this library uses *bare* — an `assoc` key, an emitted variable name,
a tag — does not mean itself. It means whatever the caller, or any function up
the stack, or the global environment last bound it to. Declaring the symbol in
the enclosing `block([...])` list makes it self-evaluating and immune; that is
the "simple way" and it costs one identifier per site.

### Vector A — bare `assoc` keys (already documented, still entirely undone)

Fully described in
[`bare-symbol-assoc-key-cleanup.md`](bare-symbol-assoc-key-cleanup.md),
including a crash reproducer. **Re-measured now: the file has 38 `assoc` reads
with a bare key and 0 with a quoted key — the recommended fix has not been
applied anywhere.** Of the 38, exactly one is shadowed by a declaration in its
enclosing `block([...])` list; the other **37** are exposed, spread across
`%solve_hyperbolic` (`:1985`, `:1986`), `%solve_diophantine_full` (`:2238`–
`:2268`), `solution_set` (`:2314`–`:2457`) and `print_solutions` /
the instantiation helpers (`:2511`–`:2570`).

Re-locate with the grep from that doc; the line numbers above will drift.

### Vector B — the caller's binding leaks into the *emitted* recurrence (NEW)

This one is not in the old doc and is worse, because it corrupts the answer
rather than crashing.

`solution_set`'s hyperbolic branch builds the subscripted names with `subvar`:

```maxima
xn  : subvar(v1, idx),   yn  : subvar(v2, idx),        /* :2383 */
xn1 : subvar(v1, idx+1), yn1 : subvar(v2, idx+1),      /* :2384 */
```

`v1`/`v2` hold the *user's* variable symbols. **`subvar` evaluates that symbol's
value**, so if the caller has anything bound to a name the user's equation uses,
that value is spliced into the emitted recurrence.

**Reproducer.** A caller whose own parameter happens to be named `e` — no
globals, no unusual setup:

```maxima
bad(label, e) := print(label, solve_diophantine(e))$
bad("", d^2 - 2*e^2 - 1)$
```

returns

```
recurrence = [d[n+1] = 4*(-(2*e^2)+d^2-1)[n] + 3*d[n],
              (-(2*e^2)+d^2-1)[n+1] = 3*(-(2*e^2)+d^2-1)[n] + 2*d[n]],
seeds      = [[d = -1, e = 0], [d = 1, e = 0]]
```

— the whole equation substituted where the variable `e` belongs. Note the
**seeds are still correct**: they are built as a list literal
(`[v1 = sd[1], v2 = sd[2]]`, `:2390`), which does not re-evaluate. So the result
is *partially* corrupted, which is the hardest kind to notice.

`diophantine_instantiate_recurrence` fails the same way and worse — under the
same caller it returns **`[]`**, silently, for a solution set it had just
produced correctly.

**Scope of the vector.** Measured per solver path, with a caller binding on `e`
and the equation written in `(d, e)`:

| path | equation | under caller-bound `e` |
|---|---|---|
| linear | `3d+5e−1` | correct |
| xy-only | `d·e−6` | correct |
| elliptic | `d²+e²−25` | correct |
| parabolic | `d²+2de+e²+d−e−2` | correct |
| hyperbolic (infinite) | `d²−2e²−1` | **corrupted recurrence** |
| hyperbolic (finite seeds) | `d²−2e²−7` | **corrupted recurrence** |
| `diophantine_instantiate_recurrence` | — | **returns `[]`** |

The four correct rows are correct for the same reason the seeds are: they emit
list literals only. Every failure traces to a `subvar` call. There are **7**:
`:2383`, `:2384`, `:2520`, `:2587`, `:2608`, `:2610`, `:2672`.

**Verified fix.** `arraymake(v, [idx])` builds the same subscripted expression
**without** re-evaluating the symbol. Measured side by side with `e` bound to an
expression:

| construction | `e` unbound | `e` bound to an expression |
|---|---|---|
| `subvar(v2, idx)` | `e[n]` | `(-(2*e0^2)+d^2-1)[n]` ← capture |
| `arraymake(v2, [idx])` | `e[n]` | `e[n]` |
| `funmake(v2, [idx])` | `e(n)` | `e(n)` (safe, but wrong shape) |
| `[v2 = 1]` literal | `[e = 1]` | `[e = 1]` |

Replacing all 7 `subvar(v, i)` with `arraymake(v, [i])` fixes every row of the
table above — the corrupted recurrences come out right and
`diophantine_instantiate_recurrence` returns its four points — and the suite is
unchanged at **458 passed, 0 failed**, identical to the unpatched baseline. This
is a mechanical, behaviour-preserving substitution and is the natural first
thing to land from this item.

### Related weakness: `%free_param` checks names, not bindings — RESOLVED as item 17

**Superseded and resolved.** Split out as item 17 and fixed there by retiring
`%free_param` altogether: an allocated symbol cannot collide, so the `member`
test below is redundant rather than merely insufficient. Two claims in this
section did not survive contact — the "guard works and should be kept"
conclusion was reversed on purpose, and the suggested `not boundp`-style test
is not writable, because **Maxima has no `boundp`** (use `member(sym, values)`
if you ever need one). Kept for the analysis that led to item 17.

`%free_param(avoid, want)` (`diophantine_solver.mac`, just above `solution_set`)
picks the first of `want, want1, want2` that is not in `avoid`, then falls back
to `gensym()`. `avoid` is the variable list, so it correctly renames the index
when the user's own unknown is called `n` or `t` — verified: `n²−2t²−1` emits
`n[n1+1] = 4·t[n1] + 3·n[n1]`, and `3t+5n−1` parametrises in `t1`. That guard
works and should be kept.

What it does **not** check is whether the chosen symbol is *bound*. With a global
`n : 7` in the session, `%free_param` still returns `n`, and the user receives a
recurrence in an index symbol that their own session will evaluate to 7 the
moment they touch it. No corruption was observed inside the solver for this case,
so it is a lower-severity hazard than vector B — but the predicate wants a
`not boundp`-style test alongside the `member` test.

### Fix direction

Three pieces, in the order they are worth doing:

1. **`subvar` → `arraymake` at the 7 sites.** Verified above; do this first, it
   is the one that silently corrupts answers.
2. **Declare or quote the 37 bare `assoc` keys.** Either mechanism works —
   `block([classes, seed, ...])` per the `? block` semantics quoted above, or
   `assoc('classes, …)`. Quoting is more local and does not lengthen local lists
   that are already long; block-declaration is what `solution_set`'s hyperbolic
   branch already does and is the better model where the same key is read several
   times in one function. Pick one and apply it uniformly rather than mixing.
3. **Establish the convention in the file header**, so this does not regrow: any
   symbol used as data (assoc key, emitted name, tag) is quoted or declared, and
   any expression built from a user symbol uses a non-evaluating constructor.
   Vector B existed because `subvar` looks like a constructor and is not.

### Tests to add

The adversarial equations are the test. Currently **nothing** in the suite solves
an equation whose unknowns are named after the library's own internals — which is
why 458 tests pass over a defect that a two-line caller exposes. Add:

- The solver's whole classification spectrum written in `(d, e)` and in
  `(a, b)`, asserted equal to the `(x, y)` answers modulo variable renaming.
  These already all pass with a clean caller, so they pin vector B's fix rather
  than finding new bugs.
- The `bad(label, e)` caller above, which fails today on the two hyperbolic rows
  and on `diophantine_instantiate_recurrence`.
- A global-binding variant: `classes : [1,2,3]$` before a hyperbolic solve, per
  the reproducer in the old doc, which pins vector A.
- `−x²+a·x−2` and `seed²+classes²−25` as the "unknown named after an internal"
  cases. The first currently errors for an unrelated reason (item 2's `a=0` gap),
  so it can only be pinned once that lands — note it there.

## 17. Emitted parameters (`t`, `n`) are picked by name, not allocated — use `new_variable` — RESOLVED

**Status: RESOLVED.** Implemented as designed below: `to_poly_solve` loads
unconditionally, `%param_sym` is the single memoized allocator with three
`'integer` slots (`t`, `s`, `n`), and `%free_param` is retired along with all
five of its call sites. Regression tests: `test_param_alloc_item17`.

Two things the plan above did not anticipate, both found by running it:

- **A sixth emitted parameter.** `diophantine_closed_form` set its index with
  a bare `n : 'n` — not a `%free_param` call site, so it was not in the
  inventory of five, and it never had even the `avoid` guard. It now uses the
  same `n` slot as the recurrence, which is the same conceptual index.
- **Consumers of the index broke.** Both instantiators took the index symbol
  as argument 2 and substituted it by name; that works only while the symbol
  is the literal `n` `%free_param` happened to pick. An allocated index is not
  something a caller can name, so each now READS the index off its own input.
  The argument is retained for signature compatibility and ignored — see item
  21(c) for retiring it. Three tests in the existing suite made the same
  assumption (`subvar(x, n)`) and were changed to read the index off the
  recurrence.

The "**Tests**" section below also claimed `%free_param`'s `avoid` behaviour
was "currently pinned"; it was not — no test solved `n² − 2t² − 1`. There is
one now, asserting the new contract (the answer matches the `(x, y)` answer
modulo renaming, the unknowns' names being irrelevant).

One assertion could not be written as the plan implies. Maxima has **no
`boundp`**, and the obvious substitutes do not discriminate — `is(ev(s) = s)`
is true even for a bound symbol, because `is` evaluates both sides. The
working predicate is `member(sym, values)`: `values` is the system list of
every assigned symbol, and `kill` removes them from it. Worth knowing before
writing any future "is this symbol free?" assertion. Note also that the first
attempt (`check_not(..., boundp(u))`) printed **nothing at all** rather than
failing — item 19's silent no-op, observed live.

**Where:** `%free_param` (`diophantine_solver.mac:2328`) and its five call sites,
all in `solution_set` — the parametric parameter for the linear branch
(`:2365`, plus `:2367` for the second parameter of the degenerate `0 = 0` case),
the same pair for the parabolic branch (`:2385`, `:2389`), and the recurrence
index for the hyperbolic branch (`:2413`).

Between them these name **every user-visible parameter the library emits**:
the `t` in `[x = 5t+2, y = −3t−1]`, the `t` in a parabolic branch's
`A·t²+B·t+C`, and the `n` in `x[n+1] = 3·y[n] − 4·x[n] + 1`.

**Issue.** `%free_param(avoid, want)` returns the first of `want`, `want1`,
`want2` that is not a member of `avoid`, falling back to `gensym()`:

```maxima
%free_param(avoid, want) := block([cands, found, c],
  cands : [want, concat(want, 1), concat(want, 2)],
  found : false,
  for c in cands do
    if found = false and not member(c, avoid) then found : c,
  if found # false then found else gensym())$
```

`avoid` is the user's variable list, and **that guard works** — solving
`n² − 2t² − 1`, whose unknown is itself named `n`, correctly emits
`n[n1+1] = 4·t[n1] + 3·n[n1]`. Keep the behaviour; it is pinned by the suite.

What it never asks is whether the name it picked is **bound**. With a global
`n : 7` in the session, `n` is not in `avoid`, so the caller receives
`x[n+1] = 3·y[n] + …` — an expression that collapses to `x[8] = 3·y[7] + …` the
moment their session touches it. Nothing inside the solver is corrupted and the
object is correct as built; the damage happens in the caller's session
afterwards, which is why this is milder than item 16's two vectors.

Secondary gap: the emitted `t`/`n` carry **no integrality declaration**. Nothing
in the returned answer says the parameter ranges over ℤ rather than ℝ, so a
caller who feeds the family back into Maxima gets no help from the assume
database.

### Fix direction: allocate once, memoize, let the caller prettify

**Decided.** Stop choosing a symbol by name and ask Maxima for one, but allocate
**per library, not per call** — a memoized accessor that allocates on first use
and returns the same symbol every time after. That is what makes the emitted
parameter both uncollidable *and* stable, and it is what removes the comparison
problem an unmemoized `new_variable` would otherwise introduce.

Three pieces:

1. **Load `to_poly_solve` unconditionally**, next to the existing `solve_rec`
   load at the top of `diophantine_solver.mac`. Not lazily — an unconditional
   load keeps the allocator available to every path without a
   load-on-first-parameter branch to get wrong.

2. **A memoized accessor per slot.** Something of the shape

   ```maxima
   %param_sym(slot) := block(
     if not boundp(...cached slot...) then ...cached slot... : new_variable('integer),
     ...cached slot...)$
   ```

   allocating on first call and returning the cached symbol thereafter, so a
   session emits one `t`-symbol and one `n`-symbol no matter how many equations
   it solves.

3. **Retire `%free_param`** and its five call sites. An allocated `%z` symbol
   cannot collide with a user's unknown, so the `avoid` membership test becomes
   redundant rather than merely insufficient.

> ⚠️ **Quote the type argument: `new_variable('integer)`, never
> `new_variable(integer)`.** The Maxima manual makes this explicit ("Generally,
> the argument to `new_variable` should be quoted"), and it is **item 16's
> defect, exactly** — a bare symbol used as data in a dynamically scoped
> language. Measured with `integer : 12` bound in the session:
>
> | call | returns | `featurep(·, 'integer)` |
> |---|---|---|
> | `new_variable(integer)` | `%g381` | **false** |
> | `new_variable('integer)` | `%z382` | true |
>
> The unquoted form does not error. It silently falls back to type `general`,
> so the emitted parameter quietly loses the integrality declaration that is
> half the reason for adopting `new_variable` in the first place. The HOUSE
> RULE already in `diophantine_solver.mac`'s header covers this — it is the
> same rule, applied to a Maxima API rather than to our own `assoc` keys.

**All three slots are `'integer`. Never `'natural_number`** — the `%n` family
is available and looks like a free tightening for the recurrence index, but it
would be **wrong**, and wrong in a way that loses solutions:

- **`n` (recurrence index) ranges over ℤ, and this is load-bearing.** Orbits are
  bi-infinite and seeds sit mid-orbit. Instantiating `x² − 2y² − 1` over
  `n = −3…3` returns `(−99,70)`, `(−17,12)`, `(−3,2)` at the negative indices —
  genuine solutions, none of them reachable forward from the seed. Forward-only
  iteration reaches **6 of the anchor's 11** smallest solutions; that was item
  7's third bug and the reason `diophantine_instantiate_recurrence` learned to
  walk backward. Declaring the index a natural number re-asserts exactly the
  restriction that fix removed, and hands the caller `is(n >= 0) = true` to
  confirm it.
- **`t` and `s` range over ℤ** too. The linear family `[x = 5t+2, y = −3t−1]` is
  satisfied at `t = −2…2`; the parabolic branches are quadratic in `t`
  (`−2t²+t+1`), so negative `t` yields distinct points rather than repeats.

`'natural_number` has no use in this library. If a bounded parameter is ever
needed, revisit — but state the bound in the answer, do not encode it in the
symbol's type.

**How many slots: three, not two.** The obvious reading is one for `t` and one
for `n`, but the degenerate branches emit **two parameters at once** —
`solution_set`'s linear `all` case returns `[[v1 = tt, v2 = ss]]` (`:2365`,
`:2367`) and the parabolic `all` branch does the same (`:2385`, `:2389`). A
single `t`-slot would emit `[x = %z1, y = %z1]`, collapsing a two-dimensional
family onto a line. So: a `t` slot, an `s` slot, and an `n` slot.

### What this settles, and what it does not

**Settled — the instability that would have bitten.** Because the accessor is
memoized, two independent solves in one session emit the *same* parameter symbol,
so structurally identical answers compare `=` as they do today. The
`(d,e)`/`(a,b)` spectrum pins in `test_symbol_hygiene_item16` keep working
unchanged. This is the whole reason for memoizing.

**Settled — load cost.** Accepted deliberately: the library goes from
**0.022 s** to **0.362 s** to load (measured, Maxima 5.49). Small in absolute
terms and paid once.

**Not settled — cross-session literal assertions.** The counter is global to the
session, so *which* `%z` a fresh session allocates depends on what else has run.
Memoization makes symbols stable *within* a session, not reproducible *across*
one. Any test asserting a literal emitted parameter must normalise first; tests
that compare two solves against each other need no change.

**Prettifying is the caller's job — `nicedummies`, with one real limitation.**
`nicedummies` renumbers the `%z` family from 0 and is the right thing to point
users at:

```maxima
nicedummies([x = 5*%z381+2, y = -3*%z381-1])  =>  [x = 5*%z0+2, y = -3*%z0-1]
```

But it is a **no-op on the hyperbolic recurrence**, which is exactly where the
opaque name reads worst. Measured:

| expression | `nicedummies` result |
|---|---|
| `[q = 3*N]` (bare occurrence) | `[q = 3*%z0]` — renamed |
| `[x[N+1] = 7]` (subscript only) | `[x[%z381+1] = 7]` — **unchanged** |
| `[x[N+1] = 3*N]` (mixed) | `[x[%z0+1] = 3*%z0]` — renamed everywhere |
| `arraymake(x, [N])` | `x[%z381]` — **unchanged** |

So `nicedummies` renames a dummy only when it occurs outside a subscript
*somewhere* in the expression. The emitted recurrence
`[x[n+1] = 3*y[n] - 4*x[n] + 1]` has its index in subscripts and nowhere else,
so `nicedummies` leaves it alone; `subst(theSymbol = n, rec)` still works there
and should be what the docs recommend for that shape. Worth considering a small
public helper that does the right thing for both shapes, since the asymmetry is
not something a caller should have to discover.

**That limitation is measured, not documented.** The manual says only that
`nicedummies` "re-indexes the variables in an expression that were introduced by
`new_variable`", starting from zero; it says nothing about subscripts. So the
table above is an observation about the current implementation, not a contract —
which matters because of the next point.

### Both functions are flagged experimental upstream

The manual carries the same status note on each:

> The function `new_variable` \[resp. `nicedummies`\] is **experimental**; its
> specifications might change and its functionality might be merged into other
> Maxima functions.

This is not a reason to avoid them — they are the right tools and there is no
stable equivalent — but it argues for keeping the blast radius small:

- Call `new_variable` from **one place only**, the memoized accessor. That is
  already the design above; note it is also the hedge, since a signature change
  then touches a single function.
- Do not depend on `nicedummies` internally. It is advice we give the *caller*,
  so if its behaviour shifts the library is unaffected.
- Pin the properties actually relied on — freshness, unboundness, and
  `featurep(sym, 'integer)` — as assertions in our own suite, so an upstream
  change surfaces as a test failure here rather than as a silently
  differently-typed parameter in a user's answer.

### Tests

- A global `n : 7` and `t : 3` bound before a hyperbolic and a linear solve:
  the emitted parameter must be unbound in the caller's session and the returned
  family must still evaluate correctly. Nothing in the suite binds a global over
  a solve today except the item 16 vector-A checks.
- Two solves of the same equation in one session emit the **same** parameter
  symbol — the assertion that pins memoization and would fail on a bare
  `new_variable`.
- The two-parameter degenerate cases emit **distinct** symbols for `v1` and
  `v2` — the assertion that pins the three-slot decision above.
- **`%free_param`'s existing `avoid` behaviour is currently pinned** and will
  change: solving `n² − 2t² − 1` emits `n[n1+1] = 4·t[n1] + 3·n[n1]` today, and
  after this it emits an allocated symbol regardless of the unknowns' names.
  Update that expectation rather than preserving it — the guard it tested is
  being retired on purpose.
- The upstream contract we depend on, asserted directly against
  `new_variable('integer)` so an experimental-API change fails here first:
  successive calls differ, the result is unbound, and
  `featurep(sym, 'integer)` is true. Include the quoting hazard as its own
  assertion — bind `integer : 12`, then check the accessor still yields a `%z`
  symbol with the integer feature — since that is the failure the manual warns
  about and it is silent.

## 18. Bare data symbols: the tag vocabulary and some `assoc` keys are still unquoted — RESOLVED

**Resolved (2026-08-02)** by the single symmetric sweep this item asked for.
Suite **818 → 825 passed, 0 failed** (7 new assertions,
`test_symbol_hygiene_item18`). The original report is preserved below; what
follows is what the work changed and, more usefully, the two things the report
got wrong.

**The sweep, by the numbers.** The tag vocabulary (`all`, `param`,
`parametric`, `fixed_v1`, `fixed_v2`) was quoted at **6 producer and 13
consumer sites** in `diophantine_solver.mac` and ~20 in the suite. The
`assoc`-key half was **143 bare reads plus 15 `%tst_nassoc` call sites** in
`test_diophantine_solver.mac` — not "a handful" and not "the four reads in
`%points_in_box`" as filed. That estimate was not wrong when written; the suite
has roughly doubled (about 460 assertions to 818) since, and the pattern grew
with it. The three genuinely-bare survivors are correct and must stay: the
HOUSE RULE's own counterexample at `diophantine_solver.mac:34`, the `key`
metavariable in two prose comments, and `%param_sym`'s `slot`/`%tst_nassoc`'s
`key`, which are real variables rather than data.

### The report's symmetric-cancellation argument was incomplete

The item justified its "a partial fix is worse than none" rule with symmetric
cancellation: bare on both sides, a caller's binding corrupts producer and
consumer alike and the lookup still matches. That is true, and it is why the
suite never caught this — but **cancellation protects the control flow only. It
does not protect the answer, and it does not survive aliasing.** Both were
measured on the unfixed library:

1. **The caller's value leaks into the emitted result.** With `parametric : 99`
   held by the caller, `solve_diophantine(6x+9y+3, true)` returned
   `solution_form = [99, 3, -2, 1, -1]`, and `print_solutions` rendered it that
   way. The branch dispatch was right the whole time; the data handed back was
   garbage. Same for `fixed_v1`, `fixed_v2` and `param` on their paths.
2. **Aliasing one tag to another merges two cases instead of cancelling.** With
   `fixed_v1 : parametric`, `%solve_parabolic(3x+6, …)` reads the two-slot
   `[fixed_v1, k]` form through `%parabolic_from_linear`'s five-slot parametric
   arm and **errors outright** (`errcatch` → `[]` where clean returns
   `[['param, [0,0,-2], [0,1,0]]]`).

So this was a live defect on the public API, not only a latent-trap item. Both
vectors are pinned by `test_symbol_hygiene_item18`, in item 16's style: every
dirty answer is compared against the same solve from a clean caller, so the
expected value is derived rather than transcribed.

### `all` was never exploitable, and that is a Maxima fact worth keeping

**`all` is a read-only Maxima keyword.** `all : 99` errors with
`assignment: attempting to assign read-only variable all`, and so does
`block([all], all : 99, …)` and a function parameter named `all`. Maxima
refuses the binding at every level, so the one tag the report listed first is
the one a caller could never reach. It is quoted for uniformity with the rest
of the vocabulary, not because it was a hazard. Two assertions pin this so the
reason is on record rather than rediscovered — and note the general lesson for
the rest of the file: **protected symbols are immune to the whole item 16/18
defect class**, so checking `errcatch(sym : 1) = []` is a cheap way to tell a
real vector from a theoretical one.

### One process note, because it nearly shipped a half-sweep

The rewrite and its verification used the same regex, anchored `\b(assoc|…)\(`.
`\b` does not match before `%`, and inside `%tst_nassoc(` the substring
`assoc(` is preceded by a word character — so **all 15 `%tst_nassoc` call sites
were invisible to both the fix and the "nothing left to do" check**, which
reported clean. They were caught only by re-scanning with an unanchored
pattern. A grep that finds no matches is evidence about the pattern, not about
the file; for a sweep whose whole premise is that partial application is worse
than none, verify with a pattern built independently of the one used to edit.

**HOUSE RULE header updated** (`diophantine_solver.mac:33-53`): rule 1 now
names the branch-tag vocabulary explicitly alongside `assoc` keys, records that
cancellation does not cover leakage or aliasing, and notes the `all` exception.
`%points_in_box`'s header comment, which pointed here as the reason its reads
were bare, now records them as swept.

### Original report

**Status: was open. Pre-existing HOUSE RULE gap, shared by `_solve_linear`,
`_solve_xy_only` and `solution_set`, plus a handful of `assoc` reads in the
test suite. Deliberately not fixed here — see "Why this was not fixed"
below.**

**Where:** two halves of the same gap.

1. **The tag vocabulary.** `all`, `fixed_v1`, `fixed_v2`, `param` are used
   bare on both the produce and consume sides. Produced bare in
   `_solve_linear` (`diophantine_solver.mac:352,360,368,415,417`),
   `_solve_xy_only`'s `M = 0` branch (`:414-417`, added by this plan's
   Task 3), and the parabolic path (`:675,698,716,718,720,734,752`).
   Consumed bare by comparisons against the same symbols in
   `%parabolic_from_linear`, which translates `_solve_linear`'s tags into
   the parabolic path's own (`form[1] = all`/`fixed_v1`/`fixed_v2` and
   `= parametric` at `:713,714,717,719`), and again in `solution_set`'s
   xy-only, linear and parabolic branches (`br[1] = fixed_v1`/`fixed_v2` at
   `:2583,2585`; `form[1] = all`/`fixed_v1`/`fixed_v2` at `:2597,2600,2602`;
   `br[1] = all` at `:2190,2619`).
2. **Bare `assoc` keys in test helpers.** `%points_in_box`
   (`test_diophantine_solver.mac:2022-2054`) reads `assoc(classes, res)`,
   `assoc(recurrence_matrix, cc)`, `assoc(shift, cc)` and `assoc(seed, cc)`
   bare, against constructions in the library that *are* quoted. That
   function now has mixed quoting: the two reads Task 5 added to
   discriminate the finite/infinite shape (`member('classes, ...)`,
   `assoc('solutions, res)` at `:2024-2025`) are quoted, the pre-existing
   reads below them are not, and the comment at
   `test_diophantine_solver.mac:2005-2012` says exactly that and points here.

**Issue.** Same shape as item 16 vector A. Per the HOUSE RULE at
`diophantine_solver.mac:22-53`: "Both halves are required and fixing only
one is worse than fixing neither: with bare keys on both sides a caller's
`classes : [1,2,3]` corrupts the key symmetrically and the lookup still
matches by accident, so quoting only the reads breaks solves that used to
work." Quoting `solution_set`'s tag comparisons without also quoting the
tags `_solve_linear`/`_solve_xy_only`/the parabolic path construct — or
quoting `%points_in_box`'s remaining bare `assoc` reads without quoting the
library's constructions they read — would each break exactly the solves
that currently work by the same accidental cancellation item 16 found.

**Why this was deliberately not fixed here.** A partial fix is worse than
none, which is exactly why this needs one sweep across every producer and
consumer of a given symbol rather than an opportunistic fix at whichever
site is noticed next. This item was filed rather than fixed during the
`infinite_p` contract work because that work's scope was the `infinite_p`
classification (items 10 and 14 above), not symbol hygiene, and because
`%points_in_box` already carries the comment recording this gap and
pointing at a TODO item — this is that item.

**Fix direction.** Apply item 16's already-established convention (quote
`assoc` keys and tag comparisons on both the construction and the read
side, per the file header) to the tag vocabulary and to the four remaining
bare `assoc` reads in `%points_in_box`, in one sweep. Re-run the full suite
afterward — as item 16 found, quoting can turn a previously-passing
accidental match into a genuine failure that then needs its own
investigation, not just a search-and-replace.

**Related:** item 16 (RESOLVED) is the sibling of this problem — same root
cause, same HOUSE RULE, a different symbol set.

**Partially reduced:** the item 9 work quoted the `assoc` keys in
`test_class_coverage_item9` (formerly `test_known_class_loss_item9`), because
it rewrote those lines anyway and the library's construction side is already
quoted — making that a one-sided read fix, not the symmetric hazard this item
warns about. **Every other site listed above is untouched and this item remains
open**, including the four bare reads in `%points_in_box`.

## 19. `check_bool`/`check_not` silently no-op on a non-boolean argument — RESOLVED

**Resolved (2026-08-01), together with item 22 as that item asked.** Both
primitives now resolve their argument through `is` and dispatch on the three
outcomes it can return, instead of a bare `if actual then A else B`:
`true` → PASS, `false` → FAIL, anything else → `FAIL (non-boolean)` printing
the offending value.

**`is` rather than the reviewer's `actual = true` comparison, and the
difference is load-bearing.** A predicate reaches the primitive
**unevaluated** — measured, `1 < 2` arrives as the noun `1 < 2`, not as
`true` — and the old bare `if` resolved those correctly via predicate
evaluation. `actual = true` would therefore have turned every symbolic
predicate in the suite into a spurious failure. `is` preserves the old
behaviour on genuine predicates and returns `unknown` (measured: not an
error) for a string, a list, or an undefined function's noun form, which is
exactly the set that used to vanish. Two pins guard this:
`item19: an unevaluated predicate noun still resolves to a pass` and its
false counterpart.

**The suite was clean.** Item 19 warned that landing the fix "may surface
currently-vanishing assertions as new failures — that is the point". It
surfaced **none**: the run went from 660 passed / 0 failed to **675 passed /
0 failed**, and 675 − 660 = 15 is exactly the count of new assertions added.
So no `check_bool`/`check_not` call in the suite was silently dead at the
time of the fix. That is a measurement about the suite as it stood, not a
guarantee — the point of the fix is that the next one cannot hide.

**Test:** `test_harness_primitives` (`test_diophantine_solver.mac`), and it is
registered **first** in `run_all_tests`, before `test_utilities` — it tests the
instrument every later assertion is reported through, so it should fail before
the things it would otherwise corrupt. Its probes deliberately drive the
primitives to FAIL and are wrapped in a counter snapshot/restore, so what is
asserted is the counter *delta* each probe produced and the deliberate failures
never reach the suite totals. The `FAIL:` lines they print are expected output
and the section header says so. The reviewer's complementary suggestion — a
total-count assertion on `tests_passed + tests_failed` — was **not** taken: the
delta assertions catch the same class of silent loss at the point of use rather
than as one aggregate number that has to be hand-maintained on every future
assertion added.

The rest of this entry is the original report.

**Status: was open. Defect in the test harness itself, in
`test_diophantine_solver.mac`'s assertion primitives. Discovered during
Task 5 of the `infinite_p` contract work and confirmed by isolated
reproduction.**

**Where:** `check_bool` (`test_diophantine_solver.mac:25`) and `check_not`
(`test_diophantine_solver.mac:37`).

**Issue.** Both are built on `if actual then <pass> else <fail>` (`check_not`
negates first). Maxima's `prederror` defaults to `false` (item 5 already
flags this file-wide), so `if <non-boolean> then A else B` takes **neither**
branch — it raises nothing and prints nothing. Passing either primitive a
non-boolean therefore makes the assertion vanish: no PASS, no FAIL, no
output, and `tests_passed`/`tests_failed` are both left untouched. It fires
on an undefined function's noun form and on a plain string alike. Reproduced:

```
check_not("undefined fn", %undefined_fn([1,2]))$      -> no PASS, no FAIL, no output
check_bool("undefined fn bool", %undefined_fn([1,2]))$ -> same
check_not("string arg", "hello")$                      -> same
counters: 0 0
```

**Why it matters.** The suite has **no total-count assertion**, so an
assertion that stops evaluating to a boolean simply lowers `tests_passed`
while the suite still reports "0 failed" — there is nothing to notice.
Concretely, during this plan's Task 5 RED phase, five of that task's
nineteen assertions never ran at all and nothing indicated it: the run
reported 511 passed, 2 failed, and the five were simply absent rather than
counted as failures. Any `check_bool`/`check_not` call anywhere in the
current suite could be silently dead right now, and a green "0 failed"
run would not show it.

**Fix direction (reviewer's minimal fix, not applied here).** Give both
primitives an explicit third arm instead of a bare `if`/`else`:

```maxima
if actual = true then (tests_passed : tests_passed + 1, print("  PASS: ", test_name))
elseif actual = false then (tests_failed : tests_failed + 1, print("  FAIL: ", test_name))
else (tests_failed : tests_failed + 1, print("  FAIL (non-boolean): ", test_name, actual))
```

(`check_not` compares the negated sense the same way.) Landing this fix may
surface currently-vanishing assertions as new failures — that is the point,
not a regression, and each one should be investigated rather than
suppressed. A total-count assertion on `tests_passed + tests_failed` against
the number of `check`/`check_bool`/`check_not` calls actually made would be
a complementary guard, catching the same class of silent loss by a different
route.

## 20. Homogeneous perfect-square-discriminant hyperbolic: a union of lines reported as `[]` — RESOLVED

**Status: RESOLVED.** `%hyperbolic_factored` has an `n = 0` branch,
`%solve_hyperbolic` files its answer under `'solution_form`,
`%solve_diophantine_full` and `solution_set` route on that key, and
`%answer_infinite_p`'s hyperbolic row was extended — the third shape it had
been warning about since the `infinite_p` contract landed. All eight
reproducers below now return their two lines with `soluble = true` and
`infinite_p = true`. Regression tests: `test_hyperbolic_lines_item20`, plus two
rows in `test_infinite_p_contract` — the second of which pins the reason the
row could not stay keyed on the method string: `x² − y² − 15` and `x² − y²`
both report `method = "factorization"` and have opposite `infinite_p`. Suite:
**634 passed, 0 failed** (550 before, plus 84 new).

Four things worth keeping from the implementation.

- **The branch list is MIXED, which the fix direction below did not predict.**
  It derived `[parametric, −m/g, 2a/g, 0, 0]` by hand for every line, but one
  of the two `m = b ∓ k` is **zero** exactly when `c = 0` (`b = ±k` ⟺
  `b² = b² − 4ac`, and `a ≠ 0`; which of the two vanishes follows the sign of
  `b`), and that line is the axis `x = 0`. Handing each line to
  `_solve_linear([0,0,0,2a,m,0])` instead of parametrising it in place gets
  that case right for free — `_solve_linear` returns `[fixed_v1, 0]` for it —
  and reuses the gcd reduction rather than repeating it. `x² + xy` is the
  reproducer; `5x² − 5xy` is another. Any consumer that assumes the branches
  are all `parametric` is wrong, which is why the test asserts the mixed case
  directly.
- **The sign of the emitted parametrisation is not the one worked out below.**
  `_solve_linear` returns `[parametric, e/g, −(d/g), …]`, giving
  `x = −t, y = −t` and `x = t, y = −t` for `x² − y²` where the hand
  derivation predicted `x = t, y = t` and `x = −t, y = t`. Same two lines,
  opposite parameter direction — a family is a *set*, so this is not a
  discrepancy to chase, but it is why the test checks membership rather than
  literal equality against an expected form.
- **`solution_set`'s two union-of-lines clauses were merged**, not duplicated.
  The xy-only walk and this one differ only in which tags occur, so both now
  call `%lines_solution_set(form, v1, v2, tt)`. The xy-only clause never had a
  `parametric` arm — it could not produce one — so the shared helper gained
  it.
- **Completeness is the half a soundness check cannot see.** Every one of the
  eight rows *passed* "every emitted family satisfies its own equation"
  against the **unfixed** library, vacuously, because it emitted no families
  at all. The test therefore also brute-forces every lattice point in a
  ±6 box and demands each be emitted — that is the assertion that fails if
  only one of the two lines is returned.

The rest of this entry is the original report.

**Where:** `%hyperbolic_factored` (`diophantine_solver.mac:1926`), reached
unconditionally from `%solve_hyperbolic`'s perfect-square branch
(`:2170-2172`).

**Trigger condition,** all four parts required: type `hyperbolic`
(`Δ = b²−4ac > 0`), `Δ` a perfect square, `d = e = 0` (otherwise
`%hyperbolic_factored` raises — item 2's loud half), `a ≠ 0` (same), and
**`f = 0`**. In short: a homogeneous form that factors over ℤ. Its solution
set is a **union of two distinct lines through the origin**, and the library
returns `[]`.

**Reproducers** (each re-measured against the live library at `3f12e31`, not
copied from the review that raised this):

| equation | `Δ` | `solve_diophantine` returns | actual solution set |
|---|---|---|---|
| `x² − y²` | 4 | `[]` | `x = y` and `x = −y` |
| `x² − 4y²` | 16 | `[]` | `x = 2y` and `x = −2y` |
| `2x² + 3xy + y²` | 1 | `[]` | `y = −x` and `y = −2x` |
| `x² − 9y²` | 36 | `[]` | `x = 3y` and `x = −3y` |
| `3x² − 3y²` | 36 | `[]` | `x = y` and `x = −y` |
| `6x² + 5xy + y²` | 1 | `[]` | `y = −2x` and `y = −3x` |
| `4x² − y²` | 16 | `[]` | `y = 2x` and `y = −2x` |
| `x² + xy` | 1 | `[]` | `x = 0` and `y = −x` |

The detailed struct is worse than the clean one, and shows a second wrong
field:

```
solve_diophantine(x^2 - y^2, true)
  => [equation = x^2-y^2, coefficients = [1,0,-1,0,0,0], variables = [x,y],
      type = "hyperbolic", discriminant = 4, soluble = false,
      obstruction = nil, solutions = [], solution_count = 0,
      solution_data = [solutions = [], method = "factorization"],
      method = "factorization", infinite_p = false]
```

**`soluble = false`.** Every homogeneous equation has `(0,0)` as a solution,
so this is not merely a missing family — it is an assertion of insolubility
about an equation the origin satisfies, on all eight rows above. `soluble` is
computed as `is(length(sols) > 0)`, so it inherits the empty list rather than
being independently wrong.

**Control, to show the gap is exactly `f = 0`:** `x² − y² − 15` (same form,
`f ≠ 0`) correctly returns its eight points, and is already pinned in the
suite by `test_infinite_p_contract`'s `hyperbolic factored x^2-y^2-15` row.

**Why it happens.** Not a dispatch problem — the direct call is empty too:

```
%hyperbolic_factored([1,0,-1,0,0,0], [x,y])  =>  []
%hyperbolic_factored([1,0,-4,0,0,0], [x,y])  =>  []
%hyperbolic_factored([2,3,1,0,0,0],  [x,y])  =>  []
```

The function's whole strategy is divisor enumeration on the right-hand side.
It sets `n : -f` (`diophantine_solver.mac:1937`), so the identity it
enumerates is

```
(2a·x + (b−k)y)(2a·x + (b+k)y) = 4a·n,      k = √Δ
```

and it drives the loop with `divs : _all_divisors(4*a*n)`
(`diophantine_solver.mac:1940`). With `f = 0` the product is **0**, and
`_all_divisors` returns `[]` for zero by an explicit early guard
(`diophantine_solver.mac:124`, `if n = 0 then return([])`). The `for d1 in
divs` loop at `:1941` therefore never executes, and the function returns its
initial `sols : []` at `diophantine_solver.mac:1958`.

That guard is right for what it is: 0 has no meaningful divisor list. The
defect is that `U·W = 0` is not a divisor problem at all — it is the
statement `U = 0 or W = 0`, a **union of lines**, and the divisor
enumeration silently answers "no factorizations" instead of "wrong method".
Structurally identical to item 10, where `(bx+e)(by+d) = M` with `M = 0` was
also a union of lines that fell out of a divisor enumeration.

**Fix direction.** Give `%hyperbolic_factored` an `n = 0` branch that returns
the `solution_form` / parametric shape item 10's fix already established,
rather than trying to enumerate divisors of zero.

The two lines are `2a·x + (b−k)y = 0` and `2a·x + (b+k)y = 0`. They are
distinct because `k = √Δ > 0` (`Δ = 0` would be parabolic, a different type),
so there is always a two-branch answer, never one. For a line
`2a·x + m·y = 0` with `g = gcd(2a, m)`, the integer points are exactly
`(x, y) = ((−m/g)·t, (2a/g)·t)`, so the branch is
`[parametric, −m/g, 2a/g, 0, 0]` — `_solve_linear`'s existing tag,
rendered by `solution_set`'s `parametric` arm at
`diophantine_solver.mac:2629-2630` as `[v1 = 0 + (−m/g)·t, v2 = 0 + (2a/g)·t]`.
Worked for `x² − y²` (`a=1, b=0, k=2`): `m = −2` gives `[parametric, 1, 1, 0, 0]`
→ `x = t, y = t`; `m = 2` gives `[parametric, −1, 1, 0, 0]` → `x = −t, y = t`.

Three call-site consequences, all with precedent in the item 10 fix:

1. `%solve_hyperbolic` must return `'solution_form = <branch list>` instead
   of `'solutions = ...` for this case (`:2170-2172`), and
   `%solve_diophantine_full`'s hyperbolic arm must route on which key is
   present, as its xy-only arm already does.
2. `solution_set` needs a hyperbolic-`solution_form` clause. It is a **list**
   of parametric branches, like the parabolic branch and like
   `_solve_xy_only`'s output, so it iterates — see the xy-only clause at
   `diophantine_solver.mac:2592-2615` for the shape to copy.
3. **`%answer_infinite_p`'s hyperbolic row must be extended.** That row
   (`diophantine_solver.mac:2249-2279`) derives `infinite_p` from whether the
   payload carries `classes`; a parametric hyperbolic answer carries neither
   `classes` nor a live orbit, so it would silently derive `false` — the
   present wrong value, preserved through the fix. The row's comment already
   warns about exactly this for item 2's branch; this item is the second
   caller that will trip it. Because `infinite_p` is a HOUSE RULE-derived
   value (see `diophantine_solver.mac`'s header), the branch author **cannot**
   correct it from the branch and must edit the row.

**Why this is not part of item 2.** Item 2 covers the *other* two guards in
the same function — linear terms (`d ≠ 0` or `e ≠ 0`) and `a = 0` — and
presents itself explicitly as **the loud half** of the perfect-square gap:
"each confirmed to raise the stated error … these are the *loud* half of the
perfect-square gap". Every one of its five reproducers `error()`s. This case
raises nothing, passes every guard item 2 names, and returns a wrong answer,
so folding it into item 2 would falsify that item's own framing and hide a
correctness defect inside a missing-feature entry. Item 2's pointer at the
silent half used to name item 10; now that item 10 is RESOLVED it points
here.

The two items do share a fix site, and `perfect-square-linear-design.md`
already anticipates this shape — its "Output shapes" section
(`docs/perfect-square-linear-design.md:105-109`) specifies that `C = 0` /
`ρ = 0` branches emit a parametric family with `infinite_p = true`. Landing
item 2 is therefore a natural moment to land this, but it is a separate
defect with a separate severity and needs its own entry and its own
regression test.

**Related:** item 10 (RESOLVED) is the same defect — a degenerate product
`= 0` treated as a divisor enumeration — in `_solve_xy_only`; its fix was the
template. Item 2 is the missing-feature entry for the same function. Item 9
was the last open silent wrong answer and is now resolved too.

---

## 21. Follow-ups deferred from the `infinite_p` contract and item 17 work

(a) and (b) were raised during task review of the `infinite_p`-contract branch
and triaged by the whole-branch review as "real, but not merge-blocking";
(c) was created by item 17 and deferred for the same reason. All are recorded
here so they do not vanish with a branch's scratch ledger. None produces a
wrong answer today; all are traps for the next person to touch the area.

### (a) `%answer_infinite_p` falls through to a silent `false`

`diophantine_solver.mac:2281`. The case table covers the five type strings
`%classify_full` (`:239-259`) can return, and then ends in a bare `false)$`.
That fall-through is unreachable today precisely because `%classify_full` is
exhaustive — but the function's own docstring (`:2216-2223`) promises that a
new conic type "gets a row to fill in", and a silent `false` is the opposite
of that. A sixth type added to `%classify_full` without a matching row here
would report every instance of it as finite, with nothing raised and nothing
printed.

**Fix:** replace the trailing `false` with
`error("%answer_infinite_p: no row for conic type ", type_str)`. The whole
point of the contract is that infiniteness is *stated*; an unstated type
should be loud, not defaulted. Note the related trap one row earlier: the
hyperbolic row is the documented exception that reads emitted shape, and its
comment records that a *third* hyperbolic shape must extend that row or it
will silently derive `false` too. That is the same defect class inside a
single row, and it has since been **observed, not just predicted**: item 20's
parametric lines were exactly that third shape, and the row did derive `false`
for them until it was extended. Item 2's remaining outputs are the fourth.

### (b) Vacuous `infinite_p = false` assertions on sub-solvers — two of four discharged, two open

There were four, of which **two remain**: the assertions labelled
`"dispatcher factorization infinite_p=false"` and
`"legendre C2 infinite_p false"` in `test_diophantine_solver.mac`. The other two
were deleted by item 9's rewrite (see the Fix paragraph below); their former
line numbers no longer exist, so all four are described together in the past
tense here and identified by label rather than by line. Each asserted
`infinite_p = false` on a result produced by calling a *sub-solver* directly
(`%solve_hyperbolic`, `%solve_hyperbolic_legendre`) rather than the dispatcher.
Sub-solvers no longer write the key — deriving it is `%solve_diophantine_full`'s
job under the new contract — so `assoc` reads an ABSENT key, gets `false`, and
the assertion passes for the wrong reason. Each would keep passing if the
sub-solver's behaviour inverted entirely.

They were harmless: each has (or had) a load-bearing sibling on the same result
that pins the real behaviour — `"dispatcher factorization method"` and
`"legendre C2 no solutions"` for the two survivors, and a `solutions = []`
assertion apiece for the two now deleted — and
`test_known_class_loss_item9`'s header (since rewritten as
`test_class_coverage_item9`) already documented the deleted two as vacuous by
name. A fifth instance of the pattern had *no* sibling
and was fixed during the branch. The neighbouring assertions that were
converted read `member('classes, map(lhs, res))` instead, and that is the
correct form: presence, not value, because `assoc` cannot distinguish an absent
key from a stored `false`.

**Fix:** delete them, or convert them the same way if end-to-end coverage was
the intent. **Two of the four are done:** both sat in the block item 9 rewrote
(the last two equations of `test_class_coverage_item9`), on equations that now
return the live shape, so they were deleted and replaced by shape assertions.
**Two remain open** — the assertions
labelled `"dispatcher factorization infinite_p=false"` and
`"legendre C2 infinite_p false"`, each already sitting under a comment
describing this exact absent-key hazard — and this item stays open with them.

While here: the first survivor's label reads
`"dispatcher factorization infinite_p=false"`
but the call on the line above it is `%solve_hyperbolic(...)`, a sub-solver —
the surrounding comment says "THROUGH the dispatcher" and is wrong too. Nothing
depends on the label, but it is how a reader concludes the key is covered
end-to-end when it is not.

### (c) The instantiators' vestigial index argument

`diophantine_instantiate_recurrence(rec_sol, n, i, j)` and
`diophantine_instantiate_closed_form(cf_sol, n, i, j)` both still take an index
symbol as argument 2, and both now **ignore** it: item 17 made the index an
allocated symbol, which a caller cannot name, so each reads it off its own
input instead. The argument was kept so existing callers and tests would not
break in the same change that introduced the allocator.

An argument that is accepted and silently discarded is a trap — a caller who
passes the wrong symbol gets the right answer and learns nothing, and a caller
who reads the signature reasonably concludes the symbol matters.

**Fix:** drop it, making both three-argument functions, and update the four
call sites in the suite plus the two docstrings and the header API list. Small
and mechanical; deferred only because it is a public signature change and
nothing depends on it being done now. Note `diophantine_instantiate_closed_form`
still consults the argument in one place — the fallback for a degenerate closed
form with no free symbol — where the substitution is a no-op either way, so the
fallback goes with it.

**Related:** item 18 (bare data symbols, RESOLVED) and item 19
(`check_bool`/`check_not` silently no-op, RESOLVED) are the other two
follow-ups filed from the same branch, leaving this one the last of the three. Item 19 is the reason (b) is worth caring about: a suite
with no total-count assertion cannot tell a vacuous pass from a real one — and
item 17's implementation hit exactly that: a `check_not(..., boundp(u))`
assertion printed nothing at all instead of failing, because Maxima has no
`boundp` and a non-boolean condition makes the `if` in `check_not` evaluate to
neither branch.

## 22. `length(assoc(key, res))` kills the whole suite instead of failing one assertion — RESOLVED

**Resolved (2026-08-01), together with item 19 as this item asked.** The helper
is `%tst_nassoc(key, alist)` (`test_diophantine_solver.mac`, defined beside the
assertion primitives), returning `length` when the key holds a list and the
sentinel `-1` otherwise. `-1` is safe as a sentinel because a real length is
never negative, so a missing key reads as a one-assertion failure showing
`expected 2, actual -1`. Applied in one sweep to **all 18 sites / 19 reads**
(`:2276` carried two), pre-existing and item-9-added alike, per item 18's rule
that a half-swept vocabulary is worse than an unswept one.

**Guarded with `listp`, not with a presence test.** The item's fix direction
suggested `member('classes, map(lhs, res))`. That is not enough on its own:
`assoc` cannot distinguish an absent key from a stored `false` (the root cause
item 21(b) records), and `length(false)` is the crash either way, so the guard
has to be on the *value's shape*. `listp` covers absent, stored-`false` and
stored-non-list in one test, and all three are pinned. Measured while writing
it: `assoc` itself never errors on the shapes that reach it — it degrades to
`false` on an empty list and on a non-alist (e.g. `solve_diophantine`'s plain
list of `[x = …, y = …]` points) — so it needs no `errcatch`, and the helper
adds only a `listp(alist)` guard for a non-list argument.

**Verified against the item's own failure mode, not just by a green run.** The
same one-key mutation was applied to a site under both the old and new code:

| | old code | new code |
|---|---|---|
| outcome | `length: argument cannot be a symbol; found false`, batch dies | one `FAIL: legendre case8 classes` |
| `Results:` line | **not printed** | `674 passed, 1 failed` |
| item-17 assertions after the site | **0 ran** | **21 ran** |

That is the live observation this item was filed from — disabling item 9's
closure crashed the run and silently skipped `test_symbol_hygiene_item16` and
`test_param_alloc_item17` — reproduced and then shown fixed.

**Tests:** four shape pins in `test_harness_primitives` (present list key,
absent key, stored `false`, non-list value) plus one end-to-end pin reading
`'classes` off a finite solve that legitimately has no such key. Suite after
the sweep: **675 passed, 0 failed**, unchanged from before it — the sweep is
behaviour-preserving, as it must be.

The rest of this entry is the original report.

**Status: was open. Test-harness robustness, 18 sites in
`test_diophantine_solver.mac`. Filed during the item 9 work; deliberately not
fixed there, because fixing 5 of 18 sites leaves the same trap everywhere else
while making the suite look repaired.**

**Where:** every `length(assoc(<key>, <res>))` read in the suite — 18 lines
carrying 19 reads, since `:2228` has two. Thirteen are pre-existing (`:717`,
`:1574`, `:1751`, `:1760`, `:1769`, `:1779`, `:1781`, `:1940`, `:1947`,
`:1951`, `:2228`, `:2255`, `:2263`) and five were added by the item 9 work
(`:2832`, `:2847`, `:2865`, `:2879`, `:2906`). Note `:1574` reads `'seeds`
rather than `'classes` — the hazard is the unguarded `length(assoc(...))`
shape, not any one key. These line numbers will drift; the durable search is
`grep -n "length(assoc(" test_diophantine_solver.mac`.

**Issue.** `assoc` returns `false` for an absent key, and `length(false)` is a
hard Maxima error, not a value. So an assertion that *should* report "expected
2 classes, got the finite shape" instead **aborts the batch run**: no
`Results:` line is printed, and every test function scheduled after the crash
point never runs at all. Observed live, not theorised — disabling item 9's
closure to prove its pin was load-bearing crashed at `:2865` and silently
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

## 23. Terms above degree 2 were silently dropped — the solver answered a different equation — RESOLVED

**Resolved (2026-08-01), the same day it was found.** Found while scoping item
3 (single-variable support), not by a failing test — nothing in the suite
reached a non-quadratic input.

**Where:** `%extract_coeffs` (`diophantine_solver.mac`), the single choke point
`classify_form` and `%solve_diophantine_full` both reach through
`%classify_full`.

**Issue.** `%extract_coeffs` pulled `[a,b,c,d,e,f]` out with `ratcoeff` and
never checked that those six numbers **reproduce the equation**. Everything
downstream — classification, every solver, every emitted answer — reads only
the six coefficients; nothing looks at `eqn` again. So any term `ratcoeff`
could not represent was silently discarded and the library answered a
*different equation*, confidently. Measured on the public API before the fix:

| equation | extracted | reported | why it is wrong |
|---|---|---|---|
| `x³+y²−9` | `[0,0,1,0,0,−9]` | `x` free, `y = ±3` | `(1,3)` gives `1 # 0`; **loses** `(2,±1)`, `(−3,±6)` |
| `x³−y³` | `[0,0,0,0,0,0]` | **every** `(x,y)` | `(1,2)` gives `−7 # 0` |
| `x·y²−4` | `[0,0,x,y²,0,−4]` | `[]` | **loses** `(1,±2)`, `(4,±1)` |
| `x⁴−y²` | `[0,0,−1,0,0,0]` | `x` free, `y = 0` | `(1,0)` gives `1 # 0`; **loses** `(±1,±1)`, `(±2,±4)` |

Unsound *and* incomplete at once, with nothing raised — this project's worst
category. Note the third row is not a degree overflow at all: `ratcoeff`
returned `c = x`, a **coefficient containing a variable**.

**This falsified the header's standing claim.** Item 9's resolution note says
"**no known silent wrong answer remains** in the library". That was true of the
hyperbolic path it was about, and false of the library, for as long as this
existed. The lesson is the narrower one item 9 already stated in its fifth
reproducer: a green suite is evidence about the cases the suite covers, and
**no case in the suite was non-quadratic**.

**Fix: a residual check, not a `hipow`/degree test.**

```maxima
resid : ratsimp(expand(eqn - (a*v1^2 + b*v1*v2 + c*v2^2 + d*v1 + e*v2 + f))),
if resid # 0 then error("... not a quadratic in ", v1, " and ", v2,
                        " — unsupported terms: ", resid),
```

Two reasons for that shape. It is **item 4's own rule** — verify against `eqn`
rather than trusting rebuilt algebra — applied to the extraction item 4 is
about; the six-coefficient vector is the library's spine, and this is the one
place its faithfulness can be checked once for every caller. And it catches the
`x·y²` row, which a degree test would pass straight through, since the failure
there is a variable leaking into a coefficient rather than a degree overflow.
The residual is exactly the unrepresentable part, so it doubles as the error
message: `unsupported terms: x^3`.

**Loud, not silent, and deliberately so** — the same call as item 2's guards
before they were implemented. Rejecting a cubic is a missing feature; answering
it wrongly is a defect.

**No false positives.** The guard fires on nothing in the suite — 723
assertions, including the 125-equation corpus and both sweep grids. Unexpanded
and factored input was the specific worry and is pinned: `(x+y)²−1` extracts to
`[1,2,1,0,0,−1]` and `(x−y)(x+y−3)` extracts cleanly.

**Tests:** `test_degree_guard_item23` — six assertions that each bad shape now
raises (through `solve_diophantine` *and* `classify_form`, since both reach the
same choke point), six that legitimate forms still extract. Suite: **723
passed, 0 failed** (711 before).

**Follow-up, deliberately not done here.** Supporting degree > 2 is a different
and much larger project (Mordell, Thue, Pell-like quartics); this item only
makes the boundary honest. Item 3's single-variable path will need the same
guard one variable down — `x³−8` would otherwise extract as `0·x²+0·x−8` and
report "no solution" when `x = 2` is a root.

## 24. `test_solubility` has two pre-existing defects: a `break` that is a no-op, and a `+` that does not concatenate — RESOLVED

**Status: RESOLVED (2026-08-02).** Both fixed exactly as prescribed below:
`for i : 1 thru length(primes) unless obstruction # true do (…)` for (a), and
`sconcat("obstruction mod ", p)` for (b). Suite: **842 passed, 0 failed**
(833 before, plus 9 new in `test_solubility_item24`).

**Two corrections to the report, both found while fixing it:**

- **"No assertion in the suite pins a specific prime today" was wrong — two
  do**, and it was luck that they survived. Section D's
  `"obstruction mod 17 for 3x²-17y²-19"` and `test_full_integration`'s
  `"obstruction: prime 17"` both pin 17, but 17 is the *sole* obstructing
  prime of that equation in the scanned list, so first and last coincide and
  the behaviour change is invisible there. Had the item been fixed on the
  strength of that sentence without checking, the risk was real; the measured
  obstruction sets are what made it safe.
- **The predicted behaviour change needed a two-variable witness, and the
  report's own example is one-variable.** `x²−2` (obstructions
  {3,5,11,13,19,29}, reported 29, now 3) exercises only the item-3 route.
  The two-variable path — where both defects actually live — needed a search:
  multi-obstruction two-variable forms are uncommon. `x²−15y²−2`
  (obstructions {3,5}, reported 5, now 3) is the witness the new tests use,
  alongside `x²−21y²−5` and `3x²−5y²−11` from the same sweep.

**Tests added (9), in `test_solubility_item24`:** the first obstructing prime
on both paths, `stringp` plus exact message text on both, a check that the
reported prime genuinely obstructs (so a loop that exits *too* early cannot
pass by accident), and the two unchanged ends of the contract — bare `true`
for a soluble equation, and 17 still reported for `3x²−17y²−19`.

**Also updated:** item 5's loop-escape table (the `break` row now records the
site as fixed), `test_solubility`'s header comment, and `README.md`'s Public
API section — the last two documented a return shape that, per (b), the
function had never actually produced.

### Original report

**Where:** `test_solubility` (`diophantine_solver.mac:466`), the prime loop.

**Found while implementing item 3**, by an assertion that predicted the *first*
obstructing prime and got the last. Both defects are on the **two-variable**
path as well — the one-variable route added by item 3 only inherits them — and
neither produces a wrong answer, which is why nothing has caught them.

**(a) `break` is a bare symbol, so the early exit never happens.** The loop is

```maxima
for i : 1 thru length(primes) do (
  if obstruction # true then break,
  ...
  if not ok then obstruction : [p, "obstruction mod " + string(p)]
)
```

`break` is not a Maxima loop-control keyword — it is the *function* that enters
the interactive break loop, and written bare it evaluates to the symbol
`break`, doing nothing at all. Measured directly:

```
for i : 1 thru 5 do (if i > 2 then break, seen : endcons(i, seen))
  =>  seen = [1,2,3,4,5]
```

Two consequences. The scan always runs **all eleven primes** instead of
stopping at the first obstruction — pure waste, and `%local_test_p` is an
O(p) residue scan per prime. And because `obstruction` is overwritten each
time, the prime reported is the **largest** obstructing one of the eleven, not
the first. Measured on `x^2 - 2`, whose obstructing primes are
{3, 5, 11, 13, 19, 29}: it reports **29**.

This is the third instance of item 5's documented loop-escape hazard, and a
fourth mechanism its table does not list — that table covers `return`, `go`,
`unless`/`while` and `catch`/`throw`, but not a bare `break`, which looks the
most like a loop exit of any of them and is the only one that fails **silently**
(`go` at least errors). Item 5's table should gain the row.

**Fix:** `for i : 1 thru length(primes) unless obstruction # true do (…)`, per
item 5's own prescription — one line, no restructuring. Note this **changes the
reported prime** on existing two-variable inputs (`x^2-2` would report 3, not
29), so it is a behaviour change to make deliberately with the suite watched,
not a silent tidy-up. No assertion in the suite pins a specific prime today.

**(b) `"obstruction mod " + string(p)` does not build a string.** Maxima's `+`
on two strings is symbolic addition, not concatenation, so the second slot of
the returned pair is the unevaluated noun `"obstruction mod " + "29"`. Measured:

```
"abc " + string(7)   =>  "abc "+"7"
sconcat("abc ", 7)   =>  abc 7
```

So `test_solubility`'s documented return shape `[p, "obstruction mod p"]` — as
written in its own header comment, in `README.md`'s Public API section, and in
the `print_solutions` path that prints `assoc('obstruction, result)[2]` — has
never actually been a string. It prints acceptably, which is why it survived.

**Fix:** `sconcat("obstruction mod ", p)` (`string(p)` becomes unnecessary —
`sconcat` stringifies its arguments). This one is behaviour-preserving for any
caller that only reads slot 1 or prints slot 2.

**Tests:** item 3's `test_single_variable_item3` asserts *around* both defects
deliberately — it pins that an obstruction is found at a prime that genuinely
obstructs, rather than pinning the literal pair, so those assertions stay green
across either fix. Fixing this item should add assertions that pin the first
obstructing prime and `stringp` on the message.

## 25. Brute-force oracles run in the Maxima interpreter — compile the equation to Lisp instead — RESOLVED

**Status: resolved (2026-08-01).** The oracle is built, verified, and the
suite's oracles are converted to call it. Test-infrastructure performance.
Does not touch the library — only the oracles the suite checks it against —
so it cannot change an answer, only what we can afford to check. See
"Resolved" below for what the conversion itself found — it did not go the way
the earlier parts of this item predicted.

**The oracle is built and verified (2026-08-01).** (At this point in the work
no suite oracle was converted yet — see "Resolved" below for what changed.)
`dio_oracle.lisp` provides `dio_brute_force(a,b,c,d,e,f,box[,fixnump])`, a
compiled closure with the coefficients spliced in as literals and a
forward-differenced inner loop. Measured on `x²+10xy−11y²−12x−y−1`:
**0.002 s at box 300**, against 1.30 s for the `ratsimp(subst(…))` loop — about
**650×**. Verified against both incumbent oracles as exact list equality,
including the `c = 0` shapes `%brute_points` raises on. Suite: **801 passed, 0
failed** (783 before).

**Resolved (2026-08-01).** The conversion is done, and it did not go the way
this item predicted — twice.

**The obvious conversion was a regression, and measuring it is what caught
that.** `%brute_points` is not a naive sweep — it scans `x` and solves the
quadratic in `y`, so it is **O(box)**. Pointing the suite at the O(box²)
`dio_brute_force` above would have been a regression at the boxes the suite
actually uses. Measured over a 336-equation grid at box 60, the aggregate
cost was **0.278 s (Maxima) against 0.318 s (Lisp sweep)** for identical
results — **1.14× slower**, a real but modest regression. Per call at box 60
the gap looks larger — `%brute_points` 0.001 s against `dio_brute_force`
0.002 s, ~2× — but both numbers sit on the same ~1 ms clock tick, so that
ratio is resolution-limited and should not be read as a precise factor, only
as confirmation that the Lisp sweep loses here too. Either way the sweep
loses at the boxes the suite uses, which is the reason the design changed.
The crossover is near box 150; at the time of this decision, the suite's
sweeps ran at box 60 and 120 — see "Boxes raised" below, where this same
item later raises them to 3000, which only widens this margin further:
O(box²) degrades faster than O(box) as box grows, so it strengthens rather
than weakens the case against `dio_brute_force` here.
**The 650× figure earlier in this item was measured at box 300, on a shape
the suite does not use.**

**What shipped instead** is `dio_points` — that same O(box) algorithm, ported
to Lisp rather than run through `dio_brute_force`'s O(box²) loop. `c = 0` gets
a linear branch rather than the error `%brute_points` raises on it, which is
coverage the suite never had.

**Then the same mistake happened again, one level down.** `dio_points` was
first built the way `dio_brute_force` is: coefficients spliced into a
`lambda` as literals, `(compile nil …)` per call. That made the suite **0.7 s
slower**, not faster — the sweep calls it 576 times with different
coefficients each time, so nothing caches. Splicing amortises its ~0.85 ms
compile only when the inner loop it wraps runs box² times; this scan's own
loop runs box times, so the compile *was* the entire per-call cost. Replaced
with one ordinary function taking the coefficients as arguments, compiled
once when `dio_oracle.lisp` loads: measured **0.663 s → 0.001 s** over the
same 336-equation grid, **663×**, identical results. `dio_brute_force` keeps
its per-call-compile construction — its own inner loop does run box² times,
so the compile is amortised there.

**Both old oracles are kept as cross-check fixtures**, not deleted:
`dio_brute_force` because a dumb O(box²) sweep is obviously correct by
inspection, and `%brute_points` because it is the only remaining oracle not
written in Lisp, so a shared misconception in `dio_oracle.lisp` cannot pass
unnoticed.

**Boxes raised:** `test_legendre_non_primitive` 120→3000;
`test_hyperbolic_differential` 300→3000; `test_hyperbolic_sweep` 60→3000 (a
50× reach increase, across its full 576-equation loop).
`test_class_coverage_item9` **stays at 120** — not a cost problem but a
test-literal one: box 60 breaks its "brute force finds 6/4 points" anchors,
and box ≥ 300 breaks its "still finds exactly [0,0]" anchors on two
infinite-family equations, because those assertions pin brute-force
*output*, which is box-dependent by nature.
**No lost-solution defect was found at any box up to 3000** — every FAIL seen
while raising boxes traced to one of those two test-literal couplings, not to
`%points_in_box` missing a point the oracle found. That rules out a defect at
the boxes actually tried; it says nothing about boxes beyond 3000, which were
not measured.

Suite: **815 passed, 0 failed** (804 before this plan), wall time **35.35 s
median** against **35.9 s** before the plan started — slightly faster, and
reaching 50× further at the one site the suite loops 576 times over.

**The lesson worth carrying:** the first part of this item measured the
oracle in isolation and got a real number that was irrelevant, because it
profiled a shape the caller does not use. The conversion was then gated on
"per-call compile cost," which turned out not to be the deciding factor
either — the *algorithm* was. And the compile-cost trap then bit a second
time, inside the replacement oracle itself.

**Follow-up left open: `dio_brute_force` still compiles per call.** Measured
for the record: at box 60 the generic-function style wins (0.000 s against
0.002 s); at box 300 the spliced-and-compiled style wins (0.002 s against
0.003 s). The crossover is around box 300, and the cross-check that calls
`dio_brute_force` in the suite runs it at box 12 — well inside the region
where the generic style would win — so converting it too is a live follow-up.
Not done here: it would also delete the fixnum-guard machinery and its
assertions, including the non-discriminating-constant assertion the project
owner has already ruled on parking (see below).

**Parked review finding, and an idea for it, from building the fixnum fast
path.** The fixnum guard's bound is deliberately conservative, and one suite
assertion pins it less tightly than its name suggests: `guard covers the
difference term, not only the polynomial` uses a coefficient so large that the
polynomial term alone already exceeds `most-positive-fixnum`, so it would pass
even against a guard that dropped the difference term. The guard code itself
is hand-verified sound — it never accepts a box that wraps. A discriminating
constant, if the assertion is ever tightened, is `c = 6·10¹⁷` (polynomial term
2.4·10¹⁸ accepts, `max` 3·10¹⁸ accepts, summed 5.4·10¹⁸ rejects). The stronger
alternative, deferred as probably overkill: drop the closed-form bound
entirely and compute the exact extremum — differentiate the polynomial, solve
for its zeros in Maxima with bignums, and decide accept/reject exactly.

**Where:** every brute-force oracle in `test_diophantine_solver.mac`. Two shapes:

- `%brute_points(coeffs, box)` (`test_diophantine_solver.mac:2261`) — the O(box)
  scan over `x` that solves the quadratic in `y`. Used by
  `test_hyperbolic_differential` and the item 9 coverage tests, box 120–300.
- the O(box²) lattice double loops that evaluate the equation at every point,
  e.g. item 2's sweep (`:2621`) and item 20's completeness check, via
  `ratsimp(subst([x = xi, y = yi], eq)) = 0`.

**Idea.** Compile the equation once into a Lisp function over machine/bignum
integers and call *that* per lattice point, instead of asking Maxima to
substitute and simplify per point. Same arithmetic, none of the interpreter and
simplifier overhead, and Lisp bignums are the same bignums Maxima already uses,
so nothing is lost at large coefficients.

**Baseline measured (2026-08-01), single equation `x²+10xy−11y²−12x−y−1`, the
O(box²) shape. This is the pre-implementation PROTOTYPE** — a bare Lisp
`defun` loaded from a file, evaluating the polynomial fresh at every point,
with no forward differencing — **kept for the record, not superseded outright:
it measures a different thing from the built oracle above, and the gap
between the two is itself the evidence that forward differencing was worth
adding.**

| box | points | Maxima `ratsimp(subst(…))` | Maxima inlined arithmetic | Lisp `defun`, prototype, no forward differencing |
|---|---|---|---|---|
| 100 | 40,401 | 0.169 s | — | ~0 s |
| 300 | 361,201 | **1.30 s** | ~1.0 s | **0.005 s** |
| 1000 | 4,004,001 | (not run; ~14 s extrapolated) | — | **0.055 s** |

So ~**260×** at box 300 on this one equation, for the *prototype* — the built,
forward-differenced oracle (above) measures **0.002 s / ~650×** on the same
box and equation. The 0.005 s → 0.002 s drop is consistent with what forward
differencing bought: one subtraction and an increment per point instead of
re-evaluating the whole polynomial — though at box 300 that is three timer
ticks against two on a clock whose granularity here is ~1 ms, so the drop
alone is within the noise. Box 1000 is the pair to cite: the prototype's
0.055 s against the built oracle's measured **0.008 s** is about **7×**, well
outside that noise, and is the same comparison. Two things this table says
beyond the headline, both still true of the built oracle:

- **`ratsimp` is the minority cost.** Dropping it (hand-inlining the arithmetic
  into the loop, still in Maxima) only goes 1.30 s → ~1.0 s. The overhead being
  paid is Maxima's *loop and evaluator*, not simplification — which is why
  micro-optimising the oracle in Maxima is not the fix and moving the loop to
  Lisp is.
- **The gain buys box, and box is what the oracles are short of.** Item 2's own
  entry records two real solutions outside a ±40 box (`(143,−12)`,
  `(−49,20)`) and has to cover them with exact-set pins instead; box 1000 in
  0.055 s changes what a sweep can assert. Note the *shape* of the assertion
  stays directional (solver ⊇ brute force in box) for the same reason as before
  — a bigger box is still a box.

**Numbers above are one equation and one machine. Re-measure across the actual
sweeps before claiming a suite-wide speedup** — the suite's cost is spread over
many small oracles, not one big one. Per-call compile overhead **has now been
measured** (2026-08-01): 20 `dio_brute_force` calls at box 0 take 0.017 s
total, about **0.85 ms per call**, essentially all compile — the box-300 scan
itself is under 1.2 ms, so compile time already dominates a single call. A
sweep of thousands of equations pays thousands of compiles at ~0.85 ms each,
which materially changes how the conversion follow-up looks: whether
`compile`-per-equation still beats interpret-per-point at scale is no longer
an open unknown but a design question with a number attached. See "Resolved"
above — the answer turned out to depend on the algorithm's box-exponent, not
just on compile cost.

**There is a worked example in the old implementation — ask about it when
starting this.** `$dio_brute_force` in
`~/src/diophantine-old/dio_lisp_helpers.lisp:103` is a compiled exhaustive
`(x,y)` search over a box with the signature `(a b c d e f limit &optional
pos)`, and that repo also carries the packaging (`diophantine.asd`) for getting
Lisp alongside a `.mac` library. Item 1 already flags the same function for a
different purpose — it is the oracle its design doc wants for constructing an
extra-period triggering case — so both items want this built. **The intended
use of the old code is unsettled: ask before porting, copying or taking it as
the design.**

**Settled (2026-08-01), for the record:** the design
(`docs/superpowers/specs/2026-08-01-lisp-brute-force-oracle-design.md` §2)
took two things from the old code — literal splicing with zero-term elision,
and forward differencing — and deliberately left two others out: unguarded
`(declare (type fixnum …))` (silently wraps on real item-13-sized equations;
now an opt-in path with a construction-time guard instead) and compiling into
a clobberable global named function (this design returns a closure, so
oracles can coexist). Item 1's use of the same old function for extra-period
triggering is a separate, still-open question this item does not answer.

One mechanical fact found while measuring, worth not rediscovering: **`:lisp`
in a batch file reads a single LINE**, so a multi-line `defun` written after
`:lisp` fails with `incorrect syntax` on line 2. Lisp helpers have to live in
their own `.lisp` file and be brought in with `load("helpers.lisp")` — which is what
the old repo does. Under SBCL that `load` already produces native code, so no
separate `compile-file` step was needed to get the numbers above.

**Fix:** design a compile-to-Lisp evaluator taking the six coefficients (and,
if the degree guard of item 23 is ever relaxed, a general expression), expose it
to the suite as a helper alongside `%brute_points`, and convert the oracles to
it. Keep the existing Maxima oracles until the Lisp one is cross-checked
against them on a small box — the oracle is the thing everything else is
believed against, so it is the last place to accept an unverified rewrite.

**All three clauses of that "Fix" are done (2026-08-01).** The evaluator is
built and exposed as `dio_brute_force`, cross-checked against both existing
oracles as exact list equality. The existing oracles are converted — not to
`dio_brute_force` itself, but to `dio_points`, a second Lisp evaluator built
during the conversion once measurement showed `dio_brute_force`'s O(box²)
algorithm would have been a regression at the boxes the suite uses. See
"Resolved" above for the full story, including a second per-call-compile
mistake made and fixed inside `dio_points` itself.

## 26. `%pqa_periods` detected the period by rescanning a list — quadratic in the period length — RESOLVED

**Status: RESOLVED (2026-08-02).** Reported as "`150y²−47xy−107y−196x²−18x+78`
is very very slow to solve (60 seconds)" — an equation already in this file
twice, attributed to the wrong cause both times.

**Where:** `%pqa_periods` (`diophantine_solver.mac:1199`).

### Issue

The repeat test that closes the period was a linear rescan of everything seen so
far, with a *symbolic* comparison per element:

```maxima
hits : sublist_indices(seen, lambda([z], is(z = [P, Q])))
```

That is O(period²) Maxima-level comparisons per call. `seen` is a set-membership
test and nothing else — the index list `hits` was computed and then never read
beyond `# []`, and the period index is just the current `i`. An undeclared
subscripted symbol in Maxima is already a hashed array, so the same test costs
O(1) with no new machinery.

The reason it stayed invisible: every existing `%pqa_periods` assertion used
`D = 13`, whose period is 5. The defect needs a long period to show, and the
period of `√D` is bounded by nothing the caller controls.

### Measurements

`D = 119809` (prime, period **630**) is the discriminant of the reported
equation. `%form_norm1_seeds` runs **two** 2-period expansions per call, so
1260 rows is the live cost unit:

| | before | after |
|---|---|---|
| `%pqa_periods(0,1,119809,2)` | 0.852 s | **0.014 s** |
| one `%form_norm1_seeds` call | 1.9 s | ~0.03 s |
| the reported solve (24 such calls) | 50.9 s | **1.54 s** |

The cost split was measured directly, because the obvious suspect was the wrong
one — over 1260 items, the `sublist_indices` scan costs **1.04 s** while the
`endcons` beside it (item 15's quadratic) costs **0.003 s**. Item 15 is not
what was slow here.

### What this corrects elsewhere in this file

The reported equation was recorded under **item 12** as the `#scales × #roots`
product. It is not: it makes 2 scales × 24 roots = **24** calls, where item 12's
own reproducer makes 216. The attribution was inferred from item 11's table when
item 11 was resolved, and never measured. Item 12's status has been corrected.

Item 12's *own* reproducers were also inflated by this, since the per-call cost
it multiplies was the thing at fault:

| equation | item 12 recorded | now |
|---|---|---|
| `x²−1621y²−900900` | 13.6 s | **1.76 s** |
| `9y²+42y−425x²+5100x−15226` | 1.8 s | **0.47 s** |
| `−48y²−13xy+16y+44x²−28x+20` | 3.20 s | **0.42 s** |
| `150y²−47xy−107y−196x²−18x+78` | 52.0 s | **1.65 s** |

Call counts are unchanged in every row. Item 12 remains open but is now a much
smaller item than its entry describes, and should be re-profiled before anyone
works on it.

**`%pqa` was deliberately left alone.** It has the same O(n²) shape
(`member([P,Q], seen)` plus `endcons`), but with a Lisp-level equality instead of
a symbolic one it measures 0.015 s at this same `D` — 20× cheaper than what was
removed, and not on any measured hot path. That is item 15's territory.

### Tests

`%tst_pqa_periods_scan` — the old scan kept as test-only code, differing from the
live version *only* in the detection step — is the differential oracle, asserted
as exact list equality (row order is contract: `%form_norm1_seeds` indexes
`row[5]`, `row[6]`, and "two periods" is meaningless without it). Asserted over
a sweep of `(P0,Q0) ∈ {(0,1), (1,2), (−1,2)}` × 15 values of `D` × `nper` 1..3,
and again at `D = 119809` where the old assertions could not reach.

`test_pqa_long_period_item26` adds the two wall-clock budgets — 0.3 s on the
unit expansion, 8 s end to end — each paired with a correctness assertion
(period length 630, `infinite_p`, 24 classes, and every emitted seed substituted
back into the equation), because a budget alone would pass on a solver that had
learned to return garbage quickly. No exact-set oracle: the seeds run to tens of
digits, the same constraint as item 11's test.

Both budgets were watched to FAIL first, at 0.86 s and 52.2 s.

Suite: **826 passed, 0 failed** (818 before), wall time **32.20 s** — *down*
from 35.45 s despite the new end-to-end test, since other suite cases exercise
`%pqa_periods` too.

## 27. RESOLVED — the elliptic scan replaced by a congruence solve

**Resolved** by `%solve_elliptic_congruence`, per
[`superpowers/specs/2026-08-02-elliptic-congruence-design.md`](superpowers/specs/2026-08-02-elliptic-congruence-design.md).
The scan is retained as `%solve_elliptic_scan_path` and is now the differential
oracle for the path that replaced it, exactly as item 6 kept
`%solve_hyperbolic_old_path`.

| equation | solutions | scan | congruence |
|---|---|---|---|
| `x²+xy+y² = 194963444966161417` | 12,288 | 18.4 s | **1.99 s** |
| `x²+xy+y² = 20081234831514625951` | 24,576 | ~5 min | **5.10 s** |

Every row of the acceptance set below now passes, including the last one, which
this entry filed as intractable.

**What the item got right:** the diagnosis, the fix direction, and the projected
arithmetic. `2048 roots × 6 units = 12288` is exactly what the implementation
does.

**What it got wrong, and worth recording:** the warning that
`%form_class_roots_maxroots = 4096` would bind. It does not — the guard caps
roots *per prime power* inside `%form_class_roots_pp`'s `p | 2a` branch, while
`%form_class_roots` CRT-combines across primes uncapped, and each of the twelve
primes in the k=12 row contributes 2 roots. The constant was left alone.

**What the item did not anticipate:** the `member`-based dedup inherited from the
hyperbolic path costs 4.244 s on the 24,576-point row and removes nothing —
twice the entire solve. It is hashed here. **The hyperbolic path still has the
`O(n²)` version and should get the same treatment; that is item 28.**

> **The "same treatment" clause did not survive its own measurement.** Item 28
> is CLOSED without a code change: on the hyperbolic path the `member` costs
> ~1% and removes ~half the points, because that path's per-point cost is
> 2.0 ms against the elliptic path's microseconds. Same symptom, different
> situation.

**Also settled:** no `%form_coset_closure` analogue is needed. Item 9 exists
because the PQa scan leaves the seed set partial before the integrality gate;
the definite enumeration is complete, so there are no cosets to close.

Suite: **903 passed, 0 failed** (859 before).

**Where:** `%solve_elliptic` (`diophantine_solver.mac:804`) and the scan it
delegates to, [`dio_elliptic.lisp`](../dio_elliptic.lisp).

**This is not item 13 reopened.** Item 13's complaint was that the scan ran in
the Maxima interpreter, and that is fixed — the constant fell ~290×. What
survives is the *asymptotics*, which item 13 explicitly recorded as "still the
right fix directions **if** a large-`|f|` case ever matters; they are simply no
longer urgent." A case now matters, so this is filed separately rather than
reopening a resolved entry.

**Measured, 2026-08-02.** Asking for an ellipse with more than 10,000 integer
points:

| equation | solutions | scan | time |
|---|---|---|---|
| `x²+xy+y² = 194963444966161417` | 12,288 | 1,019,708,311 | **18.4 s** |
| `31x²+11xy+y² = 194963444966161417` | 12,288 | 1,019,708,311 | **30.9 s** |

Both verified point-by-point. The constant is `7·13·19·31·37·43·61·67·73·79·97`
— eleven distinct primes ≡ 1 (mod 3). For `x²+xy+y²` the representation count
is `6·∏(aᵢ+1)` over primes ≡ 1 (mod 3), so a squarefree `n` with `k` such
primes has **exactly `6·2ᵏ`** solutions, and `k = 11` is the first to clear
10,000. The two rows differ only by the unimodular shear `y → y+5x`, which
preserves the solution set exactly; the extra 12 s is wider arithmetic on the
larger `y`, not a longer scan.

**A billion scan steps for 12,288 answers is the whole argument.** The work is
`Θ(√n)` while the output is `O(n^ε)`.

**One more prime and it falls off a cliff**, projected from the same formulae
(not measured — that is the point):

```
k = 12   n = 20081234831514625951      24,576 solutions
         scan = 10,348,909,077 iterations        (~10× the above, so ~5 min)
         max Δ_y = 80324939326058503804
         most-positive-fixnum = 4611686018427387903
```

so `Δ_y` crosses into **bignum** and the per-iteration constant rises on top of
the 10× step count. `dio_elliptic.lisp` is *correct* there — it declares no
types anywhere, deliberately — just slow. Compiling bought two orders of
magnitude; the next order has to come from the algorithm.

**Fix direction: the same move item 6 already made on the hyperbolic path.**
That item replaced an `O(m)` orbit walk with a congruence solve, and the
elliptic path simply never got the same treatment. Representations of `n` by a
primitive form of discriminant `Δ` correspond to the roots of `b² ≡ Δ (mod 4n)`:
each root `b` gives the form `(n, b, (b²−Δ)/(4n))`, which has discriminant `Δ`
and represents `n` at `(1,0)`; reduce it, and if it is equivalent to the target
form, carry `(1,0)` back through the reduction to get a representation. **Cost
follows the factorisation of `n`, not its square root.**

**Both primitives already exist and are already sub-linear**, which is what
makes this a project rather than a research problem:

- `%sqrt_mod` (`diophantine_solver.mac:1170`), per
  [`modular-sqrt-design.md`](modular-sqrt-design.md);
- `%form_class_roots(a,b,c,m)` (`diophantine_solver.mac:1531`) — all `T` with
  `aT²+bT+c ≡ 0 (mod m)`, whose header already states that its "cost follows
  the factorization of m and is at worst linear in the largest prime and in
  each exponent — never in `m` itself."

**Projected**, and worth stating so it can be refuted: the 12,288-solution case
has ~2,048 roots of `b² ≡ −3 (mod 4n)`, each yielding 6 representations through
the unit group of the Eisenstein order — `2048 × 6 = 12288`, which is exactly
the measured count. So the replacement should do ~2,000 congruence roots where
the scan does ~10⁹ steps.

**Do not start without a design doc**, per item 13's own warning — this is a
real project, and the pieces that need writing down are: reduction and
equivalence testing for definite forms; recovering the transforming matrix
(not just the equivalence verdict); the unit group by discriminant (`Δ = −3`
has 6 units and `Δ = −4` has 4, which is why the hexagonal form beats the
circle by exactly 3/2 and why any per-class count must not hardcode ±1);
non-primitive `n` and imprimitive forms; and `d, e ≠ 0`, where completing the
square lands on a *coset* of the lattice rather than the lattice itself.

**Keep the scan.** It should stay as the differential oracle for the new path,
exactly as `%solve_hyperbolic_old_path` was retained for item 6 — it is now
fast enough to be a usable cross-check at moderate `n`, which it was not when
item 13 was filed.

**Acceptance set**, all with known exact counts from `6·2ᵏ`:

| equation | solutions |
|---|---|
| `x²+xy+y² = 53599` | 96 |
| `x²+xy+y² = 1983163` | 192 |
| `x²+xy+y² = 85276009` | 384 |
| `x²+xy+y² = 194963444966161417` | 12,288 |
| `31x²+11xy+y² = 194963444966161417` | 12,288 |
| `x²+xy+y² = 20081234831514625951` | 24,576 (currently intractable) |

The last row is the target: it should become fast, and it is the one case here
the current path cannot deliver in reasonable time.

## 28. CLOSED — the hyperbolic dedup is `O(n²)`, measured, and the quadratic cannot matter

**Where:** `%solve_hyperbolic_legendre` (`diophantine_solver.mac:2691`), the
`for pt in raw do ... if not member(cn, uniq)` canonicalise-and-dedup loop.

**No code was changed.** The item asked for a measurement before a fix; the
measurement was taken on 2026-08-08 and says do not fix it. The list version
stays.

### Original report

Item 27 measured the same pattern on the elliptic path: `member` against a
growing list costs 4.244 s on 24,576 points and removed nothing. The elliptic
path now uses a hashed array following `%pqa_periods`' precedent, including the
load-bearing `local(seen)`.

The hyperbolic path still has the list version. It has not been measured as a
bottleneck — hyperbolic class counts are small, so this may well be
theoretical — so **measure before changing it**. The fix is mechanical if the
measurement justifies it; item 27 deliberately did not smuggle it in.

Note one difference that makes this less than a copy-paste: the hyperbolic dedup
keys on `%canonical_seed(pt, Pm, sh)`, not on the raw point, so the hash key is
the canonicalised seed and the canonicalisation cost stays per-point either way.

### The measurement

Instrumented copy of the library, `elapsed_real_time()` around the
canonicalisation and the `member` separately, so the two halves of the loop are
attributed independently.

**Across the whole suite** — 792 calls reach that loop:

| | |
|---|---|
| largest `raw` seen | **141** |
| total raw points, all calls | 9,437 |
| total time in the entire dedup loop | **0.775 s of a 48 s run** (1.6%) |
| of which `member` | below the clock |

**Constructed worst cases**, scaling item 12's reproducer
`x² − 1621y² − 900900k` to force `raw` up by two orders of magnitude over
anything the suite reaches:

| `raw` | `uniq` | `%canonical_seed` | `member` | whole solve |
|---|---|---|---|---|
| 896 | 432 | 0.056 s | 0.005 s | 1.76 s |
| 1500 | 720 | 0.094 s | 0.009 s | 2.98 s |
| 2512 | 1200 | 0.150 s | 0.031 s | 4.98 s |
| 5040 | 2400 | 0.316 s | **0.112 s** | 10.35 s |

Both asymptotics are confirmed, not assumed: doubling `n` from 2512 to 5040
multiplies `member` by 3.6 (quadratic, `c ≈ 4.6e-9 s`) and `%canonical_seed` by
2.1 (linear).

### Why the quadratic can never dominate

**The rest of the solve is itself linear in `raw`, at ~2.0 ms per point** —
`total_s/raw` is 1.96, 1.98, 1.98, 2.05 ms across the four rows above. That is
three orders of magnitude more per point than the quadratic's coefficient, so
the fraction `member` takes is `4.6e-9·n² / 2.0e-3·n` = **`2.3e-6 · n`**:

- 1% of the solve at `raw ≈ 4,300`
- 10% at `raw ≈ 43,000` — a solve that would itself take **~90 seconds**

There is no input that makes this loop hurt without first producing a solve
nobody would wait for. **The fix would buy under 1% on anything realistic**, at
the cost of a hash array and a `local(seen)` declaration.

**This is the opposite of the elliptic case that motivated the item.** There
`member` cost 4.244 s *and removed nothing*. Here it costs ~1% and does real
work: the dedup consistently collapses `raw` by ~2.1× (896→432, 1500→720,
2512→1200, 5040→2400), from `%form_norm1_seeds`' negation append and the coset
closure. In the suite it is a no-op on 193 of 792 calls, but never across the
expensive ones. The shared symptom — `member` against a growing list — pointed
at two different situations, and only one of them was a bottleneck.

### Two things this turned up that the entry did not anticipate

1. **`%canonical_seed` is ~3× the `member` cost at every size measured** —
   63–74 µs per point, linear, ~3% of the solve. The entry noted the
   canonicalisation cost "stays per-point either way" as a caveat about the
   hash key; it is in fact the dominant term of the loop it was filed against.
   Hashing removes the cheaper half.
2. **The scale loop is 95% of the solve.** Stage timing at `raw = 5040`:
   scale loop 12.230 s, `%form_coset_closure` 0.000 s, integrality gate
   0.046 s, dedup 0.547 s. That 12.2 s is `%form_class_roots` +
   `%form_norm1_seeds` — **item 12's territory**. Anyone who arrives at
   hyperbolic performance through this item is at the wrong door.

### This also discharges item 29's deferral

Item 29 left `%solve_hyperbolic_legendre`'s `endcons` accumulation
(`diophantine_solver.mac:2656`) untouched "for the same reason as item 28 —
unmeasured there". It is measured now and it is the same answer: the
integrality gate that accumulates `lifted` one `endcons` at a time is
**0.046 s of a 10.35 s solve** (0.4%) at 5040 points, and the scale loop's own
`raw : endcons(...)` extrapolates from item 29's measured constant
(`c ≈ 1.0e-9 s`) to ~0.026 s at the same size. Neither is worth touching, and
neither should be re-filed.

**Caveat carried forward, in this file's tradition:** these numbers say the
quadratic is harmless *at the sizes `raw` reaches on this path*, which is a
claim about `%form_square_scales` × `%form_class_roots` × `%form_norm1_seeds`
staying small. If a future change makes the hyperbolic path emit tens of
thousands of raw seeds, the `2.3e-6 · n` formula above is how to re-decide —
but the 2.0 ms/point linear cost would be the emergency, not the dedup.

## 29. RESOLVED — half the congruence solve was list plumbing, and a sort I measured wrong

**Where:** `%solve_elliptic_congruence` and `%elliptic_sort`
(`diophantine_solver.mac`).

Profiling the k=12 row after item 27 landed — Maxima stage timing, `sb-sprof`
in both `:cpu` and `:alloc` mode, and a differential A/B — found **53% of the
solve was list plumbing, not number theory**:

| | before | after |
|---|---|---|
| k=11, in suite | 1.90 s | **1.12 s** |
| k=12, in suite | 4.92 s | **2.32 s** |
| k=12, standalone | 3.86 s | **1.84 s** |

**Two causes, both mine, both from item 27.**

`endcons` accumulation is superlinear — it copies the whole list every call.
Building `raw` and `out` a point at a time cost 1.21 s of the 3.8 s; in isolation
3,000 points cost 0.016 s but 24,576 cost 0.612 s, and `:alloc` mode put
`ENDCONS-IMPL` at **71.6% of everything the solve allocated**. Item 27 hashed the
`member` dedup and left the accumulation feeding it — the `member` was the
visible half of one mistake. Fixed with `cons`, and **no `reverse`**: `out` is
sorted anyway, and `raw`'s order reaches `out` only through a dedup whose
duplicates are the same point.

`%elliptic_sort`'s header claimed it was "measured at 0.014 s for 24,576 points,
so it is free next to the solve". **That measurement was of the wrong thing** —
`sort(pts)` with the default comparator, not the interpreted `lambda` the
function actually used, which costs 0.81 s, or 20% of the solve. Expressing the
contract through the default comparator (negate y, sort, negate back) gives
0.075 s and byte-identical output.

**What is left is real.** ~1.8 s of genuine work: `%form_class_roots` 0.36 s,
`%form_reduce_definite` 0.76 s (4,096 forms, 56,844 Gauss iterations — 13.9 per
form, correct `O(log)` behaviour), `%definite_rep_ones` 0.21 s, pullback 0.43 s.
`sb-sprof` shows even that is dominated by Maxima's symbol-plist dispatch
(`GET3`, `GETL`) with **no arithmetic routine anywhere in the top 28 self-time
entries** — the same signature item 13 found in the scan. Replacing the
reduction's `U . matrix(...)` with inlined scalar updates was measured and is
**not** worth it: 0.190 s vs 0.181 s over 56,844 reps. The cost is the
interpreted loop body, not the matrix.

**Not done, deliberately:** `%solve_hyperbolic_legendre` has the same `endcons`
accumulation (`diophantine_solver.mac:2656`). Untouched for the same reason as
item 28 — unmeasured there, and hyperbolic class counts are small. Measure first.

> **Measured on 2026-08-08 during item 28, and the answer is leave it alone.**
> At `raw = 5040` — an order of magnitude past anything the suite reaches — the
> integrality gate's `endcons` accumulation is 0.046 s of a 10.35 s solve, and
> the scale loop's own accumulation extrapolates from the `c ≈ 1.0e-9 s`
> constant measured above to ~0.026 s. The hyperbolic path's cost is 95% scale
> loop (`%form_class_roots` + `%form_norm1_seeds`, item 12). See item 28 for the
> full table.

Suite: **903 passed, 0 failed** — unchanged, which is the point; output is
identical on all 12 elliptic shapes checked directly, including both large rows,
the `Δ = −20` class filter, the rung-3 tuple and the negative-definite branch.

## 30. `TODO.md` is 220 KB in one file — split it into an index plus one file per item

**Where:** this file. 3,854 lines, 219,837 bytes, 29 items as of item 29.

It has stopped being findable. The five longest items are 5 (267 lines), 16
(251), 17 (245), 25 (223) and 13 (206); reading any one of them means scrolling
past the others, and an agent that greps for a symbol gets hits from six
unrelated entries.

**Proposed layout.** `docs/TODO.md` keeps the preamble narrative and becomes a
table of contents — one line per item: number, title, status (OPEN/RESOLVED),
link. Each item body moves to `docs/todo/NN-slug.md`.

**Three constraints the split must respect.**

1. **Item numbers are the identity and may not be renumbered.** They are
   compiled into the source: 78 `TODO item` references in
   `diophantine_solver.mac` and 31 in `test_diophantine_solver.mac`. The number
   must lead the filename so `item 13` maps to a file by inspection.
2. **The cross-references are dense** — 224 `item N` mentions inside this file
   alone. They become links, or they stay as prose and the reader resolves them
   through the index; either is fine, but a half-converted state is worse than
   neither. Whatever is chosen must be applied in one sweep.
3. **The preamble is not a table of contents.** It is a running record of how
   this file's own claims have gone wrong — stale numbers, attributions written
   during another item's resolution, "no known silent wrong answer" claims that
   were superseded. It is the most load-bearing prose here and it belongs in the
   index, at the top, unabridged.

Grep still works afterwards (`grep -r docs/todo/`), and `git log --follow` per
item file becomes possible, which is a gain.

**Open question, decide before starting:** whether RESOLVED items move to
`docs/todo/resolved/` or stay alongside the open ones with the status in the
index. Recommendation: stay put — the resolutions are the measurements, and
several open items are only legible next to the resolved one that corrected
them.

## 31. The library sets `display2d : false` on load — a global side effect on the caller's session — RESOLVED

**Resolved (2026-08-08, Task 3 of the packaging plan).** The line is deleted.
`print_solutions`' output was re-read once under 2-D and confirmed merely
*different* rather than broken, per the policy below. The suite sets its own
`display2d : false$` (`test_diophantine_solver.mac:2`) and was already
self-sufficient, so nothing there changed.

**It was not merely a hygiene fix — this is the correction worth recording.**
`display2d : false$` carries an assign-hook lambda in Maxima's `globals.lisp`
that `$translate_file` cannot print, so the same line that was rewriting the
caller's session also aborted the ASDF *compile* path (`asdf:load-system`)
outright with `#<function ...> cannot be printed readably`. Deleting it for
item 31's own stated reason — a library must not silently reconfigure its
caller's output mode — turned out to be the first of three preconditions for
item 33's compile-path correction below; see that item for the full chain.
Suite after the change: **911 passed, 0 failed** (three more than the 908
this item inherited, from Task 5's corpus work, not from this deletion).

The rest of this entry is the original report.

**Where:** `diophantine_solver.mac:101`.

Loading this library silently reconfigures the caller's output mode. A library
must not do that: the setting belongs to whoever owns the session, and someone
who loads the solver in an interactive wxMaxima session to solve one equation
gets flat output for the rest of their session with no indication why.

**It is the only such assignment** — a sweep for top-level `sym : val$` in the
file finds nothing else, so this is a one-line removal, not a policy sweep.

**Nothing in the project depends on the library setting it:**

- `test_diophantine_solver.mac:2` sets `display2d : false$` itself, before it
  loads the library. The suite is already self-sufficient.
- The library never reads `display2d`.

What still has to be checked before deleting the line: the 77 `print`/`sconcat`/
`string` sites, principally `print_solutions`, were all written and eyeballed
under 1-D output. Removing the line does not change the suite (which sets its
own), but it does change what a caller sees, so re-read `print_solutions`'
output in 2-D once and confirm it is merely different rather than broken.

**Policy to record with the fix:** anything that wants 1-D output — a batch
script, an agent's exploration, the suite — sets it in its own preamble. The
one-line assignments at the top of the ~17 scratch `.mac` files in the project
root are already doing exactly that and are correct as they stand.

## 32. No Maxima-style documentation — the public API is invisible to `?`

**Where:** nothing exists yet; `README.md`'s API table is all there is.

`? solve_diophantine` finds nothing, which is the first thing a Maxima user
tries. The convention for a share package is texinfo: `share/template.texi` in
the Maxima tree is the skeleton, and `share/logic/logic.texi`,
`share/contrib/elliptic_curves/elliptic_curves.texi`,
`share/contrib/integration/abs_integrate.texi` and
`share/contrib/symplectic_ode/symplectic_ode.texi` are worked examples of the
house style — `@deffn {Function} name (args)`, a description, an example block,
a category line.

**Scope:** the ten public names listed in `diophantine_solver.mac`'s header —
`solve_diophantine` (both arities), `solution_set`, `classify_form`,
`test_solubility`, `print_solutions`, `diophantine_closed_form`,
`diophantine_instantiate_recurrence`, `diophantine_instantiate_closed_form`,
and the `diophantine_verbose` switch. The internal `%`-prefixed functions are
deliberately out of scope.

**The part to settle first, because it decides the work:** how an out-of-tree
package gets its `.info` into Maxima's index so `?` finds it. In-tree share
docs are built by the Maxima doc Makefile and folded into the manual's index;
a package living in its own repository has to either ship a built `.info` plus
an index entry that Maxima's `describe` can search, or accept that `?` will not
find it and document loading it explicitly. Find out which before writing 400
lines of texinfo against the wrong assumption. Ties into item 33 — packaging
and doc installation are the same question asked twice.

> **Start from `../diophantine-old/diophantine.texi`, not from
> `share/template.texi`** (noted 2026-08-08). The predecessor already has a
> texinfo file for this same library, with the `@menu` / `@node` / `@section`
> skeleton filled in and an introduction written for exactly our equation
> shape. **It is a partially-filled template, not a finished document** — it
> still carries the template's own commentary at the top, and `MYTOPIC`
> survives in a live node line:
> `@node Introduction to diophantine, Functions and Variables for MYTOPIC, Top, Top`.
> So it is a starting point that saves the skeleton work and nothing more; the
> `@deffn` bodies for our ten public names are still to be written. Item 33's
> resolution now targets maxima-asdf, so ask there whether it installs
> documentation — that is the open question above, and it is the same question.

> **A lead for the open `.info`/`describe` question, found while resolving
> item 33 and not pursued (2026-08-08):** maxima-asdf ships an `info-index`
> ASDF component that copies a `<system>.info` file alongside the compiled
> output — plausibly the mechanism that gets an out-of-tree package's docs
> into `describe`'s index. Worth starting from when this item is picked up;
> item 33's own resolution did not need it, since it targets
> `load-source-op`, not the compile path `info-index` presumably hooks.

## 33. The project is not a loadable package — it is one `.mac` file in the working directory — RESOLVED

**Resolved (2026-08-08, Tasks 1–4 of the packaging plan).** The package now
ships `diophantine_solver.asd` (maxima-asdf's `:maxima-file` component type),
`%dio_load_sibling` — a witness-checked loader (`diophantine_solver.mac:150`,
landed Task 2) replacing the hand-rolled `load_pathname` concatenation this
item opened with — and a three-route README Install section. Four
corrections, all measured:

1. **Plain ASDF suffices — no Quicklisp.** `maxima-file.lisp`, the file
   defining maxima-asdf's `:maxima-file` component, is a standalone 33-line
   ASDF system with no Quicklisp dependency. `(require :asdf)` on this Maxima
   gives ASDF 3.3.1, and `asdf:oos 'asdf:load-source-op "diophantine_solver"`
   loads and solves from `/tmp` with no further glue.
2. **`is(x='x)` is true when `x` is *unbound*, not when it is bound** — this
   item's own earlier draft read the predecessor's `diophantine.mac:30` guard
   (`if is(using_asdf_loading='using_asdf_loading) then
   load(dio_lisp_helpers)`) backwards. Measured: `is(foo='foo)` is `true` for
   an unbound `foo` and `false` once `bar:1$` has run. So the guard fires
   exactly when the flag is **not** set — it is a user opt-out, never bound by
   maxima-asdf itself — and the predecessor's own measured
   `dio_lisp_helpers not found` failure was that guard firing as designed, not
   a mask hiding a defect. We do not copy the idiom; `%dio_load_sibling`'s
   witness check replaces it.
3. **`hyperbolic_examples.mac` is a live corpus, not scratch.**
   `test_diophantine_solver.mac:3222` loads it as the pinned 125-equation
   soundness corpus, and it is part of the gate; it stayed at the package root
   through the Task 1 scratch sweep for exactly that reason, while 44 other
   tracked files moved to `scratch/`.
4. **`%dio_load_sibling(fname, witness)` replaces the `load_pathname`
   workaround.** All four load modes resolve — bare name from the project
   dir, absolute path, after the `push` install idiom, and batched
   (`load_pathname = false`, the one the old code got wrong) — and a missed
   sibling load is now a loud named error instead of a silently undefined
   `%elliptic_scan` and every elliptic solve broken.

**A fifth correction matters most, and it postdates the other four — it
corrects this resolution's own earlier draft and the design spec, not just the
original item text.** Every draft before 2026-08-08's second pass, and
`diophantine_solver.asd`'s own header until this correction, said the ASDF
*compile* path (`asdf:load-system`, i.e. `load-op`/`compile-op`) was
**refused** for three measured reasons: (1) `display2d : false$` carried an
assign-hook lambda `$translate_file` could not print, aborting translation
outright; (2) with that line gone, `load_pathname` is `false` under
`$translate_file`, so the hand-rolled sibling load missed and the compilation
unit aborted on `dio_elliptic.lisp not found`; (3) what did get through left
top-level assignments unexecuted, so `x^2-991*y^2-1` came back
`form_automorph: kbound must be a positive integer, got %automorph_kbound` —
a wrong answer.

**That is now FALSE, and it is instructive why: the three reasons were one
causal chain, and this plan's own earlier tasks dissolved it without setting
out to.** Task 3 deleted `display2d : false$` (item 31, above) — reason 1
gone. Task 2 wrapped the sibling load in `errcatch`, so a miss no longer
aborts the compilation unit; independently, `diophantine_solver.asd` lists
`dio_elliptic` (and, since Task 7, `dio_hyperbolic_seed_search`) as their own
`:file` components ahead of `diophantine_solver` itself, so by the time the
`.mac`'s own `%dio_load_sibling` calls run under translation, both witnesses
are already `fboundp` and the checks pass regardless of `load_pathname` —
reason 2 gone twice over. Reason 3 was never an independent translator
defect: it was a *consequence* of the aborted compilation unit leaving
top-level assignments unexecuted, so once 1 and 2 stopped aborting the unit,
reason 3 stopped happening too.

**Verified directly, not merely inferred from the chain being broken:** the
134-tuple corpus (the pinned 125-equation `hyperbolic_examples.mac` set plus 9
extra cases) solved under a normal `load()` and under `asdf:load-system` give
**byte-identical answers — 376 KB of output** — once the `%z`
solution-parameter counter is normalised (item 17's allocator makes that
counter vary between runs by design, so that is expected difference, not a
defect).

**`load-source-op` remains the documented and supported route regardless, and
that is a choice, not a fallback:** the 912-assertion suite exercises
`load()`/`load-source-op`'s behaviour (`load_pathname` set, nothing
translated) on every run, and it does not exercise `load-system` at all. The
honest statement is not "the compile path works now, so it is supported" — it
is: **the packaging work in this plan made the library translatable as a side
effect of fixing items 31 and 33's own load path, and the spec's "refused"
claim did not survive contact with that fix.** `diophantine_solver.asd`'s
header carries this correction in full, including the exact translator
warnings and the two equations spot-checked.

The rest of this entry, below, is the original item and the design decision
that led to the resolution above — kept for the record.

**Where:** `diophantine_solver.mac`, and the sibling loads at
`diophantine_solver.mac:113` (`to_poly_solve`), `:141` (`dio_elliptic.lisp`).

Today the documented way in is `load("diophantine_solver.mac")$` from *this*
directory. The library already carries the scar tissue of not being a package:
the `dio_elliptic.lisp` load resolves against `load_pathname` with a
hand-rolled `pathname_directory` concatenation and a `false` fallback for the
batched case, because a bare `load` "works when the caller happens to sit in the
project directory ... and fails everywhere else" — measured, and the failure was
silent enough to leave every elliptic solve broken. That comment is a packaging
problem written as a workaround.

**Precedent to read, both in the installed Maxima tree:**

- `share/odepack/` — `odepack.asd` with a real `defsystem`, plus
  `load-odepack.lisp` to bootstrap it. The only `.asd` in the share tree, so it
  is *the* in-tree answer to "how does a Maxima package become ASDF-loadable".
- `share/contrib/elliptic_curves/` — the plain-package shape: `.mac` + several
  `.lisp` + `rtest_elliptic_curves.mac` + `elliptic_curves.texi` in one
  directory. This is the layout items 32 and 34 also point at.
- Robert Dodier's GitHub Maxima packages, per the request — not yet consulted.

**One fact to check rather than assume:** the manual entry for `load` documents
only `file_search_maxima` / `file_search_lisp` and `.mac`/`.lisp` handling, and
says nothing about `.asd`; `?? asdf` finds no manual topic at all. So "ASDF
loadable" may mean shipping an `.asd` *and* a small loader, as odepack does,
rather than `load("diophantine_solver.asd")` working out of the box. Establish
that before designing.

### DECIDED (2026-08-08): target Robert Dodier's maxima-asdf

And the best precedent is not in the share tree at all — it is
**`../diophantine-old`, this project's own predecessor**, which already solved
this and whose files are the template to copy.

**First, a correction to the paragraph above, because it reads as if the
`load_pathname` concatenation were merely embarrassing.** It is load-bearing,
and the predecessor is the proof: loaded by absolute path from another
directory,

```
$ cd /tmp && maxima --batch-string='load("/home/serge/src/diophantine-old/diophantine.mac")'
file_search1: dio_lisp_helpers not found in file_search_maxima,file_search_lisp
```

— and it carries on, leaving the helpers undefined, exactly the failure mode
this item describes. **The same test against the current project loads and
solves correctly.** So the workaround is doing real work today and must not be
removed until the packaging that replaces it is in place. It was tempting to
read the predecessor as evidence that no problem exists; measured, it is
evidence that the problem is real and that the current code is the one handling
it.

**What the predecessor actually does — the two masks that hide the failure:**

1. `diophantine.mac:30` —
   `if is(using_asdf_loading='using_asdf_loading) then load(dio_lisp_helpers)`.
   When loaded through maxima-asdf that variable is *bound*, so the manual load
   is skipped entirely: ASDF has already loaded the `(:file "dio_lisp_helpers")`
   component. The guard is "did something better already do this".
2. `README.md` makes path setup the caller's job:
   ```
   push(sconcat(diophantine_source_dir, "$$$.mac"),  file_search_maxima)$
   push(sconcat(diophantine_source_dir, "$$$.lisp"), file_search_lisp)$
   ```
   to be put in `maxima-init.mac`. This is the intended Maxima idiom, and the
   `$$$` wildcard is the part worth copying.

**`diophantine.asd` is the template**, and it is already the right shape:

```lisp
(defsystem diophantine
  :defsystem-depends-on ("maxima-file")
  :components ((:file "dio_lisp_helpers")
               (:maxima-file "diophantine")
               (:maxima-file "diophantine_devel")
               (:maxima-file "diophantine_draw")))
```

`:maxima-file` is maxima-asdf's component type — that `:defsystem-depends-on`
line is what makes this a maxima-asdf system rather than a plain ASDF one. Our
mapping is direct: `(:file "dio_elliptic")`, `(:file "dio_oracle")`,
`(:maxima-file "diophantine_solver")`.

**Four facts measured here on 2026-08-08, so the design starts from the ground
truth rather than from the `load` manual entry:**

- **ASDF is not in the Maxima image by default** — `(find-package "ASDF")` is
  `NIL` — but `(require :asdf)` pulls in **ASDF 3.3.1** on this SBCL. So the
  bootstrap step is real but one line, which is what odepack's
  `load-odepack.lisp` exists to do.
- **maxima-asdf is not installed here.** `install_github` and
  `asdf_load_source` are unbound; nothing matching `*maxima-asdf*` is on disk.
  Targeting it is therefore adding a dependency the developer must install, and
  the README has to say so — the predecessor's README offers it as the
  *alternative* to the `push` lines, not the only way in. Ours should do the
  same: `push` works with zero dependencies, ASDF is the nicer path.
- **Neither default search path contains the working directory.** Both
  `file_search_maxima` and `file_search_lisp` start at `~/.maxima/**` and then
  the installed share/src trees. `~/.maxima` on this machine holds only
  `binary/` and `test-directory-cached/` — nothing installed. That is *why*
  bare-name loading fails from anywhere but the project directory, and it is
  also the cheapest possible install target: dropping the package under
  `~/.maxima/` makes bare `load(diophantine_solver)` work with no configuration
  at all.
- **The `push` idiom and the current `load_pathname` code coexist** — verified
  from `/tmp`: with the two `push` lines, `load(diophantine_solver)` by bare
  name loads and solves. `load_pathname` is set to the resolved path, so the
  existing concatenation still finds `dio_elliptic.lisp`. **Packaging can
  therefore be added without first ripping the workaround out**, and the
  workaround can be deleted afterwards as a separate, independently testable
  step.

**The one thing still to settle** is what item 32 raises: whether an
out-of-tree package's `.info` can reach `describe`, and whether maxima-asdf has
anything to say about installing documentation. Answer it once for both items.

## 34. Emit a Maxima-style `rtest_diophantine_solver.mac` from the current suite

**Where:** `test_diophantine_solver.mac` (5,242 lines).

Maxima's own convention is an rtest file: alternating expressions, each input
followed by its expected result, run by `batch(file, test)` or
`run_testsuite(tests=[...])` — see
`share/contrib/elliptic_curves/rtest_elliptic_curves.mac` for the shape,
including the `( load(...), 0 ); 0;` preamble idiom. Our suite instead defines
61 `test_*` functions that call assertion helpers and keep their own counters,
which is the better shape for agentic development — a named assertion that
prints `PASS:`/`FAIL:` with expected-vs-actual beats a diff — and it stays.
This item is an **export**, not a replacement.

**What is mechanical:** the 585 `check(name, actual, expected)` call sites map
straight onto an `actual;` / `expected;` pair.

**What is not, and is the whole difficulty:**

- 205 `check_bool` and 30 `check_not` sites carry their assertion in the helper,
  not in a literal — they become `is(...)` / `true;` pairs, and `check_bool`'s
  three-way `is` dispatch (item 19) has no rtest equivalent: a non-boolean
  becomes a silent mismatch again.
- 820 static call sites produce 903 runtime assertions, so ~83 come from
  assertions inside loops. Those have no static form at all; they either stay
  as a loop reduced to one pass/fail expression, or get unrolled.
- Several tests compute their expected value at runtime from an oracle
  (`dio_brute_force`, the retained pre-item-11 and pre-item-26 implementations,
  `%brute_points`) rather than pinning a literal. Those are differential tests
  by design and pinning them would destroy the point; they translate as
  "expression that must be `[]` or `true`".
- The `errcatch` tests assert on an error being raised, which rtest expresses
  differently.

So: a program can do the 585, and the remaining ~235 sites need judgement —
which makes this a skill rather than a script, or a script that emits the easy
two-thirds and flags the rest for a pass by hand. Either way the generated file
must be checked into the repo and kept green, or it will rot the moment the real
suite changes.

### `../diophantine-old/rtest_diophantine.mac` is the in-house example (2026-08-08)

1,033 lines, 101 KB, for the predecessor of this library — a closer model than
`rtest_elliptic_curves.mac`, since it is testing the same kind of answers.

**And it answers an obstacle this item had not identified**, which is the one
that would have bitten first. Item 17 allocates the emitted parameter through
`new_variable`, so the index symbol is `%zNNN` with a **counter that varies
between runs** — it is not stable, and an rtest pins literals by definition.
Measured today while A/B-ing two builds: the same equation produced `%z891` in
one session and a different number in another, and a naive string comparison
called two identical answers different. A generated rtest that pins `%z891`
would be broken on arrival.

The predecessor's preamble is the fix, and it is four lines:

```maxima
/* setup */
kill(r,s,x,y,p,q,a,%param,%pparam);
done$

%param:dio_gensym();
''(dio_gensym())$
```

The parameter is captured into a name once, and the *expected* side is the
quote-quoted call producing the same thing — so the test pins the parameter's
identity without pinning its spelling. The leading `kill` of every symbol the
file uses is the same discipline items 16/18 arrived at from the other
direction, and an rtest needs it more, since its expected values are bare
literals in a session the caller may have dirtied.

Whoever writes the generator should read that preamble before designing the
`%param_sym` handling, and should expect to need a `kill` list covering every
unknown the emitted file mentions.

## 35. The suite takes 48 s — unacceptable, and the cause is not yet measured

**Where:** `test_diophantine_solver.mac`, whole run.

**Measured 2026-08-03:** `maxima --very-quiet -b test_diophantine_solver.mac`
takes **48.04 s** wall for 903 passed, 0 failed. A `showtime:all` run puts
47.72 s CPU on the batch and — the interesting number — **22.56 GB allocated**.
That allocation figure is the same signature item 29 found on the elliptic
path, where `ENDCONS-IMPL` was 71.6% of everything a solve allocated: it points
at list plumbing and interpreter overhead, not at arithmetic.

**What is NOT yet known, and must be before anything is deleted:** which tests
own the 48 s. `showtime` does not attribute inside a batched file — every inner
statement reports 0.0000 and the whole run reports as one 47.72 s statement — so
per-test timing needs actual instrumentation (wrap the 61 `test_*` calls in
`elapsed_real_time()` deltas, or run them in separate processes). This entry
deliberately files no attribution: the preamble of this file records three
separate occasions where a plausible cause was written into an entry and
survived a re-measurement of the number untouched. **Profile before designing.**

**On the oracles specifically, which the request names as the suspect:** the
arithmetic does not obviously support it, and that is worth knowing before
anyone starts deleting them. `dio_brute_force` is an `O(box²)` lattice sweep,
but item 25 already compiled it to ~5 ns/point, and the boxes in the suite are
6, 8, 12, 12, 120 and 3000 (`test_diophantine_solver.mac:2913`, `:4087`,
`:4400`, `:4534`, `:3367`, `:3144`). Even the 3000 one is 36M points ≈ 0.2 s of
sweep. The oracles may still be expensive through what they make the *solver*
do — `test_hyperbolic_sweep` runs the full solver over 36 equations and the
oracle only checks the answers — but the sweep itself is not 48 s, and note the
constraint at `:3367`: that box is pinned at 120 because the assertions above it
pin brute-force *output*, which is box-dependent. It cannot simply be lowered.

**A better first place to look, because it is already instrumented:** eleven
tests carry explicit performance budgets — `elapsed < 30` and `< 60` for the
item 27 k=11/k=12 elliptic rows (`:4922`, `:4936`), `< 8` for the item 26 long
PQa period (`:721`), plus eight smaller ones. Item 29 measured k=11 at 1.12 s
and k=12 at 2.32 s *in suite*, so those two alone are ~3.4 s of the 48. Reading
the observed cost of the other nine off a per-test instrumentation run is the
cheapest possible attribution and should be step one.

**Directions, once there is a measurement:**

1. **Tier the suite.** A fast gate that runs on every change, and a slow tier
   (oracles, exhaustive sweeps, the large elliptic rows) run on demand and
   before merge. This is the likely answer and it costs nothing in coverage —
   but it changes what "the suite is green" means, and `CLAUDE.md` says the
   whole suite is the gate for every change. That instruction has to be updated
   in the same commit or the tiering is a silent weakening of the gate.
2. **Shrink boxes and sweeps** where the oracle's job is to catch a class of
   bug rather than to certify a range. Most differential oracles here saturate
   long before their current box.
3. **Fix what the 22.56 GB is telling us**, if the allocation turns out to be in
   the library rather than the harness. **Note that the two candidates this
   plan originally named have since been measured and cleared** — item 28 took
   the measurement both were waiting for, and neither the `%solve_hyperbolic_legendre`
   `endcons` accumulation (`diophantine_solver.mac:2656`) nor the `O(n²)` dedup
   beside it is worth touching: together they are under 1% of a hyperbolic
   solve, and across the whole suite the entire dedup loop is 0.775 s of 48 s.
   Whatever owns the 22.56 GB, it is not those. The suite profile still has to
   find it.

## 36. RESOLVED — `compile_diophantine_core()`, and what compiling more than that costs

**Where:** `diophantine_solver.mac` Section M; test `test_compile_core_item36`.

Maxima's `compile` translates a function to Lisp and compiles it. Applied to
this library's pure-integer core it is the largest measured win in the file,
and it needed no rewrite — the entry exists because *choosing what to compile*
turned out to be the whole problem.

### What it is worth

| | interpreted | compiled |
|---|---|---|
| `x²−1621y²−39729690000` | 12.9 s | **2.7 s** |
| `x²−1621y²−900900` | 1.76 s | **0.43 s** |
| whole test suite (CPU) | 61.0 s | **47.8 s** |

Compilation costs 0.045 s, once, and `compile` is idempotent. Suite after the
change: **908 passed, 0 failed** (903 + 5 new).

### Why a public opt-in function and not a call on load

It replaces the caller's function definitions, which is a side effect on their
session in the same sense as item 31's `display2d : false`. It is theirs to
ask for. It also prints translator chatter, which a library must not do on
load. The interpreted path stays the one the suite gates.

### The set is EMPIRICAL, and both ways of widening it were measured to fail

This is the part that must survive into the future, because the list looks
arbitrary and is not:

- **`compile(all)` returns silently wrong answers.** It also sweeps in the 77
  `to_poly_solve` / `solve_rec` functions this library loads. `x²−991y²−1`
  came back `[]` — an infinite solution set reported as empty, the item 10/20
  defect class, reintroduced by a build decision rather than by a solver bug.
- **Compiling all 88 of our own functions kills the suite** with `The value $X
  is not of type FIXNUM`, in the hyperbolic differential oracle. The translator
  infers fixnum modes from a function's integer call sites; the oracle then
  calls it with a symbolic `x`. **No `Results:` line is printed at all** —
  precisely the failure CLAUDE.md warns about, and it would be easy to mistake
  the 14.7 s "fast" run for a win.

The list was fifteen names when this item resolved, all pure-integer, verified
as a set by a green suite; it is fourteen now, item 37 having moved
`%form_norm1_seeds` out to hand-written Lisp. Adding one
is a change gated by a full suite run, not by inspection. `compile_diophantine_core`
checks its list against `functions` and errors loudly if a rename has made it
stale, rather than degrading into a partial compile.

### Two things checked because they were expected to be losses, and were not

- **`savedef` is `true`**, so compiled functions stay in `functions` and
  `timer`/`timer_info` still profile them. The profiling route into this code
  survives compilation.
- **The compiled code still sees caller-set globals.** The one expected
  translation warning — "encountered undefined variable
  `%form_class_roots_maxroots`" — means the translator emitted a dynamic
  special-variable lookup instead of folding a constant, which is what we want.
  Verified directly: with `%form_class_roots_maxroots : 0` the guard raises in
  the compiled build exactly as interpreted. **The first attempt to verify this
  used `maxroots : 2` and proved nothing** — the guard caps roots *per prime
  power* and never fired in either build, so the test passed vacuously in both
  directions. Pick a value that trips the guard interpreted before comparing.

### Silencing that warning was tried and is a trap

`tr_warn_undeclared` is not a boolean but a MODE naming when to warn; Maxima
rejects anything outside `{all, compile, compfile, translate}`. Setting it to
`'translate` to silence a `compile` does suppress that one line — and unleashes
~160 `no type declaration for X; assume type is 'any'` warnings the default
suppresses. **The shipped default is the quietest setting available.** One line
is the floor.

### Not done, deliberately

- **The `Q_{i+1} = ±2` filter** in `%form_norm1_seeds`, found while profiling
  this: the seed test `P·Y²+Q·Y·k+R·k² = 1` expands to `(G_i²−D·B_i²)/(4R) = 1`,
  and the PQa identity `G_i²−D·B_i² = (−1)^(i+1)·Q_0·Q_{i+1}` with `Q_0 = 2R`
  makes `|Q_{i+1}| = 2` a NECESSARY condition — a small-integer test replacing a
  quadratic form on 90-digit convergents. Measured selectivity 5,063 of 415,616
  rows (82×); prototyped at 12.79 → 10.58 s interpreted and 2.59 → 2.17 s
  compiled, byte-identical output, suite green. It stacks with compilation
  rather than being subsumed by it. Left unlanded pending a decision; it
  belongs to **item 12**, whose reproducers are exactly these equations.
- **The suite does not call it.** `test_compile_core_item36` must stay LAST in
  `run_all_tests` — it compiles the core for the rest of the session, so any
  test after it would gate the compiled build instead of the shipped one. If
  item 35 ever wants the suite's 61 s down, compiling it is a 13 s shortcut
  that costs the interpreted path its coverage; that is a trade to make
  deliberately, not by moving a line.

### Where the remaining time goes

Before compilation the whole solve was 415,616 continued-fraction rows visited
by three interpreted layers at ~27 µs/row: `%pqa_periods` 6.25 s,
`%form_norm1_seeds` 5.22 s, `%pqa_a` 1.56 s — 93% of the total in three
functions.

**Measured since, and it is now item 37's subject.** The remaining 2.7 s is the
same three functions, and hand-written Lisp takes them to 0.654 s (19.7× from
interpreted). Item 37 also establishes the non-obvious part: translating
`%pqa_periods` alone reaches only 1.50 s, because its caller then owns 83% of
the solve.

## 37. Hand-written Lisp for the seed search — prototyped at 19.7×, not landed — RESOLVED

**Resolved (2026-08-08).** The **fused** prototype landed as
`dio_hyperbolic_seed_search.lisp`, loaded unconditionally by
`%dio_load_sibling` alongside `dio_elliptic.lisp` — not the narrower
standalone `%pqa` translation, and `%pqa_periods` stayed Maxima. Both
decisions are deliberate, not defaults:

- **The fused version, because the standalone one stops short of the
  payoff.** [`lisp-fused-seed-search.md`](lisp-fused-seed-search.md) measured
  that translating `%pqa_periods` alone reaches only 8.6× (2.70 s → 1.50 s)
  because `%form_norm1_seeds` then becomes 83% of the solve; fusing the walk
  into its consumer, so the 415,616 intermediate rows are never materialised
  as Maxima lists, is what reaches 19.7×.
- **`%pqa_periods` stayed Maxima because it is not dead code.**
  `%pell_classes` still calls it and indexes into the materialised rows (the
  oracle-only `%solve_hyperbolic_old_path` retained since item 1/6), and the
  suite carries nine assertions on it directly. Only `%form_norm1_seeds`
  moved.

**Migration was via a retired oracle, per the blocking-work list this item
left.** The Maxima implementation was not deleted; it moved into
`test_diophantine_solver.mac` as `%form_norm1_seeds_oracle`, following item
25's precedent (an oracle sharing an implementation with what it checks has
stopped being an oracle — `dio_oracle.lisp`'s own rule). `test_seed_tuples.mac`
is a harvested, non-random corpus — arguments to `%form_norm1_seeds` are
constrained (`P` integral, `Q²−4PR = D`), so only real T-reduction-ladder
solves produce valid tuples — drawn from `test_hyperbolic_sweep`'s 576
equations plus the pinned 125-equation `hyperbolic_examples.mac` corpus.
`test_seed_search_differential` diffs the Lisp against the oracle over every
harvested tuple, full-list equality including order (order is contract: it
feeds `%solve_hyperbolic_legendre`'s canonicalise-and-dedup).

**The corpus was proved to discriminate, not merely assumed to, by
reproducing the prototype's own bug and confirming the gate goes red.**
The prototype's first version negated `Q` and `R` in the seed TEST parameters
for the second expansion, not only the walk's starting point — the exact
defect [`lisp-fused-seed-search.md`](lisp-fused-seed-search.md) records as
having returned 2 seeds where the truth is 4. Applying that same mutation to
`%form_norm1_seeds_oracle` and re-running the suite: **`test_seed_search_differential`
failed with 1406 of 2157 harvested tuples disagreeing** (65% — the first
divergence at tuple `[1,-3,-3,105,12,21]`), `Results: 910 passed, 1 failed`.
Reverting restored **911 passed, 0 failed**. A corpus this size and this
constrained catches the known bug by a wide margin, not on a knife edge.

**Measured ladder for `x²−1621y²−39729690000`, this session (Maxima
5.49/SBCL):**

| build | time | vs interpreted |
|---|---|---|
| interpreted, before this work | 12.74 s | 1× |
| `compile_diophantine_core()` alone, before this work | 2.63 s | 4.8× |
| current build (fused Lisp), no `compile_diophantine_core()` | 0.768 s | 16.6× |
| current build, with `compile_diophantine_core()` | 0.500 s | 25.5× |

`x²−1621y²−900900` tracks it: 1.76 s interpreted before this work → 0.099 s
now, compiled. Both beat the design doc's own prototype numbers (0.978 s /
0.654 s), which were measured on the same equation before the surrounding
suite and packaging work landed — the shape of the win (fusing the walk)
is what the doc predicted; the exact seconds were always going to move with
everything built on top of them.

**Suite: 911 passed, 0 failed, 46.6 s wall** — down from this plan's own
pre-Task-1 baseline of 908 passed, 64.9 s, itself with three new
corpus/oracle assertions folded in along the way (Task 5).

*(The 911 figures throughout this entry are the measurements taken when item 37
resolved, and are left as measured. The suite is **912** assertions now: the
branch's final review added one pinning `%dio_load_sibling`'s witness check.
Re-measured after it: 912 passed, 0 failed, 46.6 s.)*

**Worth setting beside item 35, though this item does not resolve it: the
suite's premise has moved.** Item 35 filed 48.04 s (903 passed, measured
2026-08-03) as unacceptable. This session's 46.6 s is *faster than that*,
despite the suite growing to 911 assertions and despite
`test_seed_search_differential` alone — Task 5's addition, comparing every
harvested tuple against the retired Maxima oracle — costing a measured
3.33 s of it. Item 35 is not closed by this work; nothing here addresses its
own attribution question. But the number it complained about is gone.

**Blocking work, resolved:** `%pqa_periods`' argument checks were never
folded away in the landed file — `dio_hyperbolic_seed_search.lisp` explains
in its header comment why only one of the four (`D` positive non-square) is
independently re-checked and the other three are implied by
`%form_norm1_seeds`' own three checks, which are restored with full
diagnostic text: they name the offending value and follow the Maxima
`name: text` error convention closely, Unicode operators included —
***closely*, not "byte for byte" as this entry first claimed.** Two
independent reasons, both pre-existing Maxima behaviour rather than anything
this work introduced:

- **The leading `%` does not survive into the printed message.** Maxima strips
  it, so these print `form_norm1_seeds:`, not `%form_norm1_seeds:` — measured
  on the shipped function:
  `%form_norm1_seeds(5,-13,1,287719,28505,148)` →
  `form_norm1_seeds: Q²−4PR = 149 but D = 148`.
  **There is nothing to fix in the Lisp source** — the `%` is present and
  correct in the `merror` format strings, and adding a second one or renaming
  the function would be a mistake. Two conditions must BOTH hold for the
  stripping: the message has **more than one argument** (every message in
  `dio_hyperbolic_seed_search.lisp` does, so all of them strip), **and
  `display2d` is `true`**, which is Maxima's default and therefore what an
  ordinary user session shows. Under `display2d : false` the `%` survives.
  That second condition is the trap: this project's scripts and
  `test_diophantine_solver.mac` all set `display2d : false`, so checking the
  message from inside the suite shows `%form_norm1_seeds:` while a plain user
  session shows `form_norm1_seeds:`. Both observations are real; neither is a
  bug. (Full matrix measured 2026-08-09 on
  `branch_5_49_base_796_g60186bb22`: multi-arg + `display2d:true` strips;
  single-arg, or `display2d:false`, keeps.) Related to item 31, which is why
  `display2d` is no longer set on load and why the default now governs.
- **Secondly, the rendered output is not matched character for character
  anyway**, because `~M` interpolation wraps the message at the printer's own
  line breaks, so a long value lands mid-sentence on the next line.

The differential oracle was built as above. The
fused-vs-standalone choice is recorded above.
Item 33 landed first, so this is the second `.lisp` sibling loaded through
`%dio_load_sibling` (`dio_oracle.lisp` is test-only and deliberately not a
component), not another `load_pathname` hand-roll.

The rest of this entry is the original report.

**Where:** `%form_norm1_seeds` and `%pqa_periods` (`diophantine_solver.mac`).
**Full design, contract surface and both prototypes:**
[`lisp-fused-seed-search.md`](lisp-fused-seed-search.md).

Item 36 landed `compile_diophantine_core()` and took the hyperbolic path 4.8×.
This item is the next rung and the last one visible: replacing the seed search
with hand-written Lisp, as item 13/25 did for the elliptic scan.

### Measured, `x²−1621y²−39729690000`

| build | time | vs interpreted |
|---|---|---|
| interpreted | 12.9 s | 1× |
| `compile_diophantine_core()` (item 36, landed) | 2.70 s | 4.8× |
| + hand-Lisp `%pqa_periods` | 1.50 s | 8.6× |
| + **fused Lisp seed search** | **0.654 s** | **19.7×** |

Both prototypes pass the full suite: **908 passed, 0 failed**.
`x²−1621y²−900900` tracks it, 1.76 s → 0.093 s.

### The finding that decides the design: `%pqa` is the wrong boundary

In isolation the Lisp walk is 117× over interpreted and **18× over
Maxima-compiled** (0.0250 vs 0.4525 ms/call, byte-identical output). **In situ
it buys only 2.70 → 1.50 s**, because `%form_norm1_seeds` then becomes 83% of
the solve — `%pqa_periods` drops 6.25 s → 0.118 s and the caller inherits
everything. Translating "`%pqa` and callees" literally stops one function short
of the payoff.

The remaining 2.3× is **not** the language. It is that `%pqa_periods`
materialises 415,616 rows as Maxima lists which `%form_norm1_seeds` walks once
and keeps 2,544 of. Fusing the walk into its consumer deletes the interface
rather than speeding it up. Note the fused version is **0.978 s with no
`compile()` at all** — it largely subsumes item 36 on this path, though item 36
still earns its keep elsewhere in the library.

### The gate must be a differential oracle, not pinned expectations

The prototype's first version negated `Q` and `R` for the second expansion —
walk start *and* test parameters — where only the starting point should be
negated. It returned **2 seeds where the truth is 4**: no error, correct shape,
plausible values, first element identical. That is the item 9/10/20 signature,
a silently incomplete answer on a public API, and it was caught only by diffing
against the Maxima implementation.

So the migration path is **retire the Maxima `%form_norm1_seeds` into the suite
as the oracle rather than deleting it**. That satisfies `dio_oracle.lisp`'s rule
(an oracle sharing an implementation with what it checks is not an oracle),
follows item 25's precedent of keeping superseded implementations as oracles,
and converts "two implementations to keep alive" — the real cost of this item —
from pure overhead into test coverage.

### Blocking work before this can land

- Restore `%pqa_periods`' four argument checks, folded away in the prototype:
  `D > 0` non-square, `Q0 ≠ 0`, `P0² ≡ D (mod Q0)`, `nper ≥ 1`. Loud today,
  must stay loud.
- Restore the error-message quality on `%form_norm1_seeds`' three checks.
- Build the differential oracle over many `(a, b, c, n', T, D)` tuples.
- Decide whether the fused version or the narrower standalone `%pqa` version
  lands; the doc keeps both prototypes for that reason.
- Settle where the file sits and how it loads — this adds a third `.lisp`, so
  it wants **item 33** resolved first, not another `load_pathname` hand-roll.

### Footgun to document wherever both mechanisms exist

**Redefining a function after `compile()` breaks it silently.** Swapping
`%pqa_periods` for the Lisp version *after* `compile_diophantine_core()` made
the solve return a wrong answer in 0.02 s. Do the swap in source, or before
compiling — never after.
