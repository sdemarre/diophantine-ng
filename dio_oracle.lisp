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
;;; still in Maxima takes ~1.0 s, and this file takes 0.001 s.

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
;;; The oracle
;;; ---------------------------------------------------------------------------

(defun make-oracle (a b c d e f box &optional fixnump)
  "Return a COMPILED closure of no arguments that scans x,y in [-box, box] and
returns every integer solution of a*x^2+b*x*y+c*y^2+d*x+e*y+f = 0 as a Maxima
list of Maxima pairs, in ascending lexicographic order by (x, y).

The closure is compiled with the coefficients baked in as literals.  Arithmetic
is generic, so it promotes to bignum and is correct at any coefficient size."
  (declare (ignore fixnump))            ; Task 2
  (compile nil
    `(lambda ()
       (declare (optimize (speed 3) (safety 1)))
       (let ((result '()))
         (loop for x from ,(- box) to ,box do
           ;; fxy starts at f(x, -box) and is stepped by the forward
           ;; difference, so the polynomial is evaluated once per ROW rather
           ;; than once per lattice point.
           (let ((fxy ,(%oracle-poly-form a b c d e f 'x (- box))))
             (loop for y from ,(- box) to ,box do
               (when (zerop fxy)
                 (push (list '(mlist simp) x y) result))
               (incf fxy ,(%oracle-delta-form b c e 'x 'y)))))
         ;; x ascends in the outer loop and y in the inner, and push reverses,
         ;; so one nreverse restores ascending lexicographic order -- which is
         ;; contract, not incidental: callers compare with list equality.
         (cons '(mlist simp) (nreverse result))))))

(defun $dio_brute_force (a b c d e f box &optional fixnump)
  "Maxima entry point: dio_brute_force(a, b, c, d, e, f, box).

Deliberately a single call that builds and runs the oracle.  A constructor plus
a runner would let a caller reuse a compiled closure, but no caller wants to --
every call site has different coefficients -- so the second step would be
ceremony at every one of them."
  (funcall (make-oracle a b c d e f box fixnump)))
