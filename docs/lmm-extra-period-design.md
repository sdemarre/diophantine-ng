# Design: LMM extra-period branch (`%pell_classes`)

Status: design only — not yet implemented. Tracked in [`TODO.md`](TODO.md) item 2.

## Motivation

`%pell_classes(D, N)` (`diophantine_solver.mac:827`) implements the
Lagrange–Matthews–Mollin procedure of
[`pell-algorithms-jetir2202033.md`](pell-algorithms-jetir2202033.md) §7 to emit
one primitive representative per solution class of `x² − D·y² = N`. Step 4 of
that procedure has three sub-cases; the code implements the first two and leaves
the third as a stub:

```
diophantine_solver.mac:874-884
  else (                              /* convergent has norm −m */
    neg : %pell_neg_unit(D),
    if neg # false then ( ... compose with the negative unit ... )
    /* TODO extra-period branch */    <-- unimplemented
  )
```

**When it bites:** a residue class `z` whose first-period PQa convergent at
`|Q_i| = 1` gives `r² − D·s² = −m` (norm `−m`, not `+m`), **and** `D` has no
negative Pell unit (`x² − D·y² = −1` is unsolvable, i.e. the period of `√D` is
even). Today that class representative is **silently dropped**, so the emitted
class list — and therefore the solution set — is incomplete for such inputs. It
is not reached by the tested spec cases, but nothing proves it unreachable in
general.

## The fix (doc §7, step 4, third bullet)

> If `t² − D·u² = −1` has **no** solution: run PQa for **one more period**, then
> take `r = G_{i−1}`, `s = B_{i−1}` at the next `Q_i = 1` and add `x = f·r`,
> `y = f·s`.

The norm at the period-marker convergent alternates sign with the parity of the
period length. When the negative unit is absent (even period), the `+m`
representative for this class appears at the corresponding marker **one period
later**. Continuing the PQa expansion a second period and taking the convergent
before the next `Q_i = 1` yields `r² − D·s² = +m`, giving the missing seed.

## Implementation sketch

The blocker is that `%pqa(P0, Q0, D)` (`diophantine_solver.mac:770`) is
**self-terminating on the first state repeat** — it returns exactly one period.
The extra-period branch needs a second period of rows.

Two options:

1. **Two-period variant.** Add `%pqa_periods(P0, Q0, D, nper)` (or a
   `%pqa` keyword) that continues the `(P, Q)` recurrence until the starting
   state has repeated `nper` times, returning rows across `nper` periods. The
   representative search then scans into the second period for the next index
   `i'` with `Q_{i'} = 1` (note: `+1` specifically — that marker carries norm
   `+m`), and takes `r = G_{i'−1}`, `s = B_{i'−1}`.

2. **Continue-from-state.** Expose the PQa state `(P, Q, G_{-1}, G_{-2}, B_{-1},
   B_{-2}, i)` so the search can resume the recurrence past the first period
   without recomputing. More surgical but more coupling.

Option 1 is cleaner and localizes the change. In `%pell_classes`, replace the
stub with:

```
/* neg = false: the +m representative is one period out. */
rows2 := %pqa_periods(z, mm, D, 2)
find least i' > i with rows2[i'][4] = 1        /* Q_{i'} = +1 */
r := rows2[i'-1][5];  s := rows2[i'-1][6]       /* G, B */
if r^2 - D*s^2 = m then
    seeds := seed [f*r, f*s] + sign siblings    /* as in the other arms */
```

Keep the existing sign-sibling emission and the downstream `%same_class` dedup
unchanged — the extra-period seed flows through them identically.

## Correctness / termination

- The LMM theorem guarantees the `+m` marker exists within two periods when it
  exists at all, so the second-period scan terminates and succeeds.
- If no `Q = +1` marker with norm `+m` is found across both periods, the class
  is genuinely empty for this `(f, z)` — return nothing (not an error).

## Testing

The oracle is **brute force**: enumerate all `(x, y)` with `|x|, |y| ≤ B`
satisfying `x² − D·y² = N`, group them into classes by walking the fundamental
Pell unit forward/backward, and count distinct classes. Assert the solver's
class count and representatives match.

Construct a triggering case deliberately:

- Pick `D` with an **even** period for `√D` so `x² − D·y² = −1` is unsolvable
  (e.g. `D = 3`, period 2). `%pell_neg_unit(D)` returns `false`.
- Search small `N` for one where some residue class `z` produces a first-period
  marker of norm `−m` (instrument `%pqa` output, or scan `N` and compare the
  current solver's class count against the brute-force oracle — the first `N`
  where they disagree is a witness).

Add that `N` as a regression test (assert full class list vs. oracle), plus keep
the existing hyperbolic suite green — this branch only *adds* previously-missing
seeds, so no currently-passing case changes.

## Integration

Touches `%pell_classes` (the stub) and adds `%pqa_periods` (or the resume hook)
next to `%pqa`. No public API change: `%pell_solve` / `solve_diophantine` consume
the class list unchanged. Once landed, remove the TODO comment at
`diophantine_solver.mac:883` and this file's TODO reference.
