# diophantine_solver

A [Maxima](https://maxima.sourceforge.io/) library for solving **binary quadratic Diophantine equations** — equations in two integer unknowns of the form

```
a·x² + b·xy + c·y² + d·x + e·y + f = 0
```

The solver finds **integer** solutions using **purely algebraic methods** — no brute-force bounded search. For equations with finitely many solutions it returns the *complete* list; for equations with infinitely many (e.g. Pell-type), it returns compact recurrence relations plus seed solutions, and can optionally produce an explicit closed form.

## Why this exists

Maxima has no built-in general solver for quadratic Diophantine equations. This library fills that gap with a package of one loadable `.mac` file and two sibling `.lisp` files that:

- **auto-classifies** the equation (linear, elliptic, hyperbolic, parabolic, xy-only) from its discriminant,
- runs a **local solubility test** to reject equations with no solutions cheaply,
- **solves each class with the right method** — extended GCD for linear forms, divisor enumeration for finite forms, and a from-scratch **Pell solver** for the hyperbolic (infinite) case,
- returns results in a **clean, uniform shape** you can consume programmatically or pretty-print.

## Requirements

- Maxima (developed against `branch_5_49_base`, SBCL). The bundled `solve_rec` package is loaded automatically for the closed-form generator.

## Install

The package is one `.mac` file plus two sibling `.lisp` files that the `.mac`
loads on its own (see `%dio_load_sibling` in `diophantine_solver.mac`) — no
manual step is needed to pull the `.lisp` files in once the `.mac` itself is
found. Three ways to make it findable, in order of how much setup they need:

1. **Search-path push (recommended, no dependencies).** Put in `maxima-init.mac`:
   ```maxima
   diophantine_source_dir : "/path/to/diophantine/"$
   push(sconcat(diophantine_source_dir, "$$$.mac"),  file_search_maxima)$
   push(sconcat(diophantine_source_dir, "$$$.lisp"), file_search_lisp)$
   ```
   then `load(diophantine_solver)$` from anywhere.

2. **Drop-in under `~/.maxima/`.** Both `file_search_maxima` and
   `file_search_lisp` already start there, so copying (or symlinking) the
   package's files into `~/.maxima/` makes `load(diophantine_solver)$` work
   with no configuration at all.

3. **ASDF (optional).** Needs plain ASDF — `(require :asdf)` gives 3.3.1 on
   this Maxima, no Quicklisp involved — plus `maxima-file.lisp` from
   [robert-dodier/maxima-asdf](https://github.com/robert-dodier/maxima-asdf)
   on `asdf:*central-registry*`. Then:
   ```lisp
   :lisp (require :asdf)
   :lisp (push #p"/path/to/maxima-asdf/" (symbol-value (find-symbol "*CENTRAL-REGISTRY*" :asdf)))
   :lisp (push #p"/path/to/diophantine/" (symbol-value (find-symbol "*CENTRAL-REGISTRY*" :asdf)))
   :lisp (asdf:oos 'asdf:load-source-op "diophantine_solver")
   ```
   **`load-source-op` is the documented, suite-exercised route** — it is
   what maxima-asdf's own `asdf_load_source` wraps, and it behaves like the
   plain `load()` above (`load_pathname` is set, nothing is translated).
   `asdf:load-system` (`load-op`/`compile-op`) is not officially supported —
   it has only been spot-checked, not run through the full test suite — see
   the header of `diophantine_solver.asd` for what that spot check found.

## Loading the library

Whichever of the three routes above made the library findable, loading it is the same one line:

```maxima
load("diophantine_solver.mac")$
```

## Public API

| Function | Purpose |
|----------|---------|
| `solve_diophantine(eqn)` | Solve; returns the clean solution-set form (default). |
| `solve_diophantine(eqn, true)` | Solve; returns the full detailed association-list struct. |
| `solution_set(result)` | Convert a detailed struct into the clean form. |
| `classify_form(eqn)` | Classify the form (and its discriminant) without solving. |
| `test_solubility(eqn)` | Local solubility test only — quick "could this have solutions?" |
| `print_solutions(result)` | Pretty-print either result shape. |
| `diophantine_closed_form(sol)` | Explicit `x(n), y(n)` per seed (hyperbolic infinite case). |
| `diophantine_instantiate_recurrence(rec_sol, n, i, j)` | Concrete points for indices `i..j`, one list per seed, by iterating the recurrence (`0 ≤ i ≤ j`). |
| `diophantine_instantiate_closed_form(cf_sol, n, i, j)` | Same, evaluated from the closed form; negative indices allowed (backward orbit). |
| `compile_diophantine_core()` | Opt-in: compile the integer core to native code. ~4.7× on slow solves. See [Performance](README.md#performance). |
| `diophantine_verbose` | Global switch (default `false`); set `true` to trace the solve. |

The equation is passed as an expression that is implicitly `= 0`, so `x^2 + y^2 - 25` means `x² + y² = 25`. Variables are auto-detected.

**One unknown is accepted too** — see [Single-variable equations](#single-variable-equations) below. Zero unknowns, three or more, and any term of degree above 2 are rejected with an error rather than silently approximated.

## Examples

### Classifying without solving

```maxima
classify_form(x^2 + y^2 - 25);   =>  ["elliptic", -4]
classify_form(x^2 - 3*y^2 - 1);  =>  ["hyperbolic", 12]
classify_form(21*x*y - 5);       =>  ["xy-only", 0]
```

The second element is the discriminant `b² − 4ac`, which drives the classification.

### Testing solubility

`test_solubility` returns `true` when no local obstruction is found, or `[p, "obstruction mod p"]` when the equation has no solutions modulo some prime `p`. The scan stops at the **first** obstructing prime of `2, 3, 5, …, 31`, and the second slot is a genuine string:

```maxima
test_solubility(x^2 - 3*y^2 - 1);   =>  true
test_solubility(x^2 + y^2 - 3);     =>  true   /* no local obstruction here */
test_solubility(x^2 - 15*y^2 - 2);  =>  [3, "obstruction mod 3"]
```

### Finite (elliptic) — the complete solution list

`x² + y² = 25`:

```maxima
sol : solve_diophantine(x^2 + y^2 - 25);
  =>  [[x = -5, y = 0], [x = -4, y = 3], [x = -4, y = -3],
       [x = -3, y = 4], [x = -3, y = -4], [x = 0, y = 5],
       [x = 0, y = -5], [x = 3, y = 4], [x = 3, y = -4],
       [x = 4, y = 3], [x = 4, y = -3], [x = 5, y = 0]]

print_solutions(sol);
  Solution set:
     [x = -5, y = 0]
     [x = -4, y = 3]
     ...
     [x = 5, y = 0]
```

### Infinite (hyperbolic / Pell) — recurrence + seeds

`x² − 3y² = 1`:

```maxima
sol : solve_diophantine(x^2 - 3*y^2 - 1);
  =>  [recurrence = [x[n+1] = 12*y[n] + 7*x[n],
                     y[n+1] =  7*y[n] + 4*x[n]],
       seeds = [[x = 1, y = 0], [x = -1, y = 0],
                [x = 2, y = 1], [x = -2, y = -1]]]
```

Each seed, iterated through the recurrence (forwards for `n > 0`, backwards for `n < 0`), enumerates an infinite orbit of solutions — all without radicals.

```maxima
print_solutions(sol);
  Infinite solutions via recurrence relations:
     x[n+1] = 12*y[n] + 7*x[n]
     y[n+1] =  7*y[n] + 4*x[n]
  Seeds:
     [x = 1, y = 0]
     [x = -1, y = 0]
     [x = 2, y = 1]
     [x = -2, y = -1]
```

### Explicit closed form for the infinite case

When you want a presentable `x(n), y(n)` rather than an iterative rule, pass the hyperbolic result to `diophantine_closed_form`. It returns one explicit formula per seed (seed at `n = 0`), in powers of the fundamental unit:

```maxima
diophantine_closed_form(sol);
  =>  [[x = ((4*sqrt(3)+7)^n + (7-4*sqrt(3))^n)/2,
        y = (sqrt(3)*(4*sqrt(3)+7)^n - sqrt(3)*(7-4*sqrt(3))^n)/6],
       ... one entry per seed ...]
```

### Materialising concrete points

Turn an infinite hyperbolic family into actual solutions over an index range.
Both functions return one sublist per seed; the seed is the index-0 point.

```maxima
sol : solve_diophantine(x^2 - 3*y^2 - 1)$

/* iterate the recurrence for indices 0..2 (first seed's orbit shown) */
diophantine_instantiate_recurrence(sol, n, 0, 2);
  =>  [ [[x=1, y=0], [x=7, y=4], [x=97, y=56]], ... one list per seed ... ]

/* the closed form gives the same points, and also accepts negative indices */
cf : diophantine_closed_form(sol)$
diophantine_instantiate_closed_form(cf, n, -2, 2);
  =>  [ [[x=97, y=-56], [x=7, y=-4], [x=1, y=0], [x=7, y=4], [x=97, y=56]], ... ]
```

`diophantine_instantiate_recurrence` requires `0 ≤ i ≤ j` (backward iteration is
not yet supported); `diophantine_instantiate_closed_form` accepts negative
indices, walking the orbit backward.

### Linear equations

Linear forms are solved via the extended Euclidean algorithm and returned as a parametric family in a free parameter `t`:

```maxima
solve_diophantine(3*x + 5*y - 1);
  =>  [[x = 5*t + 2, y = -3*t - 1]]
```

### Single-variable equations

Equations in **one** unknown of degree ≤ 2 are solved exactly: `a·v² + d·v + f = 0`, and the linear special case `d·v + f = 0`. A point is the one-element list `[v = r]`, the natural analogue of the two-variable `[v1 = a, v2 = b]`, and the list is ascending with a double root emitted once.

```maxima
solve_diophantine(x^2 - 5*x + 6);   =>  [[x = 2], [x = 3]]
solve_diophantine(2*y + 12);        =>  [[y = -6]]
solve_diophantine(19*r - 32);       =>  []          /* 19 ∤ 32 */
solve_diophantine(4*x^2 - 1);       =>  []          /* roots ±1/4 are not integers */

classify_form(x^2 - 5*x + 6);       =>  ["quadratic-1var", 1]
classify_form(2*y + 12);            =>  ["linear-1var", 0]
```

The discriminant reported for `quadratic-1var` is `d² − 4af`, not the two-variable `b² − 4ac`, and the detailed struct's `coefficients` is the three-element `[a, d, f]`. Such an answer is always finite (`infinite_p` is `false`): a non-zero polynomial of degree ≤ 2 has at most two roots.

The variable is whatever the equation uses — it is discovered, not assumed to be `x`.

### Degenerate forms — a union of lines

Some forms factor into two lines rather than a curve, and then the answer is one
parametric family per line. A homogeneous form with a square discriminant is the
clearest case: `x² − y²` is `(x−y)(x+y)`, so its integer points are exactly the
two diagonals.

```maxima
solve_diophantine(x^2 - y^2);
  =>  [[x = -t, y = -t], [x = t, y = -t]]
```

Both families pass through `(0, 0)`, so that point is emitted twice — a union of
lines meets somewhere, and the shape cannot say otherwise. `x*y + x + y + 1`
factors the same way (`(x+1)(y+1)`) and behaves likewise.

The parameter is **allocated**, not named: the emitted symbol is a fresh
`%z…`-style integer symbol, not the literal `t` used in this README's examples.
Read it off the returned expression (`listofvars`) rather than assuming a name.

### No solutions

```maxima
sol : solve_diophantine(x^2 + y^2 - 3);
  =>  []

print_solutions(sol);
  No integer solutions
```

## Result shapes

`solve_diophantine(eqn)` (clean form) returns exactly one of:

| Shape | Meaning |
|-------|---------|
| `[]` | No integer solutions. |
| `[[v1=a, v2=b], ...]` | Finite set of integer points. |
| `[[v=a], ...]` | Finite set of integer points, **one-variable** equation. |
| `[[v1=f(t), v2=g(t)], ...]` | Infinite parametric family — one entry per branch (linear, parabolic, or a degenerate form that factors into lines). |
| `[recurrence=[...], seeds=[...]]` | Infinite family given by a recurrence and seed points. |

Pass `true` as the second argument (`solve_diophantine(eqn, true)`) to get the full detailed struct instead — an association list carrying the classification, coefficients, discriminant, solubility, and method-specific data. `solution_set(...)` converts that struct back to the clean form, and `print_solutions(...)` accepts either shape.

## Tracing

To see the step-by-step classification and solve trace, enable the global switch before solving:

```maxima
diophantine_verbose : true$
solve_diophantine(x^2 - 3*y^2 - 1);
```

`print_solutions` is a separate explicit pretty-printer and is **not** gated by this flag.

## Performance

Most solves are fast enough that nothing is needed. For the slow ones — large
constants with many square factors, which make the continued-fraction work
explode — the norm-1 seed search that dominates those solves is hand-written
Lisp (`dio_hyperbolic_seed_search.lisp`), loaded unconditionally alongside the
`.mac` file, so it is native regardless of anything you call. On top of that
the library can compile the rest of its integer core to native code too:

```
	(%i1) load("diophantine_solver.mac")$
	(%i2) compile_diophantine_core()$
	(%i3) solve_diophantine(x^2 - 1621*y^2 - 39729690000, x, y)$
```

Measured on Maxima 5.49/SBCL, the full ladder for that equation:

| build | time |
|---|---|
| interpreted, before this Lisp work | 12.74 s |
| `compile_diophantine_core()` alone, before this Lisp work | 2.63 s |
| current build, no `compile_diophantine_core()` | 0.77 s |
| current build, with `compile_diophantine_core()` | 0.50 s |

`x^2 - 1621*y^2 - 900900` tracks it: 1.76 s interpreted before this work,
0.10 s now with `compile_diophantine_core()`. The project's own test suite
went from 64.9 s to 46.6 s over the same span. Compiling costs 0.045 s, once
per session, and calling it twice is harmless.

Because the seed search is now native either way, `compile_diophantine_core()`
buys less on this path than it used to — most of that win already shipped —
but it still earns its keep on the rest of the compiled core (`%pqa` and the
other thirteen functions in the list — the elliptic scan is separately
native, in `dio_elliptic.lisp`, and was never part of this list). It is
**opt-in on purpose**: it replaces function definitions in your session, which is yours
to ask for, not the library's to do on load. One translator warning about
`%form_class_roots_maxroots` is expected and benign — see Section M of
`diophantine_solver.mac` for why, and for why the set of compiled functions
is deliberately small.

## Tests

The test harness loads the library and runs assertions:

```sh
maxima --very-quiet -b test_diophantine_solver.mac
```

## Method notes

- **Classification** is driven by the discriminant `b² − 4ac`: `= 0` parabolic, `< 0` elliptic (finite), `> 0` non-square hyperbolic (Pell-type, generally infinite); pure `xy` forms are handled separately. One-variable equations are classified on `d² − 4af` instead, as `linear-1var` / `quadratic-1var`.
- **Local solubility** is checked over small primes to reject globally insoluble equations cheaply. It is *not* consulted on the one-variable path, whose root enumeration is already exact and complete; `test_solubility` still answers there if asked directly.
- **Linear** forms use the extended GCD; **finite** forms use divisor enumeration; the **hyperbolic** case uses a from-scratch Pell fundamental-solution solver (Maxima ships `cf()` but no Pell solver).
- The **closed form** decouples the coupled affine recurrence via Cayley–Hamilton into two scalar second-order recurrences, closed by `solve_rec`.

## linear_diophantine_conditions

A companion tool, in its own file (`linear_diophantine_conditions.mac`),
answering a different question. Given an already-**solved** linear
Diophantine system — left-hand sides are the non-free variables, right-hand
sides affine in one or more free integer parameters `%z1, %z2, ...` — it
reports which **integer** values of the free parameters make every non-free
variable satisfy a set of conditions, strict positivity by default.

Two engines split the work: **qepcad** does real quantifier elimination, in
`k` subprocess calls for `k` free parameters — level `i` projects onto the
first `i` free parameters and existentially quantifies the rest, yielding a
cylindrical stack of quantifier-free formulas. Maxima then walks that stack
for integer points using exact rational arithmetic. Integrality is usually
what decides the answer, and qepcad cannot express it — that split is the
tool's reason for existing. A region can be a perfectly good non-empty slice
of real space and still contain no integer point at all.

### Dependency

This module — and only this module — shells out to a `qepcad` binary that
must be on `PATH`; it also loads the Maxima-shipped `stringproc` and
`to_poly_solve` packages (the latter for the `%and`/`%or` noun operators used
to hold qepcad's formulas symbolically). **`test_diophantine_solver.mac`, the
main test suite, is untouched by this and depends on no external binary** —
the qepcad requirement belongs solely to `linear_diophantine_conditions.mac`
and its own test file.

### Public API

```maxima
linear_diophantine_conditions(eqns)              /* every non-free var > 0 */
linear_diophantine_conditions(eqns, conds)       /* explicit conditions */
linear_diophantine_conditions(eqns, conds, opts) /* ... plus options */
```

`eqns` is the solved system; `conds` is a list of relations (`>`, `>=`, `<`,
`<=`, `=`, `#`) over the non-free variables; `opts` is a quoted-key assoc
list, currently just `['budget = n]` (default `10^6`), the maximum number of
enumeration nodes the integer walk will examine before giving up. Free
parameters are **derived** from `eqns` (every symbol in a right-hand side
that is not a left-hand side, sorted) — there is no free-variable argument.

The reserved symbol `%all` stands in for every non-free variable and is valid
only as a condition's left-hand side:

```maxima
linear_diophantine_conditions(eqns, [%all < 0]);  /* every xi negative */
```

### The five statuses

| `'status` | meaning | `'solutions` |
|---|---|---|
| `'finite` | search space finite and fully covered | every solution |
| `'infinite` | unboundedness proven (recession-cone test) | one witness only |
| `'none` | proven no integer solution | `[]` |
| `'exhausted` | budget ran out, or unboundedness could not be decided | partial, not exhaustive |
| `'error` | qepcad missing/failed, or input rejected | `[]`, plus `'reason` and `'detail` |

**`'none` with `'real_status = 'satisfiable` means the real region is
non-empty and integrality alone eliminated it** — qepcad said yes, no integer
point exists anyway. That pairing, distinguishing it from `'none` +
`'real_status = 'unsatisfiable` (qepcad already said no), is the reason this
tool exists rather than a call to qepcad alone.

`'exhausted` is a deliberately honest "I could not tell" and is never
downgraded to `'none`: a disequality (`#`) condition, for instance, makes the
recession-cone test itself undecidable, since the ray `witness + n*d` can
cross the excluded hyperplane — the status ladder maps that to `'exhausted`,
never to a false `'infinite`.

`'error` results carry `'reason` and `'detail` (plus `'free_vars = []` and
the other placeholders, all empty) but deliberately carry **no**
`'real_status` — an error means qepcad's verdict was never obtained, and an
error must never quietly degrade into `'none`.

### Example

```maxima
load("linear_diophantine_conditions.mac")$
linear_diophantine_conditions(
  [J = -4*%z2 - 112593*%z1 + 204001718688,
   K = 64*%z2 + 1801499*%z1 - 3264047429229,
   L = -31*%z2 - 872606*%z1 + 1581031891236,
   M = 6*%z1 - 10871070]);
/* status = finite, two solutions:
     %z1 = 1811847, %z2 = 107353  ->  [J,K,L,M] = [5, 16, 11, 12]
     %z1 = 1811849, %z2 =  51056  ->  [J,K,L,M] = [7,  6,  6, 24]  */
```

### Tests

```sh
maxima --very-quiet -b test_linear_diophantine_conditions.mac
```

This is a separate test file from the main suite's
`maxima --very-quiet -b test_diophantine_solver.mac`, run separately for the
reason given above: only this module's suite needs `qepcad` on `PATH`.

## smith_normal_form

A second companion tool, in its own file (`smith_normal_form.mac`), with **no
dependencies at all** — core Maxima, no external binary, no loaded packages.

Given an integer matrix `A` it computes the factorisation

```
A = U . S . V
```

where `U` and `V` are unimodular (`det = ±1`, so their inverses are integer
matrices too) and `S` is rectangular diagonal

```
S = diag(d1, ..., dr, 0, ..., 0),   d1 | d2 | ... | dr,   di > 0
```

The `di` are the elementary divisors and `r` is the rank. With those sign and
divisibility conditions **`S` is unique** for a given `A` — `U` and `V` are
not. Note the convention: `V` is used **directly**, not transposed.

### Public API

```maxima
smith_normal_form(A)    /* [U, S, V, det U, det V], A = U . S . V */
smith_normal_form_S(A)  /* S alone; never forms U or V  */
elementary_divisors(A)  /* [d1, ..., dr], the nonzero divisors */
```

`det U` and `det V` are each `1` or `-1`. They are tracked as the
factorisation runs rather than computed from `U` and `V` afterwards: every
elementary operation multiplies a determinant by `-1` (a swap or a negation)
or leaves it alone (adding a multiple of one row to another), so carrying the
sign along costs no arithmetic. Computing them afterwards would not be
viable — `U` and `V` carry hundreds of digits per entry, and `determinant(U)`
was measured at 15.2s for a random 16×16 input and did not finish in fifteen
minutes at 18×18.

`A` may be any shape — square, wide, tall, rank-deficient, 1×1, all-zero.
Entries must be Maxima integers; anything else raises an error naming the
offending position, since Smith normal form over another ring is a different
algorithm.

```maxima
load("smith_normal_form.mac")$

smith_normal_form_S(matrix([2,0],[0,3]));
/* matrix([1,0],[0,6]) */

elementary_divisors(matrix([6,0,0],[0,10,0],[0,0,15]));
/* [1, 30, 30] */

block([r], r : smith_normal_form(matrix([1,2],[3,4],[5,6])),
       expand(r[1] . r[2] . r[3]));
/* matrix([1,2],[3,4],[5,6]) */
```

### Which entry point to use

`U` and `V` grow much faster than `S` — measured on random 8×8 matrices of
7-digit integers, 582 digits against 49. `S`'s growth is inherent (its entries
are ratios of gcd's of minors, so a 49-digit divisor there is the right
answer); the transform growth is not, and controlling it would need lattice
reduction, which is out of scope. **If you do not need `U` and `V`, use
`smith_normal_form_S` or `elementary_divisors`** — they never form the
transforms and so never pay for them.

### Tests

```sh
maxima --very-quiet -b test_smith_normal_form.mac
```

Independent of `test_diophantine_solver.mac`. Every matrix case is asserted
against the full contract — the factorisation, all three dimensions,
diagonality, non-negativity, zeros last, the divisibility chain, both
determinants, integrality, and rank agreement — followed by a randomised
sweep of 330 matrices including rank-deficient and common-factor families.
