Task 1: complete (commit dc9270c, review clean)
Task 2: complete (commit 4b3042c, review clean)
Task 3: complete (commit d27a079, review clean)
Task 4: complete (commit a9b0765, review clean)
Task 5: complete (commit b77d292, review clean)
Task 6: complete (Pell solver, commits 7aefcdf..2fc215a, tests pass)
Task 7: complete (elliptic, commit ec944e5, review clean)
Task 8: complete (parabolic, commits 2967b05,7475fcc, review clean)
  Minor (for final review): %parabolic_from_linear fixed_v1/fixed_v2 arms untested (unreachable for a=b=c=0 layout)

--- Hyperbolic 8-task plan (2026-07-23-hyperbolic-solver-impl.md), BASE 86a17d9 ---
Hyp Task 1: complete (commit b40fbed, review clean; test brief had wrong sqrt_mod(2,7)=[] -> corrected to [3,4])
  Minor (final review): redundant n<=1 guard in %sqrt_mod (dead defensive code, n>=1 contract)
Hyp Task 2: complete (commit d8e9d9b, review clean; plan test off-by-one corrected: length 5, a-seq [2,1,1,1,4], Pell at r[4])
  Minor (final review): dead 'key' local in %pqa; %pqa_a Q<0 branch not covered by a dedicated test (works; exercised indirectly by Task 3)
Hyp Task 3: complete (commit c0745f5, review clean by opus; brief pseudocode deviated to fix dedup representative-choice — axis-before-zloop + inline y-sign siblings, algebraically sound, verified)
  Minor (final review): redundant dual sign-sibling appends + axis [x,-0] dup; triplicated inline sibling block (3 sites, could be local lambda); undeclared loop var 'kd' leaks global (from brief)
  Plan-mandated (final review): extra-period LMM branch left as TODO — silently drops a class if ever hit (not reachable for spec cases 1,2,8,10)
Hyp Task 4: complete (commit e23e4e9, review clean; no deviations, exact contract match)
Hyp Task 5: complete (commit 754a431, review clean; formulas exact, both anchors hand-verified)
Hyp Task 6: complete (commit 2ee2270, review clean; homogeneous perfect-square branch, all sign variants valid; d,e!=0 deferred per plan)
  Minor (final review): redundant mod(4an,d1) check (from brief); no k=0 guard before /2k (unreachable for D>0); a=0 silently returns [] via _all_divisors(0)=[]
Hyp Task 7: IMPLEMENTED (commit 7f07ca3, 135/135 green) but review verdict = NEEDS FIXES (opus). Implementer subagent died post-commit; report reconstructed by controller; NO RED evidence, NO implementer self-review.
  CRITICAL C1: one seed emitted per Pell class, but a Pell class can hold multiple T-orbits -> incomplete class list. CONFIRMED: x^2-5y^2=4 emits (7,3),(-7,3),(2,0); (3,1) unreachable fwd+bwd. Plan Task 8 test asserts (3,1) => Task 8 CANNOT PASS as written. Plan-internal contradiction (Task 7 'first lift' vs Task 8 anchors). AWAITING USER DECISION.
  CRITICAL C2: infinite_p=true returned with classes=[] (e.g. [3,5,-7,2,-3,-11]) - misleads consumers; should be infinite_p=false/no solutions.
  Important I1: seed-walk materializes bignums to full order_bound -> 17s at [13,5,-17,7,-3,-19], hours for larger; should walk mod lcm(2D,4a) and stop on state repeat.
  Important I2: k>1 fires often (1062 tuples in scan); one seed/class insufficient there too.
  Important I3: no test asserts method/fundamental_unit/length(classes); factorization return shape untested via %solve_hyperbolic.
  Minor M1-M7: fundamental_unit confusing vs recurrence_matrix; kbound exhaustion returns non-integral Aff silently; unused eqn param + dead locals; inconsistent block scoping; Aff^^k recompute; %mat_all_integer hardcodes 3x3; perfect-square+linear hard-errors through public entry.
Hyp Task 7 FIX applied: C1 fixed (commit 33f2338 - all T-orbits emitted per Pell class via both-sign walk + %same_orbit dedup; case8 now reaches (3,1); 145/145). C2 fixed (no-solution -> infinite_p=false). I1 partial: emission walk now bounded by orbit-period state-repeat; _all_divisors made O(sqrt n) (commit 0acea00, 6.3s->0.005s, big input 17s->10.6s).
  DEFERRED (user decision 2026-07-24): %sqrt_mod is O(n) residue scan; LMM z-search calls it with n up to |M|. Large-coefficient inputs (|M|~1e6+) still take ~10s; spec cases (small M) fast. Full fix = Tonelli-Shanks per prime power + Hensel lift + CRT. Recorded as follow-up, not done now.
  Task 7 pending: re-review of fix commits, then mark complete.
Hyp Task 7: COMPLETE (base 2ee2270 -> head 0acea00; commits 7f07ca3 impl, 33f2338 C1/C2 fix, 0acea00 perf; re-review clean by opus). 145/145.
  Minor (final review): add one-line comment justifying %same_orbit dedup bound length(uniq)+2.
Hyp Task 8: COMPLETE (commit a5b5949 integration tests + 79b61e7 case-1 coverage fix; review clean, Important case-1-banner-gap finding fixed). 153/153.

=== ALL 8 HYPERBOLIC TASKS COMPLETE. Ready for final whole-branch review. ===

=== FINAL WHOLE-BRANCH REVIEW (opus): Ready to merge = YES. No Critical/Important blockers. ===
  New Minor found + FIXED (commit 7884fa9): %hyperbolic_factored silently returned [] for a=0 (e.g. xy-6) via public entry; now errors like the d,e!=0 guard.
  Final HEAD 7884fa9. Suite 153/153. Deferred follow-ups remain (documented in plan): LMM extra-period branch, perfect-square+linear terms, %sqrt_mod O(n) perf, unused-local/cosmetic minors.
