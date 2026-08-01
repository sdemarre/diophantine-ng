# `lreduce(gcd, …)` folds with the wrong function

**Status: not filed as a TODO item.** Recorded here while fixing item 2, to be
triaged later — see "What to decide" at the end. Nothing in the library is
currently wrong because of it; the one live instance was found and fixed.

## The one-line version

`gcd` is a Maxima **function** and an **option variable** at the same time, and
the option variable is bound by default. So a bare `gcd` in *value* position
does not mean the function — it evaluates to `spmod`, the name of the gcd
algorithm. Passing it to any higher-order function folds with the wrong thing.

```maxima
lreduce(gcd,  [32,-16,4])   =>  spmod(spmod(32,-16),4)      /* WRONG */
lreduce('gcd, [32,-16,4])   =>  4                           /* right  */
```

## Why it is silent

Three things have to line up, and they all do:

1. **`gcd` in call position is fine.** `gcd(32,-16)` returns `16`. Maxima
   resolves the function slot separately from the value slot, so ordinary calls
   are unaffected and the name looks entirely healthy.
2. **`spmod` is not a defined function.** Applying it does not raise — it
   simplifies to a noun, `spmod(32,-16)`, and the noun propagates.
3. **Nothing type-checks the result.** The fold returns an expression where an
   integer was expected. `integerp` of it is `false`, but nobody asked.

So the failure surfaces **far from its cause**. In item 2 the bad content
flowed out of `%factored_split` into `_all_divisors`, and the first visible
symptom was

```
Unable to evaluate predicate 1 <= 304/(abs(spmod(spmod(32,-16),4)) * abs(spmod(spmod(32,16),-12)))
#0: _all_divisors(n=…)
```

— an error in a function that is entirely correct, naming a variable it was
handed, with the actual mistake two call frames away and in a different concept.

## Measured (Maxima 5.49, SBCL)

| expression | result |
|---|---|
| `ev(gcd)` | `spmod` |
| `gcd(32,-16)` — call position | `16` |
| `lreduce(gcd, [32,-16,4])` | `spmod(spmod(32,-16),4)` |
| `lreduce('gcd, [32,-16,4])` | `4` |
| `map(gcd, [4,6], [6,9])` | `[spmod(4,6), spmod(6,9)]` |
| `map('gcd, [4,6], [6,9])` | `[2, 3]` |
| `apply(gcd, [12,18])` | `spmod(12,18)` |
| `apply('gcd, [12,18])` | `6` |
| `spmod(32,-16)` | `spmod(32,-16)` — undefined, stays a noun |
| `integerp(lreduce(gcd,[32,-16,4]))` | `false` |

The manual states it plainly under `? gcd`: *"The flag `gcd` determines which
algorithm is employed… The `gcd` flag, default: `spmod`."* Legal values are
`ez`, `subres`, `red`, `spmod` and `false`. **Note the `false` case makes this
worse**: with `gcd : false` a bare fold would build `false(false(32,-16),4)`.

## Where it bit

`%factored_split` (`diophantine_solver.mac`), added for TODO item 2, computing
each linear form's content:

```maxima
g1 : abs(lreduce(gcd, L1)),      /* WRONG — folds with spmod */
g1 : abs(lreduce('gcd, L1)),     /* fixed */
```

Caught immediately, because item 2's tests were written first and every finite
case returned `[]`. Had the content only been used somewhere forgiving, this
could have sat in the codebase indefinitely.

## Blast radius in this repo: audited, currently clean

The hazard is **only** for a bare name in value position — argument to
`lreduce` / `rreduce` / `map` / `apply` / `every` / `some` / `sublist` /
`sort` / `maplist`. Every such site in `diophantine_solver.mac` and
`test_diophantine_solver.mac` was enumerated and each name checked for
boundness:

| name passed bare | bound? |
|---|---|
| `lhs`, `rhs`, `first`, `second`, `min`, `max`, `abs`, `listp`, `integerp` | unbound — safe |
| `gcd` | **bound → `spmod`** — the two sites in `%factored_split`, both now quoted |

So there is no second live instance today. That is a statement about the
current file, not a guarantee about the next edit.

## How to detect it

The test is one line, and it is worth running against any name before passing
it bare to a higher-order function:

```maxima
if ev(nm) = nm then "unbound — safe as a bare argument"
               else "BOUND — must be quoted"
```

`algebraic` also came back bound (`false`) in the same sweep, but it is an
option variable only — not a function — so it is not a hazard of this shape.
The dangerous set is precisely **names that are a function and a bound variable
at once**, and no enumeration of that set for the whole of Maxima was
attempted.

## Relation to existing items

This is the same *class* as **item 18** (bare data symbols: the tag vocabulary
and `assoc` keys used unquoted), and the same root cause as **items 16 and 17**
— a bare symbol meaning whatever the environment last bound it to. The
difference, and the reason it is written up separately rather than folded into
item 18:

- Items 16/17/18 are about symbols the **caller** might bind — the user's
  variable names, the library's own tag vocabulary. The defence is quoting, and
  the hazard is dynamic scope.
- This one is about a name **Maxima itself** binds, in a fresh session, with no
  caller involved at all. Quoting is the same defence, but the audit is a
  different sweep: it looks at higher-order argument positions rather than at
  `assoc` keys, and it has to consult the manual for each name.

**Item 5** (file-wide non-idiomatic Maxima audit) is the other neighbour: its
whole premise is replacing hand-rolled loops with Maxima primitives, which
means *introducing* more primitive names — several in exactly the higher-order
positions where this bites. Its `_all_divisors` row, for instance, proposes
`listify(divisors(n))`.

## What to decide later

1. Whether this deserves its own TODO item, a paragraph inside item 18, or
   nothing at all beyond this note. It currently causes no wrong answer.
2. Whether item 5's audit should carry an explicit "check boundness before
   passing a primitive bare" step, given that item 5 will add primitive names
   to the file.
3. Whether it is worth enumerating, once, which Maxima names are both a
   function and a bound variable — a fixed list would make the check mechanical
   instead of per-name. Not attempted here.
