# Handover: Hyperbolic solver — Legendre/congruence rewrite

> **Created:** 2026-07-25
> **Status:** **IMPLEMENTED AND REVIEWED.** All 14 tasks of
> [`docs/superpowers/plans/2026-07-25-hyperbolic-legendre-impl.md`](docs/superpowers/plans/2026-07-25-hyperbolic-legendre-impl.md)
> are done: `%solve_hyperbolic` now dispatches non-square-discriminant cases to
> `%solve_hyperbolic_legendre` (`diophantine_solver.mac:1385`), which emits
> `method = "legendre_congruence"` and `automorph` + `automorph_power` in place
> of the old `"pell_lmm"` + `fundamental_unit`. Suite green at **422 passed, 0
> failed** (up from the 280/280 baseline at design time), then **432 passed, 0
> failed** after the post-merge fix wave described below. The old
> `%reduce_to_pell` → LMM → orbit-walk pipeline is retained, unreachable from
> the dispatcher, as `%solve_hyperbolic_old_path` — a differential oracle
> (`test_hyperbolic_differential`) that proves the new path drops no solution
> the old one found. See [Next steps](#next-steps) for what is deliberately
> still open.
> **Branch:** all work committed directly to `master` (repo convention — every
> prior commit did the same; there is no `main`).

---

## Post-merge fix wave (2026-07-26)

The whole-branch review found **three Critical defects that the 422-check suite
could not see**, all of them in `%solve_hyperbolic_legendre`'s stages 2–4, and
all now fixed:

1. **`%form_norm1_seeds` returned only one of each `±` pair.** `Y = B_i` is a
   continued-fraction denominator and so never negative, while the affine lift
   `x = (X+α)/sc` is not sign-symmetric, so the surviving member could fail the
   integrality gate while its negation passed. `x²−3xy−3y²+x+y = 0` reported
   *no solutions*; it has infinitely many. The seed set is now closed under
   negation before dedup.
2. **The T-reduction rungs were gated on `gcd(a,b,n')` / `gcd(b,c,n')`.** The
   correct predicate is on the **leading coefficient alone**, `gcd(a,n')` /
   `gcd(c,n')`. `2x²+xy−2y²+4 = 0` returned 2 of its 6 classes.
   `docs/alpertron-methods.md` §6.1 carried the same error and now carries a ⚠️
   correction naming it as the origin.
3. **The content `gcd(a,b,c)` was never divided out.** `−4x²−4xy+2y²−2 = 0`
   escaped the public entry point as a `%form_unimodular_sub` exhaustion error.
   The reduction is applied to the *homogenized* form, where `d,e,f` have
   already been absorbed into `n`; `gcd(a,b,c) ∤ n` is a genuine no-solution
   answer, not an error.

**Why the suite missed all three:** `test_hyperbolic_differential` compares the
two paths over a five-equation corpus, four of which have `b = 0` (hence
`T = 0`, hence `Q = 0` — the one configuration in which defect 1 is harmless),
and none of which has `gcd(a,n') > 1` or content `> 1`. The instrument was
sound; the sample was blind. The fix is `test_hyperbolic_sweep`: a deterministic
576-equation grid checked against `%brute_points`, which goes red on the pre-fix
library (162 equations losing points, 32 raising) and adds ~4 s to the suite.

Also in this wave: `%form_class_roots_pp`'s `p | 2a` branch scanned all `p^k`
residues and cost 4× per doubling of the power of 2 in the modulus (`d=4096`
≈ 15 min on `x²−2y²+d·x = 0`); it now lifts digit by digit and takes 0.06 s.

---

## What we're working on

Replacing the hyperbolic non-square solution path in Section I of
`diophantine_solver.mac` — currently `%reduce_to_pell` → LMM → orbit walk — with
Alpertron's Legendre transform + modular-quadratic class enumeration.

It started as a performance bug (`TODO.md` item 6: one equation not finishing)
and turned out to be three coupled defects, two of which affect **correctness of
the emitted output**, not just speed.

## What we found out

Full evidence, with every number computed rather than derived on paper, is in
**[`docs/hyperbolic-interesting-details.md`](docs/hyperbolic-interesting-details.md)**.
Read that first — this section is only the index.

### Defect 1 — the timeout (findings §8)
`5x² − 13xy + y² − 4x − 4y − 15` (`D = 149`) killed at 6.5 min. **Not** the Pell
machinery: `%pell_classes(149,-154480)` is 0.023 s for 12 classes. The cost is the
orbit walk carrying full-precision `U,V` through up to `m+2 = 2982` steps per
class per sign (24 walks), ~10.7 digits added per step (~31,945 digits by the
end), with `%recover_from_UV` calling `linsolve` at every step.

### Defect 2 — redundant classes from the wrong automorph (findings §3, §4)
`_pell_fundamental(D)` solves `t²−Du²=1`, but the form automorph is the
fundamental solution of `r² + b·r·s + a·c·s² = 1`, i.e. **`t²−Du²=4`** via
`r=(t−bu)/2, s=u`. The `=1` unit is a *power* of it — ×1, ×2 or ×3 depending on
`D`, **with no simple congruence test** (I initially guessed `D ≡ 1 mod 4` and
the data refuted it). Compounding this, `%hyp_recurrence` answers a non-integral
shift by **squaring** instead of first trying `(−r,−s)`.

For the `D=13` anchor the two multiply to **ε⁶** — verified exactly equal to
`Me^^6` where `Me = [[−4,3],[9,−7]]` — giving **6 classes where 1 exists**.

### Defect 3 — no backward walk (findings §7)
Orbits are bi-infinite and seeds sit mid-orbit.
`diophantine_instantiate_recurrence` is forward-only and reaches 7 of the
anchor's 11 smallest solutions. `diophantine_instantiate_closed_form` *does*
support `n<0` and reaches all 11, but needs `solve_rec` and returns radicals.
**Fixing defect 2 narrows the recurrence path to 6 of 11**, because today's
redundant seeds accidentally buy backward coverage — so this is a prerequisite,
not a follow-up.

### Also established
- **Alpertron's "two recurrences" are one recurrence and its inverse.**
  `A1·A2 = I` and `−A2⁻¹·s2 = s1 = [−1360,−540]` exactly. The earlier project
  conclusion that there is one recurrence per equation **stands**. (findings §2)
- **The §6.4 shift formula reproduces Alpertron's published output bit-for-bit**,
  including which of the four sign combinations are integral. (findings §5)
- **`%pqa(1,2,D)` reaches the `=4` unit with no new CF code** for all odd `D`;
  square a norm-`−4` hit (`t'=(t²+Du²)/2, u'=t·u`). (findings §3)
- **Maxima early-exit semantics**, measured: `go(tag)` cannot cross a loop
  boundary so it is not an escape hatch; a bare flag does not stop a loop, only
  suppresses effect (8 iterations vs 3); `while`/`unless` are `do`-clauses that do
  stop it; `catch`/`throw` is the only true non-local return and is independent of
  the `error`/`errcatch` channel; `block` locals are dynamically scoped;
  `prederror` defaults to `false`. (findings §9, `TODO.md` item 5 caveats)

### A documentation error that caused the bug
`docs/alpertron-methods.md` §8 claimed `C = −D` and concluded the form automorph
was "exactly the Pell unit" for `A=1, B=0`. **`C = −D/4`**, so `(28)` is the Pell
unit of `D/4`, not of `D`. The library was built on that mistake. It is corrected
in place and flagged as the origin rather than silently rewritten.

## Documents

| what | where |
|---|---|
| **The spec** (implement from this) | [`docs/superpowers/specs/2026-07-25-hyperbolic-legendre-congruence-design.md`](docs/superpowers/specs/2026-07-25-hyperbolic-legendre-congruence-design.md) |
| Verified findings + measurements | [`docs/hyperbolic-interesting-details.md`](docs/hyperbolic-interesting-details.md) |
| Algorithm source (corrected) | [`docs/alpertron-methods.md`](docs/alpertron-methods.md) §6.1, §6.2, §6.4, §8 |
| Worked trace of the `D=149` case | [`docs/alpertron-example-1.md`](docs/alpertron-example-1.md) |
| Deferred items, incl. item 7 | [`docs/TODO.md`](docs/TODO.md) |
| Reproduce the §10 measurements | [`verify_pell_unit_4.mac`](verify_pell_unit_4.mac), [`verify_automorph_ladder.mac`](verify_automorph_ladder.mac) — both now `load()` the library and call `%pell_unit_4`/`%form_automorph` rather than carrying private copies |
| Implementation plan | [`docs/superpowers/plans/2026-07-25-hyperbolic-legendre-impl.md`](docs/superpowers/plans/2026-07-25-hyperbolic-legendre-impl.md) |

Commits: `85beb08` (item 6 report) → `e6d33dd` (findings) → `1360c16` (spec) →
`fd3363b` (this handover, original version) → `09a7bcb`..`c6ab24b` (Tasks
1–12, the new functions and the dispatcher switch) → `b5171a2`, `91450f2`
(Task 13–14, differential oracle) → `8d09006`, `a2f2546` (this final-
verification pass: evidence scripts, `TODO.md`). `git log --oneline
1360c16..HEAD` has the full sequence.

## Decisions already made — do not re-litigate

| decision | choice |
|---|---|
| Scope | all three defects together; 3 is a prerequisite of 2 |
| Structure | new functions **alongside**; dispatcher switches; old path retained as a differential oracle |
| Degenerate cases | full Alpertron §6.1 including the unimodular `(i,m)` search |
| Seed choice | canonical orbit-minimal point, independent of CF ordering |
| Inverse recurrence | **not** emitted in output; internal `%invert_recurrence` + public `diophantine_invert_recurrence` |
| `fundamental_unit` | **replaced** by `automorph` + `automorph_power`, not kept alongside |
| Early exit | `catch`/`throw` for function-level exits, `for … unless` for scan-stopping |
| Retiring old helpers | out of scope — follow-up after the oracle is spent |

Also settled long ago and still settled: **Maxima's `cf`/`cfdisrep` were rejected
for PQa/LMM deliberately. Do not reintroduce them.** (`TODO.md` item 5)

## Next steps

Implementation is done; what remains is cleanup, not new functionality.

1. **Retire the old pipeline once the oracle is spent.** `%reduce_to_pell`,
   `%recover_from_UV`, `%same_orbit`, `%pell_solve`, `%pell_classes`,
   `%hyp_recurrence` and `%mat_all_integer` exist today only to serve
   `%solve_hyperbolic_old_path`, which exists only so
   `test_hyperbolic_differential` can keep proving the new path is a strict
   superset (plus the one pinned exception below). Once that differential
   test has run long enough that nobody expects it to catch anything new,
   delete the old path and those seven helpers together, and drop the test.
   This is deliberately **not** done as part of this pass — the plan calls it
   out of scope, and the oracle is more valuable while it is fresh.
2. **`%same_orbit`'s inline matrix inverse can become a call to
   `%invert_recurrence`** (`TODO.md` item 4) — one of the sites due for
   deletion in step 1 above, so not worth touching independently.
3. `TODO.md` items 1 (LMM extra-period stub — `%pqa_periods` now exists as a
   building block but the stub itself is untouched), 2 (perfect-square
   linear terms), 3 (single-variable equations) and 5 (file-wide idiomatic-
   Maxima audit) are all still open and unrelated to this rewrite.

### Output changes versus the pre-rewrite baseline (measured, confirmed correct)
- case 2 `x²−3y²−1`: **4 → 2** classes
- anchor `−3x²+xy+y²+2x−y+1`: **6 → 1** class
- `method`: `"pell_lmm"` → `"legendre_congruence"`
- `fundamental_unit` → `automorph` + `automorph_power` (case 1: `[3,1]` → `[3,2]`)
- cases 1, 8, 10 and C2: **unchanged**
- one **net new** solution beyond the pre-rewrite baseline: see "A genuine gain,
  not just a defect fix" below — this is the sole case where new and old
  disagree on the point set itself, rather than on how many redundant classes
  wrap it.

### Ground truth for tests (brute-force verified)
- anchor: **11** solutions in `|x| ≤ 200000`, **1** orbit, minimal seed `[1,0]`
- 149-case: **8** solutions in `|x| ≤ 300000`, **2** orbits, seeds `(9,3)`, `(34,13)`
- Recipe: scan `x`, keep where `Δ_y = (bx+e)² − 4c(ax²+dx+f)` is a perfect square,
  then `y = (−(bx+e) ± √Δ_y)/(2c)` integral. (The scratchpad scripts that produced
  these were session-local and are gone; the recipe regenerates them.)

## Two places the shipped code diverges from the original PLAN text

Both were found during implementation, both are deliberate, and both
contradict what the *implementation plan*
([`docs/superpowers/plans/2026-07-25-hyperbolic-legendre-impl.md`](docs/superpowers/plans/2026-07-25-hyperbolic-legendre-impl.md))
as originally written said to do. **Neither appears in the design spec** —
an earlier revision of this section blamed "the spec" for both; that was wrong,
and the spec is clean. Both blocks are now corrected in place in the plan and
annotated `SUPERSEDED BY IMPLEMENTATION`, so following the link above gets you
the shipped recipe rather than the broken one.

- **`%form_norm1_seeds`'s `(Y,k)` pairing, as the plan wrote it, finds ZERO
  solutions.** The plan said to read `Y = B_i, k = ±G_i` straight off a PQa
  row. That pairing is dimensionally wrong: `Q0 = 2R` divides `G_i`
  identically in some cases, and it provably finds no solutions for valid
  inputs (e.g. `a=1,b=0,c=-2,np=1,T=0,D=8`, whose true fundamental solution
  `[Y,k]=[2,3]` requires `k=(6−0)/2`, not `k=6`). The shipped code instead
  completes the square — `4R·(P·Y²+Q·Y·k+R·k²) = (2R·k+Q·Y)² − D·Y²` — and
  recovers `k = (u − Q·Y)/(2R)` from `u = ±G_i`, guarded by `integerp` so a
  non-hit is silently skipped rather than accepted as a bogus integer division.
  See the function's header comment (`diophantine_solver.mac:1106`) for the
  full derivation.
- **`%form_unimodular_sub`'s two planned test cases were mathematically
  impossible.** The rung is only solvable when the primary obstruction
  (`gcd(a,n')`) and the dual obstruction (`gcd(c,n')`) trace back to
  *different* primes — if one prime divides `a`, `b`, `c` and `n'` together, no
  change of basis clears it, and the search must exhaust loudly. The plan's
  two test inputs didn't satisfy that precondition, so they were replaced with
  verified cases: `%form_unimodular_sub(2, 6, 3, 6)` (`D=12`; `2` and `3` are
  the two different primes) and `%form_unimodular_sub(3, 15, 5, 15)`, plus a
  case that is expected to exhaust (`%form_unimodular_sub(2, 6, 2, 2)`,
  single shared prime `2`). See `test_form_unimodular_sub`
  (`test_diophantine_solver.mac:1518`).

## A genuine gain, not just a defect fix

The differential oracle (`test_hyperbolic_differential`,
`test_diophantine_solver.mac:1719`) found one real asymmetry between the two
paths, not just the expected class-count shrinkage: for the anchor
`−3x²+xy+y²+2x−y+1`, the new path finds `[37,48]`, and the old path
**provably never generates it** — verified by dumping old's raw candidate
list before `%same_orbit` dedup, at any step of any of its 6 seeds'
recurrences, and confirming `[37,48]` is absent from it. This is not a
`%same_orbit` merge bug; old's lift itself never reaches that point, and its
orbits diverge monotonically once stepped (`|trace| > 2` on both matrices),
so no later step revisits it either. Brute force confirms `[37,48]` is a
genuine solution. So this is old-path incompleteness — exactly the "old
path's forward-only reach" scenario the spec's differential-oracle design
anticipated — and the test pins it as a **known, bounded exception** (`[[37,
48]]` as the expected gain for that one corpus equation, `[]` for the other
four) rather than a wildcard that would silently accept any future gain,
real or not.

## Traps hit during design — kept as reference, now settled by the implementation

These were written as warnings to whoever implemented the spec. All of them
were heeded; each bullet now also says how to see that in the shipped code.

- **Do not assume the fundamental automorph always works.** Spec case 10 (`D=28`)
  genuinely needs the **second** automorph: its ε-level shift is `13.5` at
  `(8,3)` and `−16.5` at `(−8,−3)`, both non-integral, and `(r₁,s₁) = (127,48)`
  regenerates exactly the currently-emitted `[[127,336],[48,127]]`, shift
  `[237,90]`. The spec pinned `k=2` for this case as the ladder's regression
  guard, and it stayed the single most important assertion in the plan.
  **Settled:** `%form_automorph`'s ladder tries `(r,s)` then `(−r,−s)` before
  advancing (`diophantine_solver.mac:1211`), and `test_solve_hyperbolic_legendre`
  asserts case 10's `k=2` directly.
- **`%pell_unit_4` had a wrong even-`D` rule; it is now fixed in the spec.**
  `2×_pell_fundamental(D)` is right only for `D ≡ 2 (mod 4)`. For `D ≡ 0 (mod 4)`
  the answer is the Pell unit of **`D/4`** lifted as `[2T,U]` — `D=28` is
  `(16,3)`, not `(254,48)`. This is the *same* `D`-versus-`D/4` slip as the
  `alpertron-methods.md` §8 documentation error, in a new place: third occurrence
  in this codebase, treated as a known failure mode. What makes it dangerous
  is that the wrong rule still emits the **correct matrix and correct shift** for
  case 10 — only `automorph_power` differs (1 instead of 2). The `k=2` assertion
  is the sole thing that catches it. (findings §10) **Settled:**
  `%pell_unit_4` (`diophantine_solver.mac:980`) implements the corrected
  three-case rule, and `verify_pell_unit_4.mac` confirms zero mismatches
  across all 969 non-square `D` in `2..1000`.
- **Two different integers are called `k`.** The unit index (`ε₄ᵏ = ε₁`, bounded
  by 3, provably) and the shift-integrality ladder (`kbound`, measured ≤ 2) are
  independent — shift-`k` does **not** divide unit-`k` (12,888 counterexamples).
  Do not conflate them; the "×1, ×2 or ×3" in defect 2 above is the *first* one.
  **Settled:** the shipped code never conflates them — `%pell_unit_4`'s docstring
  calls the first "the form automorph's unit" and `%automorph_kbound`'s
  docstring calls the second the shift-integrality ladder's bound; both
  evidence scripts print both and the divisibility-violation count together.
- **Count assertions cannot distinguish correct from consistently wrong.** The
  anchor's "6 classes" passed for months while the answer was 6× redundant.
  Replace it with the property it was proxying: every seed satisfies `F=0`, no
  two seeds share an orbit, seed set is orbit-minimal. **Settled:**
  `test_diophantine_solver.mac` around line 1500 checks exactly that property
  ("anchor test orbit satisfies F=0") rather than only a class count.
- **`n` and `s` are overloaded in the source material.** The spec renames: lift
  divisor is `sc` (not `s`, which is the automorph parameter), and the unimodular
  substitution coefficients are `i,j,m,q` with `iq−jm=1` (not Alpertron's
  `i,j,m,n`, since `n` is the homogenized constant). **Settled:** both renames
  are exactly what shipped — `%legendre_homogenize` returns `[n,α,β,sc]`
  (`diophantine_solver.mac:1017`) and `%form_unimodular_sub` returns
  `[i,j,m,q,...]`.
- **Bare-symbol `assoc` keys + dynamic scoping** — the hazard in
  [`docs/bare-symbol-assoc-key-cleanup.md`](docs/bare-symbol-assoc-key-cleanup.md)
  is live, and `test_anchor_case` already carries a comment about naming a local
  `classes`. New code passes values, not bare symbols, across boundaries.

## Open questions — both answered 2026-07-25

1. **Perf budget: 30 s → 2 s.** ~100× headroom over the measured cost, still
   catches a 10× regression. Raise to 5 s if it proves flaky on a loaded machine;
   do not go back to 30 s. Spec updated.
2. **`kbound` default: 4.** Measured, not guessed — max is `k=2` over 88,040
   coefficient tuples (68,040 exhaustive + 20,000 random), zero exhaustions at
   `kmax=400`. 4 is a 2× margin; the loud error stays because the bound is
   empirical. See findings §10.

**Measuring it turned up a defect in the spec** — see the third trap below.

## Outside this repo

`~/src/maxima/skills/maxima/SKILL.md` gained a **Program flow (blocks, loops,
early exit)** section documenting the five Maxima traps above, with the
[manual link](https://maxima.sourceforge.io/docs/manual/Program-Flow.html) and
every snippet verified against Maxima 5.49. Its frontmatter `description` was
extended to trigger on writing/debugging Maxima code, not only symbolic math.
**That directory is not a git repository**, so the edit is saved but unversioned.
