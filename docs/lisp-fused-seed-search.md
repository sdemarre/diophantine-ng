# Design: Lisp seed search with the PQa walk fused in

Status: **prototyped 2026-08-08, and the fused version landed the same day**
as `dio_hyperbolic_seed_search.lisp`, loaded unconditionally by
`%dio_load_sibling`. Tracked in [`TODO.md`](TODO.md) **item 37**, now
RESOLVED. The narrower standalone `%pqa` prototype below did **not** land —
see "What decided fused over standalone" — and both prototypes are kept in
this document because the standalone one is the record of why the boundary
was drawn where it is.

**In-tree measured numbers, `x²−1621y²−39729690000` (Maxima 5.49/SBCL):**
12.74 s interpreted before this work → 0.768 s with the landed Lisp and no
`compile_diophantine_core()` → 0.500 s with it. `x²−1621y²−900900` tracks it:
1.76 s → 0.099 s compiled. Full suite: **911 passed, 0 failed, 46.6 s** —
see `docs/TODO.md` item 37 for the ladder and the mutation-testing evidence
that the differential oracle (`test_seed_search_differential`,
`%form_norm1_seeds_oracle`) actually catches the prototype's known bug
(1406 of 2157 harvested tuples disagree when it is reproduced).

### What decided fused over standalone

"What the prototypes still lack" below was written against both prototypes
before either landed; once `%pqa_periods` alone was measured to buy only
2.70 s → 1.50 s in situ — because `%form_norm1_seeds` then owns 83% of the
solve — landing the narrower option stopped being on the table.
`%pqa_periods` itself stayed in Maxima: `%pell_classes` still calls it and
indexes into the materialised rows, and the suite carries nine assertions on
it directly, so there was no dead code to delete.

## Motivation

After `compile_diophantine_core()` (TODO item 36) the hyperbolic path is 4.8×
faster and the remaining cost is still almost entirely one loop. The question
this document answers is how much further hand-written Lisp goes, and — the
part that turned out to matter — **where to draw the boundary**.

### The measured ladder, `x²−1621y²−39729690000`

| build | time | vs interpreted |
|---|---|---|
| interpreted | 12.9 s | 1× |
| `compile_diophantine_core()` (landed, item 36) | 2.70 s | 4.8× |
| + hand-Lisp `%pqa_periods` | 1.50 s | 8.6× |
| + **fused Lisp seed search** | **0.654 s** | **19.7×** |
| fused Lisp, *without* `compile()` | 0.978 s | 13.2× |

`x²−1621y²−900900` tracks it: 1.76 s → 0.093 s, also 19×.

## Why `%pqa` alone is the wrong boundary

Translating the PQa walk is spectacular **in isolation** — 400 reps of
`%pqa_periods(-261798478, 19864845000, 6484, 2)`, 174 rows per call:

| implementation | ms/call |
|---|---|
| interpreted Maxima | 2.9301 |
| Maxima `compile()` | 0.4525 |
| hand-written Lisp | **0.0250** |

117× over interpreted, 18× over Maxima-compiled, byte-identical output. **In
situ it buys only 2.70 s → 1.50 s.** Profiling the Lisp-`%pqa` build shows why:

```
%form_norm1_seeds          4.923 s     1200 calls     <- 83% of the solve
%solve_hyperbolic_legendre 0.260 s        1
%canonical_seed            0.172 s     5040
%pqa_periods               0.118 s     2400          <- was 6.25 s
```

`%pqa_periods` collapses by 53× and the caller inherits the whole cost. You
would translate the hard part and stop one function short of the payoff.

**The extra 2.3× comes from deleting the interface, not from the language.**
`%pqa_periods` builds 415,616 rows as Maxima lists; `%form_norm1_seeds` walks
them once and keeps 2,544. If both sides are Lisp there is no reason to
materialise a row at all — generate, test, discard. That is the entire
difference between the 1.50 s and 0.654 s rows above.

## What the fused function does

`%form_norm1_seeds(a, b, c, n', T, D)` computes
`P=(aT²+bT+c)/n'`, `Q=−(2aT+b)`, `R=a·n'` (`%form_norm1_params`), then for each
of two expansions runs a 2-period PQa walk and tests every convergent:

```
for expansion in [[Q, 2R], [−Q, −2R]]:
    for row in pqa_periods(expansion, D, nper=2):
        for u in [+G, −G]:
            k = (u − Q·Y)/(2R)                  # Y = B
            if integral and P·Y² + Q·Y·k + R·k² = 1:
                emit [T·Y − n'·k, Y]
close under negation, then dedupe preserving first-seen order
```

The fused Lisp inlines the walk into that loop, so `G` and `B` — which reach 90
digits — are consumed as they are produced.

## Contract details that must be preserved

Every one of these is load-bearing; the prototype got the second one wrong.

1. **Two expansions, `[Q, 2R]` and `[−Q, −2R]`.**
2. **Only the walk's STARTING POINT is negated.** `P`, `Q`, `R` in the seed test
   stay the original `%form_norm1_params` values in *both* expansions. This is
   the bug the prototype's `norm1-seeds-walk` signature exists to prevent — see
   below.
3. **Both signs of `u = ±G`** are tested at every row. `%form_norm1_seeds`'
   header calls this the SIGN CLOSURE and `%form_coset_closure`'s header carries
   the measurement of what removing it costs.
4. **Negation closure then dedup, order preserved.** `out` is appended with its
   own negation and deduped first-seen-wins. Order is contract: it reaches
   `%solve_hyperbolic_legendre`'s canonicalise-and-dedup, and TODO item 28
   measured that this dedup removes ~half the points.
5. **Period detection is `seen[P,Q]`, and `target = nper × period_index`** —
   the first repeat index, not the period length. The preperiod is included.
6. **`%pqa_a`'s asymmetric floor**: `floor((P+a0)/Q)` for `Q > 0`, but
   `floor((P+a0+1)/Q)` for `Q < 0`. Lisp's two-argument `floor` already floors
   toward negative infinity for negative divisors, so this transcribes directly.

## The prototype bug, because it is the failure mode to design against

The first fused version negated `Q` and `R` for the second expansion — walk
start *and* test parameters together. It returned **2 seeds where the truth is
4**.

Not an error, not a crash: fewer solutions, correct shape, plausible values,
and the first element identical. That is the TODO item 9/10/20 signature — a
silently incomplete answer on a public API. It was caught only by diffing
against the Maxima implementation, and it would have survived any amount of
eyeballing.

**Consequence for landing:** the gate must be a differential oracle over many
`(a, b, c, n', T, D)` tuples, not pinned expectations. `dio_oracle.lisp`'s
header already states the rule that applies — an oracle sharing an
implementation with the thing it checks has stopped being an oracle — and here
the natural oracle is free: **retire the Maxima `%form_norm1_seeds` into the
suite rather than deleting it.** The project already does this (TODO item 25
keeps pre-item-11 and pre-item-26 implementations as oracles), and it converts
"two implementations to keep alive" from pure cost into test coverage.

## A footgun found on the way

**Redefining a function after `compile()` breaks it silently.** Swapping
`%pqa_periods` for a Lisp version *after* calling `compile_diophantine_core()`
made the solve return a wrong answer in 0.02 s. Do the swap in the source, or
before compiling — never after. This matters to anyone combining item 36 with
this work, which is everyone who lands it.

## What the prototypes still lack

Written against the prototypes above, before either landed. All four gaps are
closed in `dio_hyperbolic_seed_search.lisp` as shipped — kept here as the
record of what "landable" required, not as an open list:

- **`%pqa_periods`' argument validation is folded away**: `D > 0` non-square,
  `Q0 ≠ 0`, `P0² ≡ D (mod Q0)`, `nper ≥ 1`. These are loud errors today and
  must stay loud — they catch a caller reaching the function with a state the
  T-reduction ladder should have prevented. *Landed:* three of the four are
  implied by `%form_norm1_seeds`' own checks below (see the file's header
  comment for the implication chain) and need no separate re-check; `D`
  positive non-square is independent and is checked, deliberately last, so an
  earlier-tripped invariant keeps the more actionable diagnostic.
- Error messages are coarser than the Maxima ones, which name the offending
  value and say which invariant broke. *Landed:* full diagnostic text,
  matching the Maxima error style down to the Unicode operators (`a·n'`,
  `Q²−4PR`, `aT²+bT+c`, em dash).
- `%form_norm1_seeds`' own three checks (`R ≠ 0`, `P` integral, `Q²−4PR = D`)
  are present but with less informative text. *Landed:* same fix as above.
- No decision recorded on whether the Maxima versions stay as oracles or go.
  *Landed:* `%form_norm1_seeds` retired into the suite as
  `%form_norm1_seeds_oracle`, per item 25's precedent; `%pqa_periods` stayed
  in the library outright, since `%pell_classes` still calls it.

## The prototypes

Measured as given here; both pass the full suite. Reproduce by loading either
alongside the library and delegating the Maxima function's body to it.

### Fused seed search

```lisp
;;; PROTOTYPE ONLY -- "how far does hand-written Lisp actually go?"
;;; Fuses %form_norm1_seeds with the %pqa_periods walk it drives, so the
;;; 415,616 intermediate rows are never materialised as Maxima lists.
(in-package :maxima)

(defun norm1-seeds-walk (pp qq rr dd tt np out nper p0 q0)
  "Walk PQa from (P0, Q0); test each convergent against the form (PP,QQ,RR).
P0/Q0 are the expansion's starting point -- the second expansion negates them --
while PP/QQ/RR stay the ORIGINAL %form_norm1_params values in both, which is
what the Maxima loop does and the bug this signature exists to prevent."
  (declare (optimize (speed 3) (safety 1)))
  (let* ((a0 (isqrt dd))
         (p p0) (q q0)
         (g2 (- p0)) (g1 q0)
         (b2 1) (b1 0)
         (i 0) (period-index nil) (target nil)
         (twor (* 2 rr))
         (seen (make-hash-table :test #'equal)))
    (loop
      (let ((key (cons p q)))
        (if (gethash key seen)
            (when (null period-index)
              (setf period-index i target (* nper i)))
            (setf (gethash key seen) t)))
      (when (and target (>= i target)) (return))
      (let* ((a (if (> q 0) (floor (+ p a0) q) (floor (+ p a0 1) q)))
             (g (+ (* a g1) g2))
             (b (+ (* a b1) b2))
             (pn (- (* a q) p)))
        ;; the seed test, inline: both signs of u = +/- G
        (dolist (u (list g (- g)))
          (multiple-value-bind (kk rem) (floor (- u (* qq b)) twor)
            (when (and (zerop rem)
                       (= 1 (+ (* pp b b) (* qq b kk) (* rr kk kk))))
              (push (list '(mlist simp) (- (* tt b) (* np kk)) b) out))))
        (setf p pn
              q (/ (- dd (* pn pn)) q)
              g2 g1 g1 g b2 b1 b1 b
              i (1+ i))))
    out))

(defun $%form_norm1_seeds_lisp (a b c np tt d)
  (unless (every #'integerp (list a b c np tt d))
    (merror "%form_norm1_seeds_lisp: all arguments must be integers"))
  (let* ((pp (/ (+ (* a tt tt) (* b tt) c) np))
         (qq (- (+ (* 2 a tt) b)))
         (rr (* a np))
         (out nil))
    (when (zerop rr)
      (merror "%form_norm1_seeds_lisp: R = a*n' = 0"))
    (unless (integerp pp)
      (merror "%form_norm1_seeds_lisp: P is not an integer"))
    (unless (= d (- (* qq qq) (* 4 pp rr)))
      (merror "%form_norm1_seeds_lisp: Q^2-4PR /= D"))
    ;; expansion 1 uses (Q, 2R); expansion 2 is (-Q, -2R), i.e. negate P,Q,R's
    ;; roles via -R.  Mirror the Maxima loop exactly by running both.
    (setf out (norm1-seeds-walk pp qq rr d tt np out 2 qq (* 2 rr)))
    (setf out (norm1-seeds-walk pp qq rr d tt np out 2 (- qq) (- (* 2 rr))))
    ;; negation closure, then dedup preserving first-seen order
    (let* ((raw (nreverse out))
           (all (append raw (mapcar (lambda (pt)
                                      (list '(mlist simp)
                                            (- (second pt)) (- (third pt))))
                                    raw)))
           (seen (make-hash-table :test #'equal))
           (uniq nil))
      (dolist (pt all)
        (let ((key (cons (second pt) (third pt))))
          (unless (gethash key seen)
            (setf (gethash key seen) t)
            (push pt uniq))))
      (cons '(mlist simp) (nreverse uniq)))))
```

### Standalone PQa walk

The narrower option — 8.6× rather than 19.7× — kept because it is the one to
land if the fused version's contract surface proves too large.

```lisp
;;; PROTOTYPE ONLY -- benchmark for the "hand-write %pqa in Lisp?" question.
;;; Mirrors %pqa_periods exactly, including the seen[P,Q] period detection and
;;; the target = nper*period_index termination.
(in-package :maxima)

(defun pqa-periods (p0 q0 d nper)
  (declare (optimize (speed 3) (safety 1)))
  (let* ((a0 (isqrt d))
         (p p0) (q q0)
         (g2 (- p0)) (g1 q0)
         (b2 1) (b1 0)
         (i 0)
         (rows nil)
         (period-index nil)
         (target nil)
         (seen (make-hash-table :test #'equal)))
    (loop
      (let ((key (cons p q)))
        (if (gethash key seen)
            (when (null period-index)
              (setf period-index i
                    target (* nper i)))
            (setf (gethash key seen) t)))
      (when (and target (>= i target))
        (return))
      (let* ((a (if (> q 0)
                    (floor (+ p a0) q)
                    (floor (+ p a0 1) q)))
             (g (+ (* a g1) g2))
             (b (+ (* a b1) b2))
             (pn (- (* a q) p)))
        (push (list '(mlist simp) i a p q g b) rows)
        (setf p pn
              q (/ (- d (* pn pn)) q)
              g2 g1 g1 g
              b2 b1 b1 b
              i (1+ i))))
    (cons '(mlist simp) (nreverse rows))))

(defun $%pqa_periods_lisp (p0 q0 d nper)
  (unless (and (integerp p0) (integerp q0) (integerp d) (integerp nper))
    (merror "%pqa_periods_lisp: all four arguments must be integers"))
  (pqa-periods p0 q0 d nper))
```
