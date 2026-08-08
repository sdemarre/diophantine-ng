# Packaging the library, then landing the Lisp fused seed search

**Status:** design approved, not yet implemented
**Resolves:** `docs/TODO.md` items **33** (loadable package) and **37** (Lisp
fused seed search), and folds in item **31** (`display2d : false` on load),
which measurement below shows is not separable from 33.
**Reads on:** [`lisp-fused-seed-search.md`](../../lisp-fused-seed-search.md) —
the two prototypes and their measurements, unchanged by this spec.

Item 37 lands second because it adds a third `.lisp` sibling, and item 37's own
"blocking work" list says it wants 33 resolved first rather than another
`load_pathname` hand-roll.

## Part 1 — item 33: make it a package

### What was measured on 2026-08-08, before this spec was written

Five facts. Three of them contradict what item 33 assumed, so they lead.

**1. The `.asd` route needs plain ASDF, not Quicklisp.** Item 33 recorded
maxima-asdf as "a dependency the developer must install" and the README's
install path is Quicklisp + drakma + two `maxima-init.lisp` edits. That is the
cost of `install_github`/`asdf_load`, which is glue we do not need.
`maxima-file.lisp` — the file that defines the `:maxima-file` component, 33
lines — is a standalone ASDF system with no Quicklisp dependency at all.
Measured: with `maxima-file/` and a draft `diophantine_solver.asd` on
`asdf:*central-registry*`, from `/tmp`:

```
:lisp (require :asdf)                                     => ASDF 3.3.1
:lisp (asdf:oos 'asdf:load-source-op "diophantine_solver")
print(solve_diophantine(x^2+y^2-25));                     => the 12 correct points
```

**2. The ASDF *compile* path is not viable for this library, and
`display2d : false$` is the first reason.** `asdf:load-system` runs
`compile-op`, which is `$translate_file` plus `compile-file`. It aborts:

```
translator: begin translating .../diophantine_solver.mac
Maxima encountered a Lisp error:
 #<function (lambda (var val)) :in ".../src/globals.lisp"> cannot be printed readably.
; compilation unit aborted
```

Isolated to two lines: a file containing only `display2d : false$` and
`foo(x) := x+1$` reproduces it exactly; the same file without the `display2d`
line translates clean. `display2d` carries an assign-hook lambda in
`globals.lisp` which the translator cannot dump. **Item 31 and item 33 are the
same defect seen from two sides**, which is why 31 is folded in here.

**3. Removing that line is not enough — the compile path fails twice more.**
With `display2d` stripped, translation proceeds and then dies on the sibling
load, because `load_pathname` is `false` under `$translate_file` and the
existing fallback misses:

```
file_search1: dio_elliptic.lisp not found in file_search_maxima,file_search_lisp.
; compilation unit aborted
```

And top-level globals do not survive what did get through — `x²−991y²−1` came
back `form_automorph: kbound must be a positive integer, got %automorph_kbound`.
That is item 36's "compile everything and get wrong answers" lesson at
whole-file scale. **Conclusion: ship for `load-source-op` only, and write the
refusal down where the next person will look for it.**

**4. Item 33 reads the predecessor's ASDF guard backwards.** It says of
`diophantine.mac:30`'s
`if is(using_asdf_loading='using_asdf_loading) then load(dio_lisp_helpers)`
that "when loaded through maxima-asdf that variable is *bound*, so the manual
load is skipped". Measured:

```
foo unbound:  is(foo='foo)  =>  true
bar : 1$      is(bar='bar)  =>  false
```

`is(x='x)` is **true when `x` is unbound**, so the guard fires exactly when the
variable is *not* set, and nothing in maxima-asdf ever binds it — it is a
user-set opt-out flag. The predecessor's measured `dio_lisp_helpers not found`
failure is that guard firing, not a mask hiding it. **We do not copy this
idiom**; the witness check below replaces it.

**5. `hyperbolic_examples.mac` is not scratch.** `test_diophantine_solver.mac:3222`
loads it — the pinned 125-equation corpus, part of the gate. It stays at the
package root.

### Repo layout

The package root becomes exactly the package:

```
diophantine_solver.mac      diophantine_solver.asd
dio_elliptic.lisp           dio_oracle.lisp          dio_hyperbolic_seed_search.lisp  (part 2)
test_diophantine_solver.mac hyperbolic_examples.mac  test_seed_tuples.mac (part 2)
README.md  CLAUDE.md  docs/
```

The other **44 tracked files** — `final_*`, `solve_*`, `verify*`, `pos_def_*`,
`good.mac`, the five `.wxm`, `solutions_21xy.txt`, `MATH_BASED_SOLVER.txt`, the
three `HANDOVER*.md`, `QUADRATIC_DIOPHANTINE_WORKFLOW.md` — move to `scratch/`
by `git mv`, preserving history.

**Why this is part of the packaging item and not unrelated tidying:** the
install route documented below is
`push(sconcat(dir, "$$$.mac"), file_search_maxima)`. That wildcard makes every
`.mac` in the package directory loadable by bare name in the caller's session.
Shipping a directory where `load(good)` and `load(verify)` resolve is not a
package.

Six inbound references to moved files are repathed in the same sweep — one
source comment (`diophantine_solver.mac:2134`, "Reproduce with
verify_automorph_ladder.mac"), the rest in `docs/` and the `HANDOVER*` files. A
half-converted state is worse than either, so this is one commit.

### `diophantine_solver.asd`

```lisp
(defsystem diophantine_solver
  :defsystem-depends-on ("maxima-file")
  :name "diophantine_solver"
  :author "Serge De Marre"
  :description "Solver for binary quadratic Diophantine equations"
  :components ((:file "dio_elliptic")
               (:file "dio_hyperbolic_seed_search")          ; added in part 2
               (:maxima-file "diophantine_solver")))
```

Its header comment carries facts 1–3 above in full: that `load-source-op` /
`asdf_load_source` is the supported operation, that `load-op` / `asdf_load` is
**refused** rather than untested, and the three distinct ways it was measured to
fail. Without that, the next reader sees an `.asd` and reasonably assumes
`asdf:load-system` works.

`dio_oracle.lisp` is deliberately **not** a component. It is the suite's
independent oracle; the library must not load it, and `dio_oracle.lisp`'s own
header states the rule.

### `display2d : false$` is deleted

`diophantine_solver.mac:103`. It is the only top-level `sym : val$` assignment
in the file, so this is a one-line removal, not a policy sweep. Nothing in the
project depends on the library setting it — `test_diophantine_solver.mac:2` sets
it itself, before loading the library, and the library never reads it.

Per item 31's requirement, `print_solutions`' output is re-read once under 2-D
and confirmed *different rather than broken* before this is called done. The
77 `print`/`sconcat`/`string` sites were all written under 1-D output.

### The sibling loader

Replaces the hand-rolled `pathname_directory(load_pathname)` concatenation at
`:141`, and is used by both `.lisp` siblings:

```maxima
%dio_load_sibling(fname, witness) := block([dir, ok],
  dir : if load_pathname = false then "" else pathname_directory(load_pathname),
  ok  : errcatch(load(sconcat(dir, fname))),
  if ok = [] then ok : errcatch(load(fname)),   /* file_search, or cwd when batched */
  if ?fboundp(witness) = false then
    error(<names fname and the witness entry point, states that solves needing
           it would otherwise be silently broken, and lists the four ways to
           make the file findable>))$
```

Four load modes must work, and the fourth is the one that is broken today:

| how the library is loaded | `load_pathname` | resolved by |
|---|---|---|
| bare name from the project dir | set | `dir` branch |
| absolute path from elsewhere | set | `dir` branch |
| after the `push` install idiom | set | `dir` branch |
| batched (`maxima -b diophantine_solver.mac`) | `false` | bare-name fallback, cwd or `file_search` |

**The witness check is the point of this function.** Today a missed sibling load
prints a `file_search1` line and *carries on*, leaving `%elliptic_scan`
undefined and every elliptic solve broken — measured in item 33, and the exact
silent-wrong-answer class this project has spent items 9, 10 and 20 on.
`?fboundp(?$%elliptic_scan)` returns the function object or `false`; verified
here. A miss becomes a loud error naming the file and the fix.

### README install section

Three routes, in this order:

1. **`push` onto the search paths** — zero dependencies, the Maxima idiom, the
   predecessor's primary route. Goes in `maxima-init.mac`.
2. **Drop the package under `~/.maxima/`** — both default search paths already
   start there (measured: `~/.maxima` on this machine holds only `binary/` and
   `test-directory-cached/`), so bare `load(diophantine_solver)` works with no
   configuration at all. The cheapest install target there is.
3. **ASDF**, optional — corrected per fact 1 to say *plain ASDF plus
   `maxima-file.lisp`*, `asdf_load_source` only, not Quicklisp.

### Gates for part 1

- Full suite green from the project directory.
- Full suite green **run from `/tmp`** with the library loaded by absolute path.
- `asdf:load-source-op` from `/tmp` loads and solves.
- Batched load (`maxima -b`) still resolves both siblings.
- `print_solutions` re-read under 2-D.

## Part 2 — item 37: the fused Lisp seed search

Decided from the two prototypes: **the fused version lands, the standalone
`%pqa_periods` one does not.** 19.7× against 8.6×, and the finding that decided
it is already recorded — translating `%pqa_periods` alone stops one function
short, because `%form_norm1_seeds` then becomes 83% of the solve.

`%pqa_periods` **stays in Maxima**. It is not dead after fusion: `%pell_classes`
calls it at `diophantine_solver.mac:2876` (LMM step 4, third sub-case) and
indexes into the materialised row list, and the suite has 9 direct assertions on
it. It also stays in `%diophantine_core_functions`.

### `dio_hyperbolic_seed_search.lisp`

Third sibling, loaded through `%dio_load_sibling` with `?$%form_norm1_seeds` as
witness. It defines `$%form_norm1_seeds` under the **real name** — no `_lisp`
suffix — so the three call sites at `:2673`, `:2679`, `:2687` are untouched.

That choice forces the retirement rather than merely permitting it: the `.mac`'s
own `%form_norm1_seeds` at `:2092` is evaluated *after* the sibling load at
`:141` and would silently shadow the Lisp definition. So it must leave the
library.

Its header prose moves to `dio_hyperbolic_seed_search.lisp` — the SIGN CLOSURE
note, the two-expansion contract, and the negation-then-dedup **order**. That
prose is load-bearing (item 28 measured that the downstream dedup removes ~half
the points) and it belongs with the implementation, not with the oracle.

### The Maxima implementation is retired into the suite

It moves to `test_diophantine_solver.mac` as `%form_norm1_seeds_oracle`, keeping
its body. It still works there: it calls `%pqa_periods`, which stays in the
library.

This follows item 25's precedent of keeping superseded implementations as
oracles, satisfies `dio_oracle.lisp`'s rule that an oracle must not share an
implementation with what it checks, and converts the real cost of this item —
two implementations to keep alive — into test coverage.

`'%form_norm1_seeds` comes **out** of `%diophantine_core_functions`. If it did
not, `compile_diophantine_core()` would raise: it checks
`member(f, map(op, functions))` and a Lisp `$`-function is not in `functions`.
That guard firing here is the guard doing its job.

### Validation: prove the preconditions, do not re-check them

Fusing inlines the walk, so `%pqa_periods`' four argument checks no longer run
on this path. Three of the four are **implied** by checks the fused function
already makes, and the header carries the argument rather than the redundant
code:

- `R ≠ 0` (checked) ⟹ `Q0 = ±2R ≠ 0`, the `Q0 ≠ 0` precondition.
- `Q² − 4PR = D` (checked) ⟹ `Q² − D = 2P·(2R) ≡ 0 (mod 2R)`, which is
  `P0² ≡ D (mod Q0)` for both expansions, since the second negates both.
- `nper ≥ 1` is not an argument here; the fused walk hard-codes `nper = 2`.

**`D > 0` and non-square is genuinely independent and gets an explicit check.**

The prototypes' error text is coarser than the Maxima originals, which name the
offending value and say which invariant broke. All three surviving checks
(`R ≠ 0`, `P` integral, `Q² − 4PR = D`) plus the new `D` check are restored to
that standard. These are loud errors today and must stay loud — they catch a
caller reaching the function with a state the T-reduction ladder should have
prevented.

**Two of them are already gated for free.** The suite has four direct
`%form_norm1_seeds` call sites, and `test_diophantine_solver.mac:1006` and
`:1010` are `errcatch` assertions that the function *raises* — on
`(0, 3, 1, 5, 1, 9)` and on `(5, -13, 1, 287719, 28505, 148)`. The Lisp version
has to raise on the same two inputs or the suite goes red, with no new test
written. The other two sites (`:978`, `:997`) pin returned seed lists and become
ordinary cross-implementation checks.

### The differential gate

Harvest happens **before** the swap, while the Maxima implementation is still
the live one:

1. Wrap `%form_norm1_seeds` to append its `(a, b, c, n', T, D)` arguments to a
   global.
2. Run the suite's existing equation grids — `test_hyperbolic_sweep`'s 576
   generated equations and the 125-equation corpus. Real tuples, free, and
   valid by construction, which matters because the constraints (`P` integral,
   `Q² − 4PR = D`) make random tuples useless.
3. Dump the uniques to a checked-in `test_seed_tuples.mac`.

Then `test_seed_search_differential()` in the suite diffs the Lisp function
against `%form_norm1_seeds_oracle` over every tuple, comparing **full lists
including order**, since order is contract and feeds the downstream
canonicalise-and-dedup.

**And the gate on the gate.** The prototype's bug — negating `Q` and `R` in the
*test parameters* rather than only the walk's starting point — returned 2 seeds
where the truth is 4: no error, correct shape, plausible values, first element
identical. So after the corpus exists, **reintroduce that mutation deliberately
and confirm the differential test goes red.** A corpus that does not catch the
one bug we know about is decoration, not a gate. If it passes under mutation,
widen the corpus until it fails, then remove the mutation.

### The footgun, documented in two places

**Redefining a function after `compile()` breaks it silently.** Swapping
`%pqa_periods` for a Lisp version *after* `compile_diophantine_core()` made the
solve return a wrong answer in 0.02 s. This lands in the headers of both
`compile_diophantine_core` and `dio_hyperbolic_seed_search.lisp`. Our own swap
happens in source, so we are not exposed — but anyone combining item 36 with
hand-written Lisp is.

### Gates for part 2

- Full suite green, at or above the current passing count with no new failures.
- The differential test present, green, and **verified to fail under the
  reintroduced prototype bug**.
- Timings on `x²−1621y²−39729690000`: ~0.654 s with `compile_diophantine_core()`,
  ~0.978 s without, against 2.70 s today.
- `x²−1621y²−900900` tracks: ~0.093 s against 1.76 s interpreted.

## Out of scope

- **Item 32** (texinfo documentation). Item 33 asked whether an out-of-tree
  package's `.info` can reach `describe`, and maxima-asdf turns out to ship an
  `info-index` ASDF component type for exactly that — it copies a `<system>.info`
  alongside the compiled output. That is the lead item 32 should start from; it
  is recorded here and not pursued.
- **Item 34** (emit an rtest file) and **item 30** (split `TODO.md`).
- Installing Quicklisp, drakma or maxima-asdf on this machine. Fact 1 removes
  the need, and `install_github` fetches from a GitHub repo, which this project
  does not have.
