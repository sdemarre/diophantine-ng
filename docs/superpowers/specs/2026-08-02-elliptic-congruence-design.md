# Elliptic solver: congruence roots + definite-form reduction

**Status:** design approved, not yet implemented
**Resolves:** `docs/TODO.md` item 27
**Supersedes for the elliptic path:** the `Θ(√n)` scan in `%solve_elliptic`
(`diophantine_solver.mac:831`) and `dio_elliptic.lisp`, which are retained but
no longer dispatched.

## Problem

`%solve_elliptic` walks every integer `x` in the admissible range and tests
whether `Δ_y` is a perfect square. That is `Θ(√n)` work for an output of size
`O(n^ε)`. Item 13 compiled the scan to Lisp and bought ~290×; what survives is
the asymptotics, and item 27 records the case that makes them binding:

| equation | solutions | scan steps | scan time |
|---|---|---|---|
| `x²+xy+y² = 194963444966161417` | 12,288 | 1,019,708,311 | 18.4 s |
| `31x²+11xy+y² = 194963444966161417` | 12,288 | 1,019,708,311 | 30.9 s |
| `x²+xy+y² = 20081234831514625951` | 24,576 | 10,348,909,077 | ~5 min (projected) |

A billion scan steps for 12,288 answers is the whole argument. The last row also
pushes `Δ_y` past `most-positive-fixnum` into bignum, so its per-iteration
constant rises on top of the 10× step count.

The fix direction is the move item 6 already made on the hyperbolic path:
replace the walk with a congruence solve whose **cost follows the factorisation
of `n`, not its square root**.

## Prototype evidence

Everything below was measured before this spec was written, with a throwaway
prototype of the two new pieces (`proto.mac`/`proto2.mac`/`proto3.mac`, not
checked in) driving the *existing* shared stages.

**The two target rows, both solved.** These timings are the homogeneous core
(`%form_class_roots` + reduction + pullback) only, without the affine lift,
dedup or sort — those are measured separately below:

```
k=11  n = 194963444966161417    12,288 points   0.878 s   (scan: 18.4 s)
k=12  n = 20081234831514625951  24,576 points   2.167 s   (scan: ~5 min)
```

The k=12 row is item 27's stated target — "currently intractable". All 24,576
points were verified against `x²+xy+y² = n` individually; zero failures.

**Differential agreement, 17 of 17.** The full-pipeline prototype matched
`%solve_elliptic` exactly — same points, same count — on: square-scale
(`x²+y²=25`), `x²+y²=1105`, `x²+xy+y²=53599`, `2x²+3xy+5y²=7`, negative-definite
(`−x²−y²+25`), three `d,e ≠ 0` cases, content `cg=2` and `cg=3`, the
class-number-2 pair `x²+5y²=21`/`=3`, the dual rung `5x²+y²=21`, `x²+y²=−1`,
`x²+y²=0`, `4x²+2xy+3y²=44`, and `6x²+3xy+2y²+x+y=60`.

**Two stages proved load-bearing by omitting them.** Dropping
`%form_square_scales` made `x²+y²=25` return 8 points instead of 12 — the four
imprimitive `(±5,0),(0,±5)` are only reachable through the `g=5` pass. And on
`D=−20` (class number 2), `n=3` produces 2 congruence roots of which **0**
survive the class filter, matching the scan's `[]`; `n=21` produces 4 roots of
which all 4 survive.

**Costs of the surrounding steps**, on the k=12 point set:

```
ifactors(n)          0.0   s
sort(points)         0.014 s
member-based dedup   4.244 s   -- and removed nothing (24576 -> 24576)
```

`member` dedup is `O(n²)` and costs twice the entire solve. It must be
hash-based; see §6.

**A flag raised and withdrawn.** `%form_class_roots_maxroots : 4096`
(`diophantine_solver.mac:1454`) looked like a ceiling the k=12 row would sit
exactly on. It is not: the guard lives inside `%form_class_roots_pp`'s `p | 2a`
lift branch and caps roots *per prime power*. `%form_class_roots` CRT-combines
across primes with no cap, each of the twelve primes here contributes 2 roots,
and the k=12 run confirms it. **No change to that constant is in scope.**

## 1. Architecture

`%solve_elliptic_congruence(coeffs, vars)` mirrors `%solve_hyperbolic_legendre`
stage for stage. Only stage 4 and the dedup/sort are new code; everything else
is an existing, tested function called unchanged.

| stage | function | status |
|---|---|---|
| 1a | negate when `a < 0` | new, one line |
| 1b | content `cg = gcd(a,b,c)`, `fa,fb,fc`, `fD = D/cg²` | reused |
| 1c | `%legendre_homogenize` → `n, α, β, sc` | reused |
| 2 | `%form_square_scales(n)` | reused |
| 3 | `%form_class_roots(fa,fb,fc,n')` via the T-ladder | reused |
| 4 | `%form_norm1_seeds_definite` | **new** |
| 5 | integrality gate `(X+α)/sc`, `(Y+β)/sc` | reused |
| 6 | hash dedup, sort to the scan's order | new |

Reusing stages 1–3 and 5 is what makes this a project rather than a research
problem, and it is why item 27's listed hazards — `d,e ≠ 0` landing on a coset,
non-primitive `n`, imprimitive forms — need no new work: the Legendre transform
plus the integrality gate already handle the first, `%form_square_scales` the
second, the content reduction the third.

## 2. Stage 1a: definiteness

`Δ < 0` gives a definite form, but it may be *negative* definite (`a < 0`,
`c < 0`). Gauss reduction assumes positive definite, and `R = a·n'` must be
positive for stage 4's precondition. Negating all six coefficients
`(a,b,c,d,e,f) → (−a,−b,−c,−d,−e,−f)` preserves the solution set exactly and
makes `a > 0`, so it runs unconditionally when `a < 0` and nothing downstream
needs a sign branch. Verified on `−x²−y²+25`.

`a = 0` is impossible here: `Δ = b²−4ac = b² ≥ 0` would not be elliptic. The
dispatcher guarantees `Δ < 0`, so `a` and `c` are both nonzero and share a sign.

## 3. Stages 1c–2: degenerate `n`

After homogenisation and the content division:

- **`n < 0`** — a positive definite form takes no negative values, so return no
  solutions. Not an error.
- **`n = 0`** — `aX²+bXY+cY² = 0` with `Δ < 0` forces `X = Y = 0`, so there is
  exactly one candidate `[0,0]`, which then faces the stage-5 gate like any
  other. This is the same degenerate-FINITE reasoning `%solve_hyperbolic_legendre`
  uses, reached by a different route (there, `Δ` non-square). Verified on
  `x²+y²=0` returning the single point `(0,0)`.
- **`cg ∤ n`** — genuine no-solution, as in the hyperbolic path.

## 4. Stage 4: the one new algorithm

`%form_norm1_seeds_definite(a, b, c, np, T, D)` replaces `%form_norm1_seeds`'
PQa convergent scan. Signature and contract match it: integer points `[X,Y]`
with `a·X² + b·X·Y + c·Y² = n'`. As in the hyperbolic path, the `D` the caller
passes is `fD = Δ/cg²`, the *content-reduced* discriminant — that is the one the
unit group must be taken over, and passing `Δ` instead would get the 6-vs-4-vs-2
count wrong for any imprimitive form.

It reuses `%form_norm1_params(a,b,c,np,T)` unchanged, giving
`P = (aT²+bT+c)/n'`, `Q = −(2aT+b)`, `R = a·n'` with `Q²−4PR = D` and
`P·Y² + Q·Y·k + R·k² = 1` under `X = T·Y − n'·k`. With `a > 0` and `n' > 0`,
`R > 0` and `P > 0`, so `(P,Q,R)` is itself positive definite. Then:

1. **`%form_reduce_definite(P,Q,R)`** — Gauss reduction returning
   `[[Pr,Qr,Rr], U]` where `U` is the accumulated unimodular matrix with
   `(Y,k)ᵀ = U·(s,t)ᵀ`. Two generators, applied alternately until
   `|b| ≤ a ≤ c`:
   - translate by `q = −round(b/(2a))`: `(a,b,c) → (a, 2aq+b, aq²+bq+c)`,
     matrix `[[1,q],[0,1]]`;
   - swap when `c < a`: `(a,b,c) → (c,−b,a)`, matrix `[[0,−1],[1,0]]`.

   Then the boundary normalisation that makes the reduced form canonical:
   `b ≥ 0` whenever `|b| = a` or `a = c`. This is `O(log)` in the coefficient
   size — the whole point of the item.

2. **The class filter is `Pr = 1`.** A reduced positive definite form's minimum
   over nonzero integer pairs is its leading coefficient, so it represents 1
   exactly when that coefficient is 1 — and a reduced form with `Pr = 1` *is*
   the principal form. Reduction gives `|Qr| ≤ Pr = 1`, and `Qr ≡ D (mod 2)`, so
   `Qr = 0` for even `D` and `Qr = ±1` for odd `D`; the boundary normalisation
   in step 1 (`b ≥ 0` when `|b| = a`) picks `Qr = +1`. That leaves exactly
   `(1, 0, −D/4)` or `(1, 1, (1−D)/4)` — the principal form either way. So no
   separate equivalence test is needed, and none should be added: the single
   comparison `Pr = 1` is the whole of item 27's "reduce it, and if it is
   equivalent to the target form". Note this makes the boundary normalisation
   load-bearing rather than cosmetic. `Pr ≠ 1` means this root `T` belongs to
   another class of the same discriminant and contributes nothing.

3. **Representations of 1 by the reduced form**, by bounded search. Completing
   the square on the *leading* coefficient,
   `4Pr·(Pr s² + Qr s t + Rr t²) = (2Pr s + Qr t)² − D·t²`, so a representation
   of 1 satisfies `(2Pr s + Qr t)² − D·t² = 4Pr`. With `D < 0` and `Pr = 1` that
   forces `|D|·t² ≤ 4`, i.e. `t ∈ {−1,0,1}`, and `s` is then bounded likewise.
   This
   set **is** the unit group of the order: 6 for `Δ = −3`, 4 for `Δ = −4`, 2
   otherwise. It is *derived*, never hardcoded — item 27's explicit warning that
   "any per-class count must not hardcode ±1". The 6-vs-4 ratio is also why the
   hexagonal form beats the circle by exactly 3/2, and the k=11 count
   `2048 roots × 6 = 12288` is the arithmetic falling out of this step.

4. **Pull back**: `(Y,k)ᵀ = U·(s,t)ᵀ`, then `X = T·Y − n'·k`.

### What this path does *not* need

Two pieces of the hyperbolic pipeline have no analogue here, and their absence
is a claim to be tested, not an oversight:

- **No `%form_automorph`.** The definite automorph group is the finite unit
  group, which step 3 already produces. There is no PQa, no `ε` ladder, no
  `%automorph_kbound`.
- **No `%form_coset_closure` (item 9) and no negation append.** Those exist
  because the PQa scan returns *whichever* representatives its expansion
  reaches, leaving the seed set partial before the integrality gate. Step 3
  enumerates **all** representations of 1, so the seed set is complete before
  the gate and there are no cosets left to close. The negation closure is
  subsumed: `(s,t)` and `(−s,−t)` both appear in step 3's enumeration.

  The evidence is the exact counts — 12,288 and 24,576 against the known
  `6·2ᵏ` — plus 17/17 differential agreement. A missing coset would show up as
  a deficit in exactly those numbers.

## 5. Stage 3: the T-reduction ladder

Unchanged from `%solve_hyperbolic_legendre`: `gcd(fa,n') = 1` uses
`(fa,fb,fc)` directly; else `gcd(fc,n') = 1` uses the dual `(fc,fb,fa)` with
coordinates swapped back; else `%form_unimodular_sub` changes basis and the
seeds are mapped back through the substitution.

**Known gap.** None of the 17 prototype cases reached the third rung — the
prototype printed a marker there and it never fired. Positive-definiteness is
preserved by both the dual swap and any unimodular substitution, so the rung
should carry, but that is reasoning, not measurement. Implementation must
construct an input that reaches `%form_unimodular_sub` on the elliptic path and
pin it against the scan. If no such input exists for `Δ < 0`, that fact gets
recorded in the function header instead.

## 6. Stage 6: dedup and order

**Dedup must be hash-based.** The hyperbolic path's `member`-against-a-list
dedup is `O(n²)`; measured on the k=12 output it costs 4.24 s — twice the solve
— and removes nothing. Use a Maxima hashed array keyed on the point, following
the `%pqa_periods` precedent (commit `e1e7021`). Dedup is retained rather than
dropped: it is cheap insurance once hashed, and the prototype's "removed
nothing" is one measurement, not a proof that duplicates cannot arise across
`g` passes.

**Order is the scan's order**, reproduced by sorting: `x` ascending, and within
one `x` the `+√Δ_y` root before the `−√Δ_y` root — which for `c > 0` is
descending `y`. This is the contract `dio_elliptic.lisp`'s ORDER note pins.
Matching it makes the swap observationally invisible, keeps every existing
pinned test valid, and lets the differential oracle compare lists
element-by-element rather than as sets. At 0.014 s for 24,576 points the sort
is free.

Note the direction of the constraint: `dio_elliptic.lisp`'s "do not tidy this
into a sort" forbids sorting *the scan*, whose emitted order is the contract.
It does not forbid sorting a different implementation *into* that contract.

## 7. Dispatch

Following item 6's precedent with `%solve_hyperbolic_old_path`:

- the current `%solve_elliptic` body is renamed `%solve_elliptic_scan_path`,
  keeping its header, its exact bounds work from item 5, and its tests;
- `%solve_elliptic` becomes a thin dispatcher calling
  `%solve_elliptic_congruence`;
- `dio_elliptic.lisp` is untouched — still library code, still called by the
  retained scan path.

No threshold, no tuning constant, one live path. The scan becomes the
differential oracle item 27 asks it to be, which it is now fast enough to serve
as at moderate `n`.

`%solve_diophantine_full`'s elliptic branch (`diophantine_solver.mac:3190`)
consumes a plain list of `[x,y]` pairs and needs no change.

## 8. Testing

1. **Differential sweep** — `%solve_elliptic_congruence` against
   `%solve_elliptic_scan_path` over a coefficient sweep with `Δ < 0`, compared
   element-by-element. Must include: both definiteness signs, `d,e ≠ 0`,
   content `cg > 1`, square-divisible `n`, `n < 0`, `n = 0`, and a
   class-number > 1 discriminant with one soluble and one insoluble `n`.
2. **The six acceptance rows** from item 27, each pinned to its exact `6·2ᵏ`
   count, with the k=12 row also pinned as a tractability test (a generous
   wall-clock bound, in the style of item 13's "under 2 s" pin).
3. **`%form_reduce_definite` unit tests** — the reduction invariants
   (`|b| ≤ a ≤ c`, boundary sign) and `U` fidelity: `det U = 1`, and
   `(P,Q,R)` transformed by `U` equals the returned reduced form.
4. **`%form_norm1_seeds_definite` unit tests** — unit-group sizes 6/4/2 recovered
   for `Δ = −3`, `Δ = −4` and a generic `Δ`; the `Pr ≠ 1` rejection path.
5. **The third ladder rung**, per §5.

The gate is the existing whole-suite batch run:
`maxima --very-quiet -b test_diophantine_solver.mac`, read to its
`Results: <n> passed, <m> failed` line.

## 9. Out of scope

- Changing `%form_class_roots_maxroots` (§ Prototype evidence explains why).
- Any change to the hyperbolic path, including retrofitting hashed dedup there.
  That is a separate, obvious follow-up and should be filed rather than smuggled
  in.
- Compiling any of the new code to Lisp. The prototype is fast enough in the
  interpreter by two orders of magnitude; item 13's lesson is that compilation
  is the answer to a *measured* interpreter bottleneck, and there is none here.
