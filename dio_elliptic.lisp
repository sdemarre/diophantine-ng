;;; Compiled elliptic scan for the solver's Section G.
;;;
;;; TODO item 13.
;;;
;;; This file is LIBRARY code, not test infrastructure -- diophantine_solver.mac
;;; loads it and %solve_elliptic calls it.  That is the difference between this
;;; file and dio_oracle.lisp, which is the independent oracle the solver is
;;; CHECKED against and must therefore stay free of any code the solver uses.
;;; The two files implement the same textbook scan and are deliberately not
;;; shared: an oracle that shares an implementation with the thing it checks has
;;; stopped being an oracle.  They also differ in contract -- see ORDER below.
;;;
;;; WHY COMPILED.  The algorithm here is identical to the interpreted loop it
;;; replaces; only the evaluator changes.  Measured on
;;; 11y^2+18xy+73x^2-45122731130000, 1,658,273 iterations:
;;;
;;;   timer(all) with timer_devalue:true      calls     self s
;;;     %is_perfect_square                1,658,271       7.62
;;;     %solve_elliptic (own body)                1       7.14
;;;     %integer_sqrt                     1,658,273       2.03
;;;
;;; while sb-sprof puts $ISQRT -- the actual arithmetic -- at 1 sample out of
;;; 11,077.  The cost was 3.3M interpreted function calls: symbol-plist lookup
;;; (SB-IMPL::GET3 21.5%, GETL 12.0%) and block-local bind/unbind
;;; (%MEMBER-EQ 10.6%, DELETE 5.7% under MUNBIND-MAKUNBOUND).  Per CALL, not per
;;; unit of work -- which is why cheapening the inner test could not fix it: a
;;; mod-64 prefilter measured 10.29 s -> 7.61 s, where compiling measured
;;; 11.15 s -> 0.06 s.
;;;
;;; ORDER IS CONTRACT.  Within a single x this emits the +sqrt root before the
;;; -sqrt root, reproducing the interpreted loop exactly.  For c > 0 that is
;;; DESCENDING y, so it is not lexicographic order and it is not what
;;; dio_oracle.lisp's dio-points-scan emits (that one sorts ascending, which is
;;; the more defensible contract for an oracle but would change this library's
;;; published output).  Do not "tidy" this into a sort.
;;;
;;; GENERIC ARITHMETIC, no fixnum path and no per-call COMPILE, both for
;;; dio-points-scan's measured reasons: this loop runs once per x rather than
;;; once per lattice point, so a ~0.85 ms per-call compile would swamp the
;;; short scans that make up almost every call, and generic arithmetic is
;;; already ~15 ns per iteration.  Bignum correctness matters more here than in
;;; the oracle: |f| is unbounded and Delta_y grows with it.

(in-package :maxima)

(defun elliptic-scan (a b c d e f xmin xmax)
  "Scan integer x in [XMIN, XMAX], solving c*y^2 + (b*x+e)*y + (a*x^2+d*x+f) = 0
for integer y at each one.  Returns a Maxima list of Maxima [x, y] pairs.

x ascends; within one x the +sqrt root precedes the -sqrt root.  A double root
(Delta_y = 0) is emitted once.  Unlike dio_oracle.lisp's scan there is no bound
on y: the caller bounds x, and every y found at an admissible x is a genuine
solution."
  (declare (optimize (speed 3) (safety 1)))
  (unless (every #'integerp (list a b c d e f xmin xmax))
    (merror "%elliptic_scan: a, b, c, d, e, f, xmin and xmax must all be integers; got a=~a b=~a c=~a d=~a e=~a f=~a xmin=~a xmax=~a" a b c d e f xmin xmax))
  ;; c = 0 is not an elliptic form -- Delta = b^2-4ac would be b^2 >= 0 -- so
  ;; the quadratic-in-y reading below has no leading coefficient and the scan
  ;; is the wrong algorithm.  Loud, because reaching it means the DISPATCHER is
  ;; wrong, and a silent [] here would look like "no solutions".
  (when (zerop c)
    (merror "%elliptic_scan: c must be nonzero (c = 0 is not an elliptic form)"))
  (let ((result '())
        (den (* 2 c)))
    (loop for x from xmin to xmax do
      (let* ((bb (+ (* b x) e))
             (dy (- (* bb bb) (* 4 c (+ (* a x x) (* d x) f)))))
        (when (>= dy 0)
          (let ((rt (isqrt dy)))
            ;; isqrt truncates, so squaring back is the exact perfect-square
            ;; test -- no float, no surd, correct at any size.
            (when (= (* rt rt) dy)
              ;; rt = 0 is a double root: the two branches coincide, so emit
              ;; once.  This mirrors the interpreted loop's `disc_y # 0` guard
              ;; on the second branch.
              (dolist (s (if (zerop rt) '(1) '(1 -1)))
                (multiple-value-bind (q r) (truncate (+ (- bb) (* s rt)) den)
                  ;; truncate's remainder is the exact-divisibility test.
                  (when (zerop r)
                    (push (list '(mlist simp) x q) result)))))))))
    (cons '(mlist simp) (nreverse result))))

(defun $%elliptic_scan (a b c d e f xmin xmax)
  "Maxima entry point: %elliptic_scan(a, b, c, d, e, f, xmin, xmax)."
  (elliptic-scan a b c d e f xmin xmax))
