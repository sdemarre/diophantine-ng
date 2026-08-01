;;; Compiled brute-force oracle for the test suite.
;;;
;;; TODO item 25 / docs/superpowers/specs/2026-08-01-lisp-brute-force-oracle-design.md
;;;
;;; This file is TEST INFRASTRUCTURE.  Nothing in diophantine_solver.mac uses
;;; it and nothing in it is part of the library's public API.
;;;
;;; The point is that the Maxima interpreter, not simplification, is what makes
;;; the existing oracles slow: on x^2+10xy-11y^2-12x-y-1 over a +-300 box,
;;; ratsimp(subst(...)) per point takes 1.30 s, hand-inlining the arithmetic
;;; still in Maxima takes ~1.0 s, and this file takes 0.002 s -- about 650x.

(in-package :maxima)

;;; ---------------------------------------------------------------------------
;;; Form construction
;;;
;;; Coefficients are spliced in as LITERALS and zero terms are omitted
;;; entirely, so x^2 - y^2 compiles to a two-term loop body rather than a
;;; six-term one with four multiplications by zero.  XFORM and YFORM are Lisp
;;; forms (a variable name, or a literal integer at loop entry).
;;; ---------------------------------------------------------------------------

(defun %oracle-poly-form (a b c d e f xform yform)
  "Build a form for a*x^2 + b*x*y + c*y^2 + d*x + e*y + f, dropping zero terms."
  (let ((terms '()))
    (unless (zerop a) (push `(* ,a ,xform ,xform) terms))
    (unless (zerop b) (push `(* ,b ,xform ,yform) terms))
    (unless (zerop c) (push `(* ,c ,yform ,yform) terms))
    (unless (zerop d) (push `(* ,d ,xform) terms))
    (unless (zerop e) (push `(* ,e ,yform) terms))
    (unless (zerop f) (push f terms))
    (if terms `(+ ,@(nreverse terms)) 0)))

(defun %oracle-delta-form (b c e xform yform)
  "Build a form for f(x,y+1) - f(x,y) = c*(2y+1) + b*x + e, dropping zero terms.
The constant c + e is folded into a single literal."
  (let ((terms '())
        (k (+ c e)))
    (unless (zerop c) (push `(* ,(* 2 c) ,yform) terms))
    (unless (zerop b) (push `(* ,b ,xform) terms))
    (unless (zerop k) (push k terms))
    (if terms `(+ ,@(nreverse terms)) 0)))

;;; ---------------------------------------------------------------------------
;;; Fixnum safety
;;;
;;; The old implementation (~/src/diophantine-old/dio_lisp_helpers.lisp:80)
;;; declares fixnum under (safety 0), which WRAPS SILENTLY.  Silent wrong
;;; answers are this project's recurring failure mode and an oracle is the last
;;; place to accept one, so the fast path is opt-in and checked once here, at
;;; construction -- never per lattice point.
;;;
;;; Two subtleties, both cases where the obvious bound
;;; (|a|+|b|+|c|+|d|+|e|)*box^2 + |f| ACCEPTS a box that overflows:
;;;
;;;   1. The accumulator runs one step past the box.  The inner loop incf's fxy
;;;      after processing y = box, so it transiently holds f(x, box+1).  Hence
;;;      box+1 throughout.
;;;   2. The difference term is not covered by the polynomial bound.  For c*y^2
;;;      with box = 1 the polynomial bound is |c| while the increment c*(2y+1)
;;;      reaches 3|c| -- so a c just under most-positive-fixnum passes and then
;;;      overflows on the first incf.
;;;
;;; The two parts are SUMMED rather than maxed, which also bounds the
;;; intermediate fxy + delta.  The result is loose; that is the safe direction.
;;; ---------------------------------------------------------------------------

(defun %oracle-fixnum-safe-p (a b c d e f box)
  "True when no intermediate of the generated fixnum loop can leave fixnum range."
  (let* ((n     (1+ box))
         (poly  (+ (* (+ (abs a) (abs b) (abs c) (abs d) (abs e)) n n) (abs f)))
         (delta (+ (* (+ (* 2 (abs c)) (abs b)) n) (abs c) (abs e))))
    (< (+ poly delta) most-positive-fixnum)))

;;; ---------------------------------------------------------------------------
;;; The oracle
;;; ---------------------------------------------------------------------------

(defun make-oracle (a b c d e f box &optional fixnump)
  "Return a COMPILED, niladic function -- coefficients and box are baked in as
literals, not captured as a closure over lexical bindings -- that scans x,y in
[-box, box] and returns every integer solution of
a*x^2+b*x*y+c*y^2+d*x+e*y+f = 0 as a Maxima list of Maxima pairs, in ascending
lexicographic order by (x, y).

Arithmetic is generic by default, so it promotes to bignum and is correct at any
coefficient size.  FIXNUMP requests the declared-fixnum fast path, which is
refused with an error when the box could overflow -- see %oracle-fixnum-safe-p."
  (unless (every #'integerp (list a b c d e f box))
    (merror "dio_brute_force: a, b, c, d, e, f and box must all be integers; got a=~a b=~a c=~a d=~a e=~a f=~a box=~a" a b c d e f box))
  (when (< box 0)
    (merror "dio_brute_force: box must not be negative, got ~a" box))
  (when (and fixnump (not (%oracle-fixnum-safe-p a b c d e f box)))
    (merror "dio_brute_force: fixnum path would overflow at box ~a; omit the fixnum flag" box))
  (compile nil
    `(lambda ()
       (declare (optimize (speed 3) (safety ,(if fixnump 0 1))))
       (let ((result '()))
         (loop for x ,@(when fixnump '(fixnum)) from ,(- box) to ,box do
           ;; fxy starts at f(x, -box) and is stepped by the forward
           ;; difference, so the polynomial is evaluated once per ROW rather
           ;; than once per lattice point.
           (let ((fxy ,(%oracle-poly-form a b c d e f 'x (- box))))
             ,@(when fixnump '((declare (type fixnum fxy))))
             (loop for y ,@(when fixnump '(fixnum)) from ,(- box) to ,box do
               (when (zerop fxy)
                 (push (list '(mlist simp) x y) result))
               (incf fxy ,(%oracle-delta-form b c e 'x 'y)))))
         ;; x ascends in the outer loop and y in the inner, and push reverses,
         ;; so one nreverse restores ascending lexicographic order -- which is
         ;; contract, not incidental: callers compare with list equality.
         (cons '(mlist simp) (nreverse result))))))

(defun $dio_brute_force (a b c d e f box &optional fixnump)
  "Maxima entry point: dio_brute_force(a, b, c, d, e, f, box[, fixnump]).

Deliberately a single call that builds and runs the oracle.  A constructor plus
a runner would let a caller reuse the compiled function, but no caller wants
to -- every call site has different coefficients -- so the second step would
be ceremony at every one of them."
  (funcall (make-oracle a b c d e f box fixnump)))
