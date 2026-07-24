# Design: sub-linear modular square root (`%sqrt_mod` replacement)

Status: design only — not yet implemented. Tracked in [`TODO.md`](TODO.md) item 1.

## Motivation

`%sqrt_mod(a, n)` (`diophantine_solver.mac:753`) currently finds every square
root of `a` modulo `n` by scanning all `n` residues — **O(n)**. The LMM
representative search (`diophantine_solver.mac:855`) calls it with `n` as large
as `|M|` (a function of the equation's coefficients), so large-coefficient
hyperbolic inputs (`|M| ~ 10⁶`+) cost seconds. This note specifies a replacement
whose cost is governed by the *factorization* of `n` rather than its magnitude.

## Contract to preserve (drop-in replacement)

The new implementation MUST match the current observable behavior exactly:

- **Signature:** `%sqrt_mod(a, n)` → list of all `z` with `0 ≤ z < n` and
  `z² ≡ a (mod n)`.
- **Order:** ascending. (Consumers and tests may depend on it; the current scan
  emits ascending, so `sort` the final result.)
- **`n ≤ 1`:** return `[0]` (matches current code).
- **General `a`:** reduce `a := mod(a, n)` first. Handle `a = 0` and
  `gcd(a, n) ≠ 1` — these occur in practice (called as `%sqrt_mod(D, mm)` where
  `D` is the discriminant and `gcd(D, mm)` need not be 1).
- **No roots:** return `[]`.

The reference scan is the oracle: property-test the replacement against it for
all `n` up to a few thousand and all `a` (see Testing).

## Structure

```
%sqrt_mod(a, n):
    reduce a mod n; handle n <= 1
    factor n = ∏ pᵢ^eᵢ                         (Maxima ifactors)
    for each prime power pᵢ^eᵢ:
        Rᵢ := all roots of z² ≡ a (mod pᵢ^eᵢ)   (§1 odd p, §2 p=2)
        if Rᵢ = [] : return []                  (no root at one factor ⇒ none)
    combine the Rᵢ across factors by CRT         (§3)
    return sort(result)
```

Maxima provides integer factorization via `ifactors(n)` →
`[[p1,e1], [p2,e2], ...]` (load with `load("ifactor")$` if not autoloaded).
For the coefficient magnitudes in scope (`|M|` up to ~10⁶–10⁸) this factorization
is cheap.

## §1. Roots modulo an odd prime power `p^e`

Let `v = v_p(a)` be the p-adic valuation of `a` (with `v = e` used to mean
"`a ≡ 0 mod p^e`", i.e. `v ≥ e`).

### 1a. `p ∤ a` (`v = 0`) — the simple-root case

1. **Tonelli–Shanks** finds one root `r₀` of `z² ≡ a (mod p)`, or reports that
   `a` is a non-residue (⇒ no roots, return `[]`).
2. **Hensel lift** `r₀` from mod `p` to mod `p^e` (unique, since `f'(z) = 2z ≢ 0`).
3. The two roots mod `p^e` are `r` and `p^e − r`.

**Tonelli–Shanks** (one root mod odd prime `p`, assuming `a` is a QR, `a ≢ 0`):

```
tonelli(a, p):
    a := mod(a, p)
    if %legendre(a, p) = -1 : return false        # non-residue ⇒ caller returns []
    if mod(p, 4) = 3 : return power_mod(a, (p+1)/4, p)   # fast path (p ≡ 3 mod 4)

    # write p-1 = q · 2^s, q odd
    q := p - 1;  s := 0
    while even(q) : q := q/2;  s := s + 1

    z := 2                                          # find a quadratic non-residue z
    while %legendre(z, p) # -1 : z := z + 1

    m := s
    c := power_mod(z, q, p)
    t := power_mod(a, q, p)
    r := power_mod(a, (q + 1)/2, p)
    while t # 1 :
        # least i in (0, m) with t^(2^i) ≡ 1
        i := 0;  t2 := t
        while t2 # 1 : t2 := mod(t2*t2, p);  i := i + 1
        b := power_mod(c, 2^(m - i - 1), p)
        m := i
        c := mod(b*b, p)
        t := mod(t*c, p)
        r := mod(r*b, p)
    return r
```

`power_mod(base, exp, mod)` is Maxima's built-in modular exponentiation.
`%legendre` already exists in this file. Expected cost O(log²p) multiplications;
the `p ≡ 3 (mod 4)` fast path covers the common case in one exponentiation.

**Hensel lift** (odd `p`, simple root; lift a root `x` of `z² ≡ a (mod p^k)` to
mod `p^{k+1}`):

```
lift_step(x, a, p, k):
    pk1 := p^(k+1)
    inv := inv_mod(mod(2*x, pk1), pk1)              # 2x is a unit since p∤a
    return mod(x - (x*x - a)*inv, pk1)
```

Iterate `k = 1 … e-1`. `inv_mod` is `power_mod(·, totient-1)` or the extended
GCD helper `%extended_gcd` already in this file.

### 1b. `p | a` (`v ≥ 1`) — valuation reduction

- **`v ≥ e`** (`a ≡ 0 mod p^e`): `z² ≡ 0 (mod p^e)` ⇔ `z ≡ 0 (mod p^⌈e/2⌉)`.
  Roots are `{ t · p^⌈e/2⌉ : 0 ≤ t < p^⌊e/2⌋ }` — there are `p^⌊e/2⌋` of them.
- **`v` odd** (and `v < e`): no roots (a square has even valuation) ⇒ `[]`.
- **`v` even, `0 < v < e`:** write `a = p^v · a'` with `p ∤ a'`, and `z = p^{v/2}·w`.
  Then `w² ≡ a' (mod p^{e−v})` with `p ∤ a'` — solve by §1a to get roots `w`
  mod `p^{e−v}`. Each such `w` yields the roots
  `{ p^{v/2}·w + s · p^{e − v/2} : 0 ≤ s < p^{v/2} }` mod `p^e`.

## §2. Roots modulo `2^e` (the fiddly case)

`2` is not covered by §1 because `f'(z) = 2z ≡ 0 (mod 2)` — roots are not simple,
so Hensel's unique-lift does not apply and root *counts* differ.

For **odd `a`** (`v = 0`):

- `e = 1`: `z² ≡ a (mod 2)` ⇒ `z ≡ 1`. One root: `{1}`.
- `e = 2`: solvable iff `a ≡ 1 (mod 4)`; roots `{1, 3}`.
- `e ≥ 3`: solvable **iff `a ≡ 1 (mod 8)`**, and then there are exactly **four**
  roots. Find one root `r` (lift from mod 8 by the 2-adic recurrence below); the
  four roots are `{ r, −r, r + 2^{e−1}, −r + 2^{e−1} } (mod 2^e)`.

  Lifting recurrence to build a root mod `2^e` from a root mod `2^3` (`r₃ = 1`):
  for `k = 3 … e−1`, keep `r` a root mod `2^k` and correct the next bit —
  `if mod(r*r − a, 2^{k+1}) ≠ 0 then r := r + 2^{k−1}`. (Validate this bit-by-bit
  construction against the reference scan; the 2-adic case is where off-by-one
  errors hide.)

For **even `a`** (`v ≥ 1`): apply the same valuation reduction as §1b with
`p = 2` (`v ≥ e` ⇒ multiples of `2^⌈e/2⌉`; `v` odd ⇒ none; `v` even ⇒ reduce to
odd `a'` mod `2^{e−v}` and fan back out).

## §3. CRT recombination

The factors `pᵢ^eᵢ` are pairwise coprime, so a root mod `n` is exactly one choice
of root at each factor, stitched together:

```
result := [0] with modulus 1
for each factor pᵢ^eᵢ with root set Rᵢ:
    result := [ crt2(x, mod_so_far, r, pᵢ^eᵢ)
                for x in result, for r in Rᵢ ]
    mod_so_far := mod_so_far * pᵢ^eᵢ
```

`crt2(x, m, y, k)` returns the unique `z (mod m·k)` with `z ≡ x (mod m)` and
`z ≡ y (mod k)`, via `%extended_gcd(m, k)` (guaranteed coprime here). The result
size multiplies out to `∏ |Rᵢ|` roots — e.g. `2^(#distinct odd primes)` in the
generic `p ∤ a` case.

## Complexity

Factor `n` (the dominant term for the sizes in scope), then per prime power a
Tonelli–Shanks (O(log²p)) plus `O(e)` Hensel steps, then a CRT product whose
size is the number of roots (small). Overall governed by `ifactors(n)` instead of
`n` — for `n ~ 10⁶` this turns a ~10 s scan into milliseconds.

## Testing

1. **Oracle equivalence:** for every `n` in `2 … ~3000` and every `a` in
   `0 … n−1`, assert `%sqrt_mod(a, n)` equals the reference residue scan
   (same set, same ascending order). Keep the old scan as a private
   `%sqrt_mod_scan` reference in the test file for this.
2. **Prime-power edges:** odd `p^e` with `p ∤ a`, with `p | a` at each valuation
   parity, and `a ≡ 0`.
3. **2-adic edges:** `2^e` for `e = 1 … 8`, odd `a` covering `a ≡ 1,3,5,7 (mod 8)`
   (only `≡1` solvable for `e ≥ 3`), plus even `a` at each valuation.
4. **Large modulus (the point):** a highly composite `n ~ 10⁶`–`10⁸`; assert
   correctness and confirm it returns fast where the scan would not.
5. **Regression:** the existing hyperbolic suite (currently 258 passing) stays
   green — `%sqrt_mod` is an internal drop-in, so no public output changes.

## Integration

Keep the name and contract; replace the body. The call site
(`diophantine_solver.mac:855`, `for z in %sqrt_mod(D, mm)`) is unaffected. Adding
`ifactors`/`power_mod` usage may require `load("ifactor")$` near the top of the
file (alongside the existing `load("solve_rec")$`). Once landed, remove the O(n)
scan and this file's TODO reference.
