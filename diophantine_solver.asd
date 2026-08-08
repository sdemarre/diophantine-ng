;;; ASDF system definition for diophantine_solver.
;;;
;;; SUPPORTED / DOCUMENTED OPERATION: load-source-op, i.e. maxima-asdf's
;;; asdf_load_source, or plain (asdf:oos 'asdf:load-source-op "diophantine_solver").
;;; It is the only route this file's own author has watched exercise the
;;; whole 908-assertion suite (test_diophantine_solver.mac uses a plain
;;; `load`, which behaves like load-source-op: load_pathname set, no
;;; translation).  Install route 1 or 2 in README.md's Install section needs
;;; no ASDF at all and is the simpler recommendation; this .asd exists for
;;; users who already manage their Lisp dependencies through ASDF.
;;;
;;; load-op / compile-op, reached via (asdf:load-system "diophantine_solver"),
;;; are NOT officially supported -- they are not gated by the test suite --
;;; but as of 2026-08-08 (Maxima 5.49, SBCL, ASDF 3.3.1) they are also not
;;; broken, which corrects what an earlier draft of this header predicted.
;;; Measured directly, twice, with the Lisp fasl cache cleared first:
;;;
;;;   asdf:load-system "diophantine_solver" runs $translate_file over
;;;   diophantine_solver.mac (visible as "translator: begin translating
;;;   .../diophantine_solver.mac"), produces six benign STYLE-WARNINGs about
;;;   the $SOLUTION_SET compiler-macro ordering, and then successfully solves
;;;   both x^2+y^2-25 (all 12 elliptic points, matching load-source-op
;;;   exactly) and x^2-991*y^2-1 (matching recurrence and seeds, again
;;;   exactly).  `display2d : false$` is gone (TODO item 31) so it no longer
;;;   aborts translation, as this header used to say.  And the sibling-load
;;;   failure that a from-scratch measurement would predict --
;;;   load_pathname is FALSE under $translate_file, so %dio_load_sibling's
;;;   own load of dio_elliptic.lisp misses -- does not become the loud named
;;;   error its witness check exists to raise (TODO item 9/10/20), because
;;;   the :components order below loads dio_elliptic.lisp as its OWN :file
;;;   component first; by the time diophantine_solver.mac's top-level
;;;   %dio_load_sibling call runs, %elliptic_scan is already fboundp, so the
;;;   witness check passes.  The redundant failed load attempt still prints
;;;   two harmless "file_search1: dio_elliptic.lisp not found" lines on every
;;;   load-system -- cosmetic noise, not a defect, and the reason this is
;;;   documented as unsupported rather than promoted to supported: it has
;;;   only been spot-checked against two equations here, not run through the
;;;   full suite the way load-source-op is on every test run.
;;;
;;; asdf_load (maxima-asdf's Quicklisp-backed installer) remains untested and
;;; unsupported here regardless: it needs Quicklisp and drakma, which this
;;; project does not depend on and has not verified.
;;;
;;; compile_diophantine_core() is the supported way to get native speed: it
;;; compiles fifteen named pure-integer functions, a list gated by a green
;;; suite, not the whole file via ASDF compile-op.
;;;
;;; :defsystem-depends-on ("maxima-file") is what makes this a maxima-asdf
;;; system.  maxima-file.lisp is 33 lines and needs plain ASDF only; Quicklisp
;;; and drakma are needed for install_github, which we do not use.
;;;
;;; dio_oracle.lisp is deliberately NOT a component: it is the test suite's
;;; independent oracle and the library must not load it.  See its header.
;;;
;;; :components lists dio_elliptic before diophantine_solver on purpose --
;;; see the load-op/compile-op paragraph above for why the order matters.

(defsystem diophantine_solver
  :defsystem-depends-on ("maxima-file")
  :name "diophantine_solver"
  :author "Serge De Marre"
  :description "Solver for binary quadratic Diophantine equations a*x^2+b*x*y+c*y^2+d*x+e*y+f = 0"
  :components ((:file "dio_elliptic")
               (:maxima-file "diophantine_solver")))
