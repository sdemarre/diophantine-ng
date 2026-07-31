# `infinite_p` as a stated contract — design

**Covers TODO items 10 and 14.** Both are the same defect seen from opposite
sides: `infinite_p` is not a property of the answer, it is a literal written by
whichever branch happened to run. Item 10 is a soluble equation reported `[]`;
item 14 is a one-point set reported infinite with a 78-digit recurrence. The
TODO says twice that the two "want one consistent rule about what `infinite_p`
means" — this document writes that rule down and makes both branches obey it.

**Explicitly not covered: TODO item 9.** Two of item 9's reproducers *manifest*
as `infinite_p = false`, but the cause is a dropped solution class upstream of
any reporting rule; once the classes are found, `infinite_p` is true under the
rule below with no further change. The only shared surface is
`test_known_class_loss_item9`, whose pinned expectations item 9's own plan
updates.

## 1. The rule

`infinite_p` is a statement about the equation, decided from its **conic class**
and, where a class genuinely splits, from a **named discriminator** — never from
which code path produced the answer and never from `length(solutions)`.

| type | `infinite_p` | justification |
|---|---|---|
| elliptic | **false**, always | Δ < 0 bounds the conic to a compact region; finitely many lattice points is a theorem, not a count |
| linear | **true** iff soluble | a soluble two-variable linear equation is a full lattice line. It can never have exactly one solution, so the degenerate case does not arise |
| parabolic | **true** iff soluble | each branch is a polynomial family in `t`. A branch whose `x` and `y` polynomials are both constant is a single point — see §5 |
| xy-only | `M = 0` → **true**; `M ≠ 0` → **false** | `M = d·e − b·f`. `M = 0` makes `(bx+e)(by+d) = 0` a union of lines; otherwise the answer is a divisor enumeration, necessarily finite |
| hyperbolic | `method = "factorization"` → **false**; `method = "legendre_congruence"` → **true** unless every emitted class has a degenerate orbit | perfect-square `D` factors into lines over ℚ and `%hyperbolic_factored` returns points; the Legendre path returns automorph orbits, and a degenerate orbit is one point (§2) |

> **AMENDED by TODO item 20 (later).** The hyperbolic row above is wrong for
> one input class it did not consider: `method = "factorization"` with `f = 0`.
> A homogeneous form with perfect-square Δ is a union of two lines through the
> origin — `infinite_p` **true**, and the row's "→ false" made
> `solve_diophantine(x² − y²)` return `[]` with `soluble = false`. The row now
> discriminates on the emitted key (`classes`, `solution_form`, `solutions`)
> rather than on the method string, which does not separate the two
> perfect-square shapes. The live table is `%answer_infinite_p`'s in
> `diophantine_solver.mac`; this one is the design as first written.

Two rows exist because a type splits internally, and both splits are invisible
to a solution count: `x² − y² − 15` is hyperbolic with **8** finite solutions and
`xy − 6` is xy-only with **8** finite solutions, while `x·y + x + y + 1` is
xy-only with infinitely many. Any rule of the form "type T is infinite unless it
has 0 or 1 solutions" misclassifies the first two.

### Why the rule is stated rather than inferred

The rejected alternative was a predicate that inspects the emitted payload —
"infinite iff there is a parametric `solution_form`, or a class with a live
orbit". It produces the same answers, and it is worse: it *believes* whatever
shape a branch emitted. Under the table, a branch that emits the wrong shape
contradicts a row that carries its own justification, so the disagreement is
visible. This matters most for the branches that do not exist yet — TODO item
2's perfect-square-with-linear-terms work gets a row to fill in rather than a
rule to re-derive, which is what `perfect-square-linear-design.md:108` was
guessing at.

It is also strictly stronger for the two "always false" rows. Today an elliptic
solve that found nothing and one that found forty points both report `false`
for the same accidental reason — the branch hardcodes it
(`diophantine_solver.mac:2244`). Under the table they report `false` because
Δ < 0.

### Where it lives

One function, `%answer_infinite_p(type_str, payload, coeffs)`, in Section J
next to `%solve_diophantine_full`. It is a direct transcription of the table:
one clause per row, each carrying its justification as a comment. Every solver
branch **stops emitting the `infinite_p` key**; `%solve_diophantine_full` calls
the predicate once and writes the key itself.

Its first clause is `soluble = false → false`, which covers every "true iff
soluble" row without each of them restating it.

**Who decides the hyperbolic row.** The mathematics lives in
`%solve_hyperbolic_legendre`, which per §2 already returns the finite shape
when every class is degenerate. By the time the predicate runs, a degenerate
answer therefore carries no `classes` key at all, so the predicate's hyperbolic
clause reads: `method = "legendre_congruence"` **and** the sub-result carries
`classes`. The table row states *why* that test is the right one; the solver
enforces it where the orbit data actually is. These are not two decisions —
`%orbit_degenerate_p` is called once, in the solver.

The xy-only discriminator `M = d·e − b·f` is derived inside the predicate from
the `coeffs` argument. `%solve_diophantine_full`'s xy-only branch computes the
same expression for its own shape choice (§3); the two are deliberately the
same formula written twice rather than one sniffing the other's output, and
each carries a comment pointing at the other.

### The insoluble early return must carry the key

`%solve_diophantine_full`'s local-obstruction early return
(`diophantine_solver.mac:2157`) emits **no `infinite_p` key at all**, and
returns before the dispatch. `assoc('infinite_p, result)` on such a result
yields `false` because the key is *missing* — Maxima's `assoc` returns `false`
for an absent key, indistinguishable from a stored `false`. The right answer
agreed with the accident, so nothing broke; that is the same shape as item 16's
cancelling-bugs finding and it should not be left standing. This return gets
the derived key like every other.

**Verified reachable**, which is not obvious — most insoluble equations reach
their type's solver and report emptiness from there. Measured: `x²+y²+1`,
`x²+y²−3` and `x²+y²−7` all return `method = "discriminant_bounds"` with the key
present, whereas

| equation | `method` | `infinite_p` key |
|---|---|---|
| `x² − 3y² − 2` | `local_obstruction` | **absent** |
| `3x² + y² − 2` | `local_obstruction` | **absent** |

Both are pinned in §6.

Callers cannot distinguish "absent" from "false" with `assoc`, so **every**
result the library returns must carry `infinite_p`. That is a contract, not an
implementation detail, and §6 tests it directly.

The rule is recorded in `diophantine_solver.mac`'s file header alongside the
existing symbol-hygiene HOUSE RULE, so a new branch inherits it.

## 2. Item 14 — the hyperbolic side

**New helper.** `%orbit_degenerate_p(seed, Pm, sh) := is(Pm . seed + sh = seed)`
— the seed is a fixed point of its own class map, so the class contains exactly
one point.

**This fires exactly when `n = 0`, and nowhere else.** `Pm` has determinant 1
and is hyperbolic (`|trace| > 2`), so 1 is not an eigenvalue and
`(I − Pm)·v = sh` has the unique solution `v =` the conic's centre. The centre
lies on the conic exactly when the homogenized constant `n` vanishes. So the
general predicate reaches no case the `n = 0` branch does not, and adopting it
costs one comparison and opens no new path. It is preferred over an `n = 0`
test because it states the property that makes the answer finite rather than the
circumstance that produces it.

**Change to `%solve_hyperbolic_legendre`** (`diophantine_solver.mac:1597`).
After `reps` is built (`:1710`), partition it with `%orbit_degenerate_p`:

- **all degenerate** → return the finite shape: `'solutions = reps`, `'method`,
  and **no** `classes`, `automorph` or `automorph_power`. This is the shape the
  existing hyperbolic-finite plumbing at `:2284–2301` already consumes, so no
  packaging code changes. The 78-digit matrix is never built into the answer.
- **none degenerate** → today's class shape at `:1722–1726`, minus the
  `infinite_p` key.
- **mixed** → `error()`. Unreachable by the argument above; the codebase's
  convention is that unreachable-by-theorem gets a loud guard rather than a
  silent branch (`%form_automorph`'s `guard` at `:1405` is the precedent).

The `n = 0` branch at `:1657` needs **no special-casing at all**: it produces the
centre, the partition classifies it as degenerate, and the finite shape falls
out. That is less code than the TODO's "return at the right place".

The early return at `:1712` (`reps = []`) and the content early return at
`:1648` keep returning `'solutions = []`; they lose only the `infinite_p` key.

## 3. Item 10 — the xy-only side

**`_solve_xy_only`** (`diophantine_solver.mac:374`). The `M = 0` branch
(`:381–388`) stops emitting the ad-hoc `[fixed_v1 = -e/b, "v2 is any integer"]`
shape — a list with an English sentence as an element, which is why this
slipped through — and returns the **linear path's tags** instead:

```maxima
/* whichever of the two divisibility guards pass; both may */
[[fixed_v1, -e/b], [fixed_v2, -d/b]]
```

matching `_solve_linear`'s `[fixed_v1, -f/d]` at `:352`. The `M ≠ 0` branch is
unchanged, and so is the direct-call test at `test_diophantine_solver.mac:187`,
which only exercises `M ≠ 0`.

**`%solve_diophantine_full`'s xy-only branch** (`:2194`) becomes
shape-conditional on the table's named discriminator, computed inline:

- `M = 0` → `'solution_form = <tags>`, no `solutions`/`solution_count`
- `M ≠ 0` → `'solutions`, `'solution_count` as today

`M : d*e - b*f` is recomputed here rather than sniffed off the returned shape,
so the branch and the table row say the same thing in the same terms.

**`solution_set`** (`:2344`). Its finite-points clause at `:2351` stops matching
xy-only unconditionally; xy-only-with-`solution_form` routes through the
**existing** `fixed_v1`/`fixed_v2` clause at `:2370–2372`, which already emits
`[[v1 = k, v2 = t]]` / `[[v1 = t, v2 = k]]`. **No new translation code** — this
is the whole reason for choosing the linear tags over teaching `solution_set` a
second representation.

Both lines share one `t` symbol, exactly as the parabolic branches already share
`tt` at `:2385`. The two families overlap at `(-e/b, -d/b)`: for
`x·y + x + y + 1` the point `(-1,-1)` appears in `[x = -1, y = t]` at `t = -1`
and in `[x = t, y = -1]` at `t = -1`. The output shape cannot express
`t ≠ -1`, and overlapping families are normal for a union of lines, so **the
overlap is documented as expected** rather than folded.

**`print_solutions`** (`:2437`). Its `"elliptic" or "xy-only"` clause at `:2470`
dispatches on which key is present rather than on the type string, so an
xy-only result carrying `solution_form` prints through the `"linear" or
"parabolic"` clause at `:2487`.

## 4. Consequences outside the two items

- **`soluble` and `infinite_p` stop contradicting each other.**
  `x·y + x + y + 1` currently reports `soluble = true` with `solution_set`
  returning `[]`. Fixed as a consequence, not addressed separately.
- **The `infinite_p` key moves from ten literals to one derivation.** Removed
  from `:1650`, `:1713`, `:1722` (`%solve_hyperbolic_legendre`), `:2091`
  (`%solve_hyperbolic`'s factored return), `:2191`, `:2213`, `:2244`, `:2260`,
  `:2280`, `:2295` (`%solve_diophantine_full`'s packaging), and written once by
  the predicate. The `assoc('infinite_p, sol_result)` read at `:2269` — which
  is how `%solve_diophantine_full` currently decides which hyperbolic shape to
  package — goes with them; the packaging branch keys on whether the sub-result
  carries `classes` instead.
- **The retained `%solve_hyperbolic_old_path`** (`:1983`, method `"pell_lmm"`,
  literals at `:2061`, `:2063`, `:2066`) keeps its own. It is unreachable from
  the dispatcher and slated for retirement; touching it would mean re-verifying
  the differential oracle for no gain.

## 5. Open sub-case: a constant parabolic branch

The parabolic row's exception — a branch whose `x` and `y` polynomials are both
constant (`[0,0,C]`) — has **not been observed**. Measured, `x²+2xy+y²+x−y−2`
gives branches with non-zero `t` coefficients and `x²−2xy+y²−1` gives
`[0,-1,0]`, linear in `t`; both are genuine families.

**Decision: implement the guard, do not hunt for a trigger, and change no
shape.** The predicate reports `false` when every branch has both polynomials
constant. The parabolic payload is left exactly as it is — a constant family is
already a correct description of a point, and `solution_set`'s parabolic clause
already renders `[0,0,C]` as `[[v1 = C, v2 = C']]`. So unlike §2's hyperbolic
case there is nothing to convert; only the reported cardinality changes. If no
input ever reaches the clause it costs one test per solve and keeps the table
row honest. Do not spend implementation time constructing a triggering case.

## 6. Testing

**Item 10 reproducers** (`docs/TODO.md` item 10), each asserting the parametric
shape from `solve_diophantine(eqn)`:

| equation | expected |
|---|---|
| `3xy+9y+4x+12` | `[[x = -3, y = t]]` |
| `7xy+12y+7x+12` | `[[x = t, y = -1]]` |
| `xy+x+y+1` | both families — the only one of the three where both divisibility guards pass |

Stronger than shape assertions, and the load-bearing check: substitute
`t = -3 … 3` into each emitted family and assert the equation evaluates to 0.
A shape assertion cannot tell a correct family from a plausible wrong one.

**Item 14:** `x² − 1621y²` returns `[[x = 0, y = 0]]`; the detailed struct has
`infinite_p = false`; and the clean output has **no `recurrence` key**. That
last one is what pins the item — `infinite_p` alone would pass on a result that
still carried the noise matrix.

**The rule itself,** one assertion per table row, so a future branch that
disagrees with the table fails here. Every row was measured against the current
library, so the two marked rows are the only expected behaviour changes:

| equation | type / path | expected `infinite_p` | today |
|---|---|---|---|
| `x²+y²−25` | elliptic | false | false |
| `x²+y²+1` | elliptic, insoluble | false | false |
| `3x+5y−1` | linear | true | true |
| `x²+2xy+y²+x−y−2` | parabolic | true | true |
| `xy−6` | xy-only, `M ≠ 0` | false | false |
| `xy+x+y+1` | xy-only, `M = 0` | **true** | **false** ← changes |
| `x²−y²−15` | hyperbolic, `factorization` | false | false |
| `x²−2y²−1` | hyperbolic, `legendre_congruence` | true | true |
| `x²−1621y²` | hyperbolic, degenerate orbit | **false** | **true** ← changes |
| `x²−3y²−2` | `local_obstruction` | false, key **present** | key **absent** ← changes |
| `3x²+y²−2` | `local_obstruction` | false, key **present** | key **absent** ← changes |

The last two assert key *presence* — `member('infinite_p, map(lhs, result))` —
not `assoc(...) = false`, which passes today for the wrong reason.

**Unit test `%orbit_degenerate_p` directly** on a known-degenerate class
(`x²−1621y²`'s `[0,0]` with its `Pm`, `sh`) and a live one (`x²−2y²−1`), since
the mixed-partition branch is unreachable through the public API and the helper
would otherwise only be tested transitively.

**Non-regression:** existing xy-only `M ≠ 0`, elliptic, linear, parabolic and
hyperbolic-infinite expectations unchanged. `print_solutions` exercised on both
new shapes. The suite is **469 passed, 0 failed** at baseline; the count rises
by the new assertions and nothing existing may fail.

## 7. Out of scope

TODO item 9 (class loss on non-primitive forms with `automorph_power > 1`),
item 2 (perfect-square hyperbolic with linear terms), item 3 (single-variable
equations), and the `endcons` sweep of item 15 — including at the sites this
work touches. Behaviour changes are confined to the two items above.
