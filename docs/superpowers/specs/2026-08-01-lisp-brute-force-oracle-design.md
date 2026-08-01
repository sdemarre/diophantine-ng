# TODO item 25 — compiled Lisp brute-force oracle

**Status:** implemented 2026-08-01 per
`docs/superpowers/plans/2026-08-01-lisp-brute-force-oracle-impl.md`. The
conversion of existing oracles (§6) remains out of scope and undone.

**Scope note:** this is **test infrastructure only**. It adds a new oracle
beside the existing ones and converts none of them. Nothing in
`diophantine_solver.mac` changes, so no library answer can change.

## 1. Why

The suite's brute-force oracles run in the Maxima interpreter. Two shapes:

- `%brute_points(coeffs, box)` (`test_diophantine_solver.mac:2261`) — an O(box)
  scan over `x` solving the quadratic in `y`;
- O(box²) lattice double loops evaluating `ratsimp(subst([x = xi, y = yi], eq))`
  at every point (item 2's sweep at `:2621`, item 20's completeness check).

Measured on `x²+10xy−11y²−12x−y−1`, the O(box²) shape. **The rightmost column
is the pre-implementation PROTOTYPE** — a bare Lisp `defun` loaded from a file,
evaluating the polynomial fresh at every point, with no forward differencing —
kept for the record, not a description of the built oracle in this file: the
gap between it and the built oracle (0.002 s and 0.008 s at box 300 and 1000,
respectively — see `docs/TODO.md` item 25 and `dio_oracle.lisp`'s header) is
itself the evidence that forward differencing was worth adding:

| box | points | Maxima `ratsimp(subst(…))` | Maxima, arithmetic inlined | Lisp `defun`, prototype, no forward differencing |
|---|---|---|---|---|
| 100 | 40,401 | 0.169 s | — | ~0 s |
| 300 | 361,201 | **1.30 s** | ~1.0 s | **0.005 s** |
| 1000 | 4,004,001 | ~14 s (extrapolated) | — | **0.055 s** |

**`ratsimp` is the minority cost.** Removing it entirely — hand-inlining the
arithmetic, still in Maxima — only goes 1.30 s → ~1.0 s. What is being paid for
is Maxima's loop and evaluator, which is why optimising the oracle *within*
Maxima is not the fix.

The gain buys **box**, and box is what the oracles are short of: item 2's entry
records two real solutions outside a ±40 box (`(143,−12)`, `(−49,20)`) that had
to be covered by hand-written exact-set pins instead.

## 2. Reference implementation, and where this departs from it

`~/src/diophantine-old/dio_lisp_helpers.lisp:80` (`make-bf-checker-form`, used
by `$dio_brute_force` at `:103`) already does the central trick: splice the
coefficients into a `lambda` form as literals, `compile` it, call it. Two things
are taken from it and two are deliberately not.

**Taken:**

- **Literal splicing with zero-term elision.** Terms whose coefficient is `0`
  are omitted from the generated form, so `x² − y²` compiles to a two-term loop
  body rather than a six-term one with four multiplications by zero.
- **Forward differencing.** `f(x, y+1) − f(x, y) = c·(2y+1) + b·x + e`, so the
  inner loop does one `incf` per lattice point instead of re-evaluating the
  polynomial. (The old code writes this as `2cy + bx + e + c`, the same value.)

**Not taken:**

- **`(declare (type fixnum …))` under `(optimize (safety 0))`.** On
  `11y²+18xy+73x²−4512273113` — a real equation from item 13 — intermediates
  exceed `most-positive-fixnum` and this wraps *silently*. Silent wrong answers
  are the failure mode this project keeps finding; an oracle is the last place
  to accept one. See §4.
- **Compiling into a global named function.** The old code does
  `(compile 'bf-fun …)` then `(funcall 'bf-fun …)`, so two oracles cannot
  coexist and the second construction clobbers the first. This design returns
  a fresh, unnamed compiled function each time instead.

## 3. API

New file `dio_oracle.lisp` at the repo root, `(in-package :maxima)`. No ASDF
packaging — the old repo's `.asd` exists to build a Maxima share package, which
this project does not do. The suite loads it with `load("dio_oracle.lisp")`;
under SBCL that already produces native code, so no separate `compile-file`
step is needed.

Two functions:

```lisp
(make-oracle a b c d e f box &optional fixnump)   ; → niladic compiled function
```

Pure Lisp, the core. Returns a compiled, niladic function -- not a closure over
captured lexical bindings, but coefficients and box baked in as literals -- with
all eight parameters, including `fixnump`, spliced in at construction. Calling
it with no arguments scans the box and returns the solutions.

```lisp
($dio_brute_force a b c d e f box &optional fixnump)   ; the only Maxima entry point
```

which is `(funcall (make-oracle …))`. From Maxima:

```maxima
dio_brute_force(1, 10, -11, -12, -1, -1, 300);   /*  [[-11, -12], [143, -12]]  */
```

**Why one entry point rather than a constructor plus a runner.** Maxima *can*
hold the compiled function as an opaque value — measured, `type-of` on it
reports `compiled-function` — so a two-step `make_oracle` / `oracle_run` API is
possible. It is not worth it: no consumer calls the same oracle twice, since
every call site has different coefficients, so there is no compiled function to
reuse and the second step is pure ceremony at every call site. The Lisp-level
`make-oracle` still returns a lambda, which is what keeps the construction and
the scan separately testable, and is what makes a caching layer possible later
without an API change if the per-call compile cost (§6) ever proves to matter.

The name matches the old repo's `$dio_brute_force`, which is the same operation
with the same argument order.

**Box semantics:** both coordinates are bounded, `x, y ∈ [−box, box]`. This
matches `%brute_points`, which bounds both so the two helpers describe the same
region.

**Return value:** `((mlist simp) ((mlist simp) x y) …)` — a Maxima list of
Maxima pairs, usable directly by the suite with no conversion pass.

**Ordering is contract, not incidental:** ascending lexicographic by `(x, y)`.
The generated loops run `x` then `y` ascending and `push`, so the accumulator is
descending and is `nreverse`d once at the end. This makes the cross-check in §5
an exact list equality against `sort(%brute_points(…))` rather than a
set comparison.

## 4. Arithmetic

**Default (`fixnump` absent or `nil`): generic arithmetic.** No type
declarations; `(declare (optimize (speed 3) (safety 1)))`. SBCL's generic `+`
and `*` promote to bignum automatically, so the oracle is correct at any
coefficient size. This is slower per point than declared fixnum arithmetic and
still orders of magnitude faster than the Maxima interpreter.

**`fixnump = t`: declared fixnum arithmetic**, `(safety 0)`, matching the old
implementation's speed.

**The fixnum path is guarded at construction, once.** `make-oracle` computes the
conservative bound

```
(|a| + |b| + |c| + |d| + |e|) · box² + |f|
```

and signals `merror` — deliberately, not Lisp's `error`, so that Maxima's
`errcatch` sees it — if it is not `< most-positive-fixnum` (=
`4611686018427387903` on 64-bit SBCL; measured, not assumed).

**Two corrections to that bound**, both found while checking it against the
generated loop, and both cases where it would have *accepted* a box that wraps:

1. **The accumulator runs one step past the box.** The inner loop `incf`s `fxy`
   after processing `y = box`, so it transiently holds `f(x, box+1)`. The bound
   must use `box+1`, not `box`.
2. **The difference term is not covered by the polynomial bound.** Take
   `c·y²` with `a = b = d = e = f = 0` and `box = 1`: the polynomial bound is
   `|c|`, while the increment `c·(2y+1)` reaches `3|c|`. A `c` just under
   `most-positive-fixnum` passes the guard and then overflows on the first
   `incf`.

The bound is therefore the sum of both parts, each evaluated at `box+1`:

```
B = (|a|+|b|+|c|+|d|+|e|)·(box+1)² + |f|      ; any value the accumulator holds
  + (2|c|+|b|)·(box+1) + |c| + |e|            ; any single increment
```

Summing rather than taking the max is deliberate: it also bounds the
intermediate `fxy + delta`, not merely each operand. The result is loose — it
ignores that the `d`, `e` terms are linear — which is the right direction: it
can refuse a box that would in fact have been safe, but never accepts one that
would wrap. It costs nothing at runtime, being evaluated once per oracle
construction rather than per lattice point, and it turns an opt-in unsafe flag
into an opt-in *fast* flag.

## 5. Tests

One new block, `test_lisp_oracle_item25`, in `test_diophantine_solver.mac`.

**Agreement, as exact list equality** — not set comparison, since §3 makes
ordering contract:

- against `sort(%brute_points(coeffs, box))` on a spread of equations with
  `c ≠ 0`;
- against the `ratsimp(subst(…))` double loop on the same equations *plus* the
  `c = 0` cases, which `%brute_points` raises on and this oracle handles.

Box small enough that the Maxima side stays cheap; the point of the assertion is
agreement, not speed.

**Bignum correctness.** Item 13's `11y²+18xy+73x²−4512273113` is the motivating
real equation, but it cannot be the assertion: its solutions are
`[±7299, ∓15580]`, the box is symmetric about the origin (§3), and a ±7299 box
is 213 million points — about 3 s, over the suite's per-test budget. The
overflow is reproduced instead by **large coefficients over a tiny box**, which
is the same arithmetic in an affordable number of points:

`10¹⁸x² + 10¹⁸y² − 2·10¹⁸ = 0` over box `2` — 25 lattice points, solutions
`(±1, ±1)`. Intermediates reach `8·10¹⁸`, against
`most-positive-fixnum = 4611686018427387903 ≈ 4.6·10¹⁸` (SBCL, 64-bit;
measured, not assumed). Two assertions: the default path returns exactly the
four points, and `fixnump = t` **raises** rather than returning a wrapped
answer — the §4 bound is `2·10¹⁸·4 + 2·10¹⁸ = 10¹⁹`, comfortably over.

**Degenerate shapes:** all-zero solution sets, and a box of `0` (the single
point `(0,0)`).

No existing oracle is converted and no existing assertion changes, so the suite
count moves by exactly the number of new assertions.

## 6. Explicitly out of scope

- **Converting `%brute_points` and the sweep loops.** TODO item 25's own
  prescription: the oracle is what everything else is believed against, so it is
  verified against the incumbent before replacing it. Conversion is follow-up
  work, and until it happens no suite runtime improves.
- **Converting the conversion follow-up's design to account for compile
  cost.** The cost itself is now measured (`docs/TODO.md` item 25): 20
  `dio_brute_force` calls at box 0 take 0.017 s total, about 0.85 ms per call,
  essentially all compile — the box-300 scan itself is under 1.2 ms, so compile
  time already dominates a single call. That materially changes how the
  conversion follow-up looks (the suite's cost is spread over many small
  oracles rather than one large one, so thousands of equations means thousands
  of `compile` calls), but designing the conversion around it is follow-up
  work, not here.
- **Expressions above degree 2.** Six coefficients only, matching the library's
  own guard (item 23).
- **The old repo's `pos` flag** (scan only non-negative coordinates). No caller
  wants it.
- **Item 1's use of a brute-force oracle** to construct an extra-period
  triggering case. Same tool, different question; this design does not attempt
  to serve it.

## 7. One mechanical fact, so it is not rediscovered

**`:lisp` in a Maxima batch file reads a single LINE.** A multi-line `defun`
written after `:lisp` fails with `incorrect syntax` on line 2. Lisp helpers must
live in their own `.lisp` file brought in with `load(…)` — which is what the old
repo does and what §3 specifies.
