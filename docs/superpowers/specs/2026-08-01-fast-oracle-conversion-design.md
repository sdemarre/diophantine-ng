# TODO item 25, part 2 — an O(box) compiled oracle, and the conversion

**Status:** implemented 2026-08-01 per
`docs/superpowers/plans/2026-08-01-fast-oracle-conversion-impl.md`. Completes
the conversion half of `docs/TODO.md` item 25, which the first part deferred.
§3 below describes `dio_points` as splice-and-compile-per-call; that is no
longer how it is built — see the note at the top of §3 for what changed and
why.

**Scope note:** test infrastructure only. Nothing in `diophantine_solver.mac`
changes, so no library answer can change.

## 1. Why the obvious conversion is wrong

Item 25's first part built `dio_brute_force`, a compiled Lisp O(box²) lattice
sweep, measured at 0.002 s for 361k points against 1.30 s for the Maxima
`ratsimp(subst(…))` loop — about 650×. The plan was then to convert the suite's
oracles to call it.

**Measured, that conversion is a regression.** `%brute_points`
(`test_diophantine_solver.mac:2267`) is not a naive sweep: it scans `x` and
solves the resulting quadratic in `y`, so it is **O(box)**, doing 121 iterations
per equation at box 60 rather than 14,641. The Lisp sweep's ~300× constant-factor
advantage does not cover being a box-factor worse algorithm:

| | box 60, 336-equation grid |
|---|---|
| `%brute_points` (Maxima, O(box)) | **0.278 s** |
| `dio_brute_force` (Lisp, O(box²)) | **0.318 s** |

Identical results (1560 points), and the Lisp oracle is *slower*. Per call:

| box | `%brute_points` | `dio_brute_force` | winner |
|---|---|---|---|
| 60 | 0.001 s | 0.002 s | Maxima, 2× |
| 120 | 0.001 s | 0.002 s | Maxima, 2× |
| 300 | 0.010 s | 0.002 s | Lisp, 5× |
| 600 | 0.007 s | 0.004 s | Lisp, 2× |

The crossover is near box 150. **At the time of this decision, the suite's
sweeps ran at box 60 and 120**, and its O(box²) `ratsimp` loops ran at
**box 6** — 169 points over 5 equations. Only two call sites ran at box 300.
So converting to `dio_brute_force` would slow the dominant consumer and save
milliseconds at the rest. (Those sweep boxes were later raised to 3000 —
see `docs/TODO.md` item 25, "Boxes raised" — which only widens this margin:
O(box²) degrades faster than O(box) as box grows, so it strengthens rather
than weakens the case against `dio_brute_force` here.)

The 650× figure was measured at box 300 on the O(box²) shape. That is a real
number about a shape the suite does not use.

## 2. What to build instead

Port `%brute_points`' algorithm into compiled Lisp. Then the oracle is O(box)
**and** compiled, which beats both existing oracles everywhere.

Prototyped and measured before this design was written:

| | time | points |
|---|---|---|
| `dio_points` box 60 | 0.002 s | 2 |
| `dio_points` box 300 | 0.002 s | 3 |
| `dio_points` box 4000 | 0.002 s | 4 |
| `dio_points` box **20000** | **0.003 s** | 4 |
| `%brute_points` box 60 | 0.001 s | 2 |

**Box is effectively free up to ~20000.** In this prototype, per-call cost was
dominated by the ~0.85 ms `compile`, not by the scan itself. **This is
superseded by §3's note below**: the compile was removed in Task 2b, so the
shipped code performs no compile at all and "box is free" now rests on the
scan being linear, not on a compile subsidy that no longer exists (measured:
box 20000 is 0.001 s). Either way, that is the real prize here — not saving
the 0.3 s the oracles currently cost out of a 35.9 s suite (under 1%), but
raising box by two to three orders of magnitude at roughly constant cost.

## 3. The new oracle

**Superseded during implementation (2026-08-01) — kept below as the
as-designed text, not as a description of the shipped code.** `dio_points`
was first built exactly as this section specifies: `make-points-oracle`,
coefficients spliced in as literals, `(compile nil …)` per call. That cost
the suite ~0.7 s: `test_hyperbolic_sweep` alone calls the oracle 576 times
with different coefficients each time, so nothing amortises the ~0.85 ms
compile, and this scan's own loop runs box times rather than the box² times
`dio_brute_force`'s loop runs — so the compile was the entire per-call cost,
not a fraction of it. It was replaced with `dio-points-scan`, one ordinary
function taking `a b c d e f box` as arguments, compiled once when
`dio_oracle.lisp` loads; `$dio_points` calls it directly. Measured:
**0.663 s → 0.001 s** over the same 336-equation grid used for the design's
own comparisons, identical results. See `docs/TODO.md` item 25 ("Resolved")
for the full account.

`make-points-oracle` in `dio_oracle.lisp`, built the same way as the existing
one — coefficients spliced in as literals, `(compile nil …)`, returning a
niladic compiled function — with a single Maxima entry point:

```lisp
(make-points-oracle a b c d e f box)   ; → niladic compiled function
($dio_points a b c d e f box)          ; = (funcall (make-points-oracle …))
```

Same conventions as `dio_brute_force`, so the two are interchangeable at a call
site: both coordinates bounded to `[−box, box]`, return value
`((mlist simp) ((mlist simp) x y) …)`, and **ascending lexicographic ordering by
`(x, y)` as contract**.

**No `fixnump` variant.** `dio_brute_force` has one because its inner loop runs
per lattice point, where declared arithmetic pays. This scan runs per *row* and
is already dominated by `compile`, so a fixnum path would add the guard's
complexity for no measurable gain. Generic bignum arithmetic only.

### 3.1 The `c ≠ 0` shape

For each `x` in `[−box, box]`:

```
B  = b·x + e
dy = B² − 4c·(a·x² + d·x + f)
if dy ≥ 0 and (isqrt dy)² = dy:
    for s in (+1, −1):            ; only +1 when rt = 0
        y = (−B + s·rt) / 2c      ; via truncate; keep only exact quotients
        if |y| ≤ box: emit (x, y)
```

Three details that are easy to get wrong and are therefore contract:

- **`rt = 0` emits one root, not two.** Otherwise a double root is emitted
  twice. `%brute_points` handles this differently, with a `member` check against
  the accumulated list — which is O(n²) and the reason its own accumulation is
  quadratic; the `rt = 0` test is the same fix done cheaply.
- **Exact division via `truncate`'s second value.** The remainder is zero
  exactly when the division is exact.
- **The two roots are sorted ascending before emission.** `x` ascends in the
  loop, so sorting within a row is what makes the whole result ascending
  lexicographic. Whether `+rt` or `−rt` gives the larger `y` depends on the sign
  of `c`, so this cannot be decided at code-generation time.

### 3.2 The `c = 0` shape

With `c = 0` the equation is **linear in `y`**: `(b·x + e)·y + (a·x² + d·x + f) = 0`.
For each `x`:

- `b·x + e ≠ 0` — one exact-division test, at most one `y`.
- `b·x + e = 0` and `a·x² + d·x + f = 0` — **every** `y` in the box satisfies it;
  emit the whole column.
- `b·x + e = 0` and `a·x² + d·x + f ≠ 0` — no solution at this `x`.

So `c = 0` is O(box) as well, not a fallback to the quadratic sweep. This is
coverage `%brute_points` never had: it raises
`"%brute_points: c = 0 not supported by this scan"`, because its formula divides
by `2c`.

**One stated limitation, not a guard.** The all-zero equation
`dio_points(0,0,0,0,0,0,box)` correctly returns every lattice point in the box —
`(2·box+1)²` of them, 1.6 billion at box 20000. That is the right answer and an
unusable amount of memory. No guard is added, because any threshold would be
arbitrary; the degenerate case is simply not called with a large box, and the
existing assertion for it uses box 2. The same is already true of
`dio_brute_force`.

## 4. What happens to the existing oracles

**Both stay, demoted to cross-check duty.** Neither is called by any test
except the agreement assertion.

- `dio_brute_force` (O(box²) Lisp sweep) — obviously correct by inspection,
  which is exactly what a reference oracle needs to be. The new scan is the one
  with subtle parts (perfect-square test, division by `2c`, double roots, the
  `c = 0` split), and it is the one every other test will be believed against.
- `%brute_points` (Maxima) — ~30 lines, costs nothing to keep, and is the only
  remaining oracle not written in Lisp. Keeping it means a shared misconception
  in the Lisp file cannot pass unnoticed. Its `c = 0` error stays as-is, since
  only the cross-check calls it and the cross-check knows to skip that shape.

This is the same discipline the first part used: verify against the incumbent
before trusting the replacement. The difference is that here the incumbents
become permanent cross-check fixtures rather than being left in place as
working code.

## 5. Conversion

The ~12 `%brute_points(cf, box)` call sites become `dio_points(...)`.
The signatures differ — `%brute_points` takes a coefficient **list**, `dio_points`
takes six scalars — so each site splats: `dio_points(cf[1], cf[2], cf[3], cf[4],
cf[5], cf[6], box)`.

Sites, from `test_diophantine_solver.mac`: `:2171`, `:2354`, `:2365`, `:2838`,
`:3047`, `:3051`, `:3062`, `:3066`, `:3080`, `:3084`, `:3094`, `:3098`.

**Not converted:** the `%brute_points` call inside `test_lisp_oracle_item25`
(`:3981`) and the `ratsimp(subst(…))` loop inside the same block (`:3995`) — both
are the cross-check itself, and converting them would make it compare
`dio_points` against `dio_points`. The `ratsimp` loop at `:2628` (item 20's
completeness check, box 6) is left alone: at 169 points over 5 equations it costs
a few milliseconds, and it is a second independent oracle for that block.

## 6. Box increases

**Measured per site, not raised by a blanket rule.** The oracle is no longer the
cost — at these sites it is compared against `%points_in_box(r[1], box)`, which
**instantiates the solver's parametric families over the box**. Raising the box
makes the *solver* side do more work, and that is now the binding constraint.

The implementation measures each site end-to-end at its current box and at
candidate larger ones, and raises each only as far as the total stays within the
stated budget: **the suite's total wall time stays roughly flat** (currently
35.9 s). Sites where the solver side makes a larger box expensive keep their
current box, and the plan records the measurement rather than silently leaving
them.

This is the one part of this design whose outcome is not predetermined. It is
deliberately specified as a measurement with a budget rather than as target
numbers, because the numbers depend on solver behaviour that has not been
measured yet.

## 7. Tests

Extend `test_lisp_oracle_item25`, and add assertions for the new scan:

- **Three-way agreement.** `dio_points`, `dio_brute_force` and `%brute_points`
  agree as exact list equality over a coefficient grid. The prototype ran 525
  equations with all three agreeing (`%brute_points` skipped on the `c = 0`
  rows, where the other two still agree). The in-suite grid is trimmed to keep
  the block cheap, since `dio_brute_force` is O(box²).
- **`c = 0` shapes**, which only the two Lisp oracles can compare on: a
  `b·x+e ≠ 0` case, and the whole-column case where `b·x+e = 0` and
  `a·x²+d·x+f = 0`.
- **Double roots** — an equation whose discriminant vanishes at some `x`,
  asserting the point appears exactly once.
- **Ordering**, asserted directly rather than inferred: the result equals its
  own `sort`.
- **A large box**, pinning that box 20000 completes well inside a time budget —
  the property the whole design rests on.

## 8. Out of scope

- Any change to `diophantine_solver.mac`.
- A `fixnump` fast path for `dio_points` (§3).
- Retiring `dio_brute_force` or `%brute_points` (§4).
- The parked non-discriminating constant in the existing
  `guard covers the difference term` assertion — a known, ruled-on finding that
  stays as it is.
