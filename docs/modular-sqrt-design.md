# Sub-linear modular square root (`%sqrt_mod`)

Status: **implemented**. This note records what shipped and why, replacing the
earlier design sketch (Tonelli–Shanks + Hensel + CRT), most of which turned out
to be unnecessary.

## The problem, measured

`%sqrt_mod(a, n)` used to find every square root of `a` mod `n` by scanning all
`n` residues — O(n). Two things about the real call site, both worse than the
original TODO entry assumed:

**The modulus is far larger than the equation's coefficients.** The LMM
representative search calls `%sqrt_mod(D, mm)` where `D = b²−4ac` and `mm`
divides the *transformed* right-hand side. Solving `x²−13y² = 15120` reaches
`mm = 12579840` — **832×** the visible coefficient. So "large-coefficient
inputs" is misleading: modest-looking equations were already in the slow regime.

| equation | old | `%sqrt_mod` calls | max modulus |
|---|---|---|---|
| `x²−13y² = 15120` | 41 s | 12 | 12,579,840 |
| `x²−2y² = 100800` | 44 s | 28 | 12,902,400 |
| `x²−61y² = 3628800` | did not finish (>9 min) | — | — |

The scan accounted for ~97% of solve time (18.63M residues × 2.13 µs = 39.7 s of
the 40.9 s measured).

**`a` is never a unit.** The original plan was to delegate to `zn_nth_root` when
`gcd(a, n) = 1` — "the common case, and the one that is slow" — and keep a
fallback otherwise. That is backwards. At the real call site `gcd(D, mm) > 1` in
**every** call (12 of 12, and 28 of 28 above); for `x²−13y²` the gcd is 52, the
*entire* discriminant. This is structural, not luck: `D` and the transformed RHS
are built from the same coefficients, so the RHS inherits `D`'s primes. A
gcd-based hybrid would have taken the slow fallback 100% of the time.

## What shipped

Solve per prime power, recombine by CRT — cost governed by the factorization of
`n` rather than its magnitude:

```
%sqrt_mod(a, n):
    n <= 1                    -> [0]
    factor n = ∏ pᵢ^eᵢ         (ifactors)
    Rᵢ := %sqrt_mod_pp(a, pᵢ, eᵢ)
    any Rᵢ empty              -> []          (no root at one factor ⇒ none)
    CRT-combine the Rᵢ         (%crt_pair)
    sort
```

The key simplification is in `%sqrt_mod_pp`: **reduce to the unit case first,
then delegate to `zn_nth_root`.** With `v = v_p(a)`:

- `a ≡ 0 (mod p^e)`: roots are the multiples of `p^⌈e/2⌉`.
- `v` odd: no roots (a square has even valuation).
- `v` even, `v < e`: write `a = p^v·a'`, `z = p^{v/2}·w`. Then `w² ≡ a'
  (mod p^{e−v})` with `a'` a **unit**, which is exactly `zn_nth_root`'s
  contract. Each `w` fans back out to `p^{v/2}` roots spaced `p^{e−v/2}` apart.

Because the reduced residue is always a unit, `zn_nth_root` is always called
in-contract. That removes the entire Tonelli–Shanks implementation, the Hensel
lift, **and** all of the 2-adic bit-lifting the old sketch needed: an odd `a` is
a unit mod `2^e`, so `zn_nth_root` handles it directly, returning all four roots
when `e ≥ 3` and `a ≡ 1 (mod 8)`. Verified against the reference scan for every
`a` and every `n ≤ 400`, including all powers of 2 in range.

## Why `zn_nth_root` cannot be called directly

It is only valid for units. Cross-checked against a brute-force scan for every
`a < n`, `n ≤ 400`: it agreed in all 48677 cases with `gcd(a,n) = 1`, and
disagreed in 661 of 7868 cases with `gcd(a,n) > 1` — dropping roots silently
(`zn_nth_root(4,2,12) = [4,8]` where the root set is `[2,4,8,10]`) and returning
`false` in 153 of them (`a=4, n=8` → `false`, roots are `[2,6]`).

This is by design, not a Maxima bug: `zn-nrt` (`src/numth.lisp:875`) answers
"r-th roots within the group structure" via Shanks' Theorems 49/50, a strictly
narrower question than "all `z` with `z² ≡ a (mod n)`". Do not report upstream —
just don't call it outside its contract.

`~/src/diophantine-old` (`dio_lisp_helpers.lisp:160`) makes this call unguarded
and has both failure modes live: it guards with `(when qroots ...)`, so a
`false` silently drops whole solution classes, and it special-cases only the
`[0]` symptom rather than the general non-unit case.

## Result

`x²−13y² = 15120`: **41 s → 0.039 s**. `x²−2y² = 100800`: **44 s → 0.032 s**.
`x²−61y² = 3628800`, which did not finish before, solves in 0.33 s. Output is
byte-identical to the old implementation on every equation both can solve.

## Tests

`test_sqrt_mod()` in `test_diophantine_solver.mac`. The old O(n) scan is kept
there as `%sqrt_mod_scan`, the reference oracle:

- exhaustive equivalence against the scan for every `a`, `n = 2..120`;
- contract edges (`n ≤ 1`, non-residue, `a` reduced mod `n`);
- odd prime powers at each valuation parity, and `a ≡ 0`;
- 2-adic cases: `e = 1..5`, `a ≡ 1 (mod 8)` vs not, even `a`;
- non-unit composites (`4 mod 12`, `0 mod 12`) — the case the call site actually
  hits;
- `n = 12579840`, the largest modulus a real solve reaches: soundness (every
  root satisfies the congruence), completeness (a root known by construction is
  present), and a 2 s budget. This is the test that drove the change — it failed
  at 27.2 s before.

## Note for the item 5/6 refactors

Two Maxima facts found here, both contradicting `TODO.md` item 6's table:

- `igcdex` is **not** builtin — it needs `load("gcdex")`. The no-load builtin is
  `gcdex(a, b)`, which returns the same `[u, v, g]`. `%crt_pair` uses `gcdex`.
- `return` inside a `for` inside a `block` exits only the **loop**, not the
  block. `%sqrt_mod` uses a `dead` flag for its early exit because of this. Any
  conversion that introduces early exits must account for it.
