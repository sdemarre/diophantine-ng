;;; The norm-1 seed search for the hyperbolic path, with the PQa walk fused in.
;;; TODO item 37; full design and measurements in docs/lisp-fused-seed-search.md.
;;;
;;; WHY LISP, AND WHY FUSED.  After compile_diophantine_core() (item 36) the
;;; hyperbolic path is 4.8x faster and what remains is almost entirely this one
;;; loop.  Translating %pqa_periods alone was measured at 117x over interpreted
;;; and 18x over Maxima-compiled IN ISOLATION, and yet bought only 2.70 -> 1.50 s
;;; in situ, because %form_norm1_seeds then became 83% of the solve.  The
;;; remaining 2.3x is NOT the language: %pqa_periods materialised 415,616 rows
;;; as Maxima lists which this function walked once and kept 2,544 of.  Fusing
;;; deletes that interface rather than speeding it up.  Measured on the LANDED
;;; build, x^2-1621y^2-39729690000: 12.74 s interpreted, 2.63 s with item 36
;;; alone, 0.500 s here with item 36 (0.768 s here with no compile() at all).
;;; The design doc's prototype figures (0.654 s / 0.978 s) were measured before
;;; the packaging and suite work landed; docs/TODO.md item 37 has the ladder.
;;;
;;; %pqa_periods STAYS in Maxima.  It is not dead: %pell_classes calls it and
;;; indexes into the materialised rows, and the suite has 9 assertions on it.
;;;
;;; FOOTGUN.  Redefining a function after compile() breaks it SILENTLY --
;;; swapping %pqa_periods for a Lisp version after compile_diophantine_core()
;;; made the solve return a wrong answer in 0.02 s.  This file is loaded from
;;; the library's source, before any compile, which is the only safe order.
;;; For the same reason '%form_norm1_seeds is NOT in %diophantine_core_functions.
;;;
;;; CONTRACT, every clause load-bearing:
;;;
;;;   1. Two expansions, [Q, 2R] and [-Q, -2R].
;;;   2. ONLY THE WALK'S STARTING POINT IS NEGATED.  P, Q, R in the seed test
;;;      stay the original %form_norm1_params values in BOTH expansions.  The
;;;      prototype got this wrong -- negating the test parameters too -- and
;;;      returned 2 seeds where the truth is 4: no error, correct shape,
;;;      plausible values, first element identical.  NORM1-SEEDS-WALK's
;;;      signature separates the two roles so it cannot recur silently, and
;;;      test_seed_search_differential is the gate.
;;;   3. SIGN CLOSURE: both signs of u = +/-G are tested at every row.  Y is
;;;      always a continued-fraction denominator B_i, so Y >= 0 and the walk can
;;;      emit only one member of each +/- pair; but a(-X)^2+b(-X)(-Y)+c(-Y)^2 =
;;;      aX^2+bXY+cY^2, and the caller's affine lift x = (X+alpha)/sc is NOT
;;;      sign-symmetric -- the surviving member can fail the integrality gate
;;;      while its negation passes.  (a=1,b=-3,c=-3,n'=-21,T=12,D=21: every
;;;      emitted seed fails the lift while [3,-5], [-18,-5], [87,-110],
;;;      [-417,-110] all lift to genuine solutions.)
;;;   4. THE NEGATION APPEND IS ALSO HALF OF TODO ITEM 9'S FIX -- do not delete
;;;      it as redundant now that %form_coset_closure exists. The lift gate is
;;;      invariant under <Pm>, of index 2k in <+/-M0>; the closure's j-walk
;;;      covers the k POWER cosets and this append covers the SIGNS.  Measured
;;;      with the closure in place and this append removed: 66 of 464 sweep
;;;      tuples change class count, 37 of them with k > 1.
;;;   5. Negation closure THEN dedup, first-seen order preserved.  Order is
;;;      contract: it reaches %solve_hyperbolic_legendre's canonicalise-and-dedup,
;;;      and item 28 measured that dedup removes about half the points.
;;;   6. Period detection is seen[P,Q] and target = nper * period_index -- the
;;;      first repeat INDEX, not the period length.  The preperiod is included.
;;;   7. %pqa_a's asymmetric floor: floor((P+a0)/Q) for Q > 0 but
;;;      floor((P+a0+1)/Q) for Q < 0.  Lisp's two-argument FLOOR already floors
;;;      toward negative infinity for negative divisors, so this transcribes
;;;      directly.
;;;
;;; WHY ONLY ONE OF %pqa_periods' FOUR ARGUMENT CHECKS IS REPEATED HERE.
;;; Fusing inlines the walk, so those checks no longer run on this path.  Three
;;; of the four are IMPLIED by the checks below rather than dropped:
;;;   - R /= 0 (checked) => Q0 = +/-2R /= 0, which is the Q0 /= 0 precondition.
;;;   - Q^2-4PR = D (checked) => Q^2 - D = 2P*(2R) = 0 (mod 2R), which is the
;;;     P0^2 = D (mod Q0) precondition, for both expansions since the second
;;;     negates both.
;;;   - nper >= 1 is not an argument here; the walk hard-codes nper = 2.
;;; D > 0 non-square is genuinely independent and IS checked.  It is checked
;;; LAST so that inputs which trip an earlier invariant keep the more
;;; actionable diagnostic -- (0,3,1,5,1,9) is both R = 0 and D square, and
;;; "use another rung of the T-reduction ladder" is the useful thing to say.

(in-package :maxima)

(defun norm1-seeds-walk (pp qq rr dd tt np out nper p0 q0)
  "Walk PQa from (P0, Q0), testing each convergent against the form (PP,QQ,RR).
P0/Q0 are the expansion's STARTING POINT -- the second expansion negates them --
while PP/QQ/RR stay the ORIGINAL %form_norm1_params values in both.  Keeping
those two roles in separate parameters is contract clause 2 above; collapsing
them is the bug that returned 2 seeds where the truth is 4.
Accumulates onto OUT (reversed) and returns it."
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
        ;; the seed test, inlined: both signs of u = +/- G (contract clause 3)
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

(defun $%form_norm1_seeds (a b c np tt d)
  (unless (every #'integerp (list a b c np tt d))
    (merror "%form_norm1_seeds: all six arguments must be integers; got a=~M b=~M c=~M n'=~M T=~M D=~M"
            a b c np tt d))
  (let* ((pp (/ (+ (* a tt tt) (* b tt) c) np))
         (qq (- (+ (* 2 a tt) b)))
         (rr (* a np))
         (out nil))
    (when (zerop rr)
      (merror "%form_norm1_seeds: R = a·n' = 0, the norm-1 form has collapsed; the caller must use the dual or unimodular rung of the T-reduction ladder. a=~M n'=~M"
              a np))
    (unless (integerp pp)
      (merror "%form_norm1_seeds: P = (aT²+bT+c)/n' is not an integer (P=~M); T=~M is not a root mod ~M — %form_class_roots is wrong"
              pp tt np))
    (unless (= d (- (* qq qq) (* 4 pp rr)))
      (merror "%form_norm1_seeds: Q²−4PR = ~M but D = ~M" (- (* qq qq) (* 4 pp rr)) d))
    ;; Checked last, so the diagnostics above win when both apply.
    (when (or (<= d 0) (let ((s (isqrt d))) (= (* s s) d)))
      (merror "%form_norm1_seeds: D must be a positive non-square, got ~M" d))
    (setf out (norm1-seeds-walk pp qq rr d tt np out 2 qq (* 2 rr)))
    (setf out (norm1-seeds-walk pp qq rr d tt np out 2 (- qq) (- (* 2 rr))))
    ;; negation closure, then dedup preserving first-seen order (clauses 4, 5)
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
