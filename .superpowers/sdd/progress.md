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

--- Section J (2026-07-22 main plan), BASE 0c6be97, worktree section-j-main-entry ---
Task 11: complete (commit a05c1e8, review clean/Approved by sonnet). solve_diophantine(eqn) main dispatcher. 163/163.
  Interface adaptations from stale brief: unified %solve_hyperbolic (not _homogeneous/_general); derive soluble/infinite_p from return (not hardcode); assoc() accessors not result[key]; real names _solve_linear/_solve_xy_only. Fixed brief's elliptic trailing-comma loop bug + a Maxima local/key name-collision (obstruction->obstr, solutions->sols, scoped to new code only). Used obstruction prime 17 (factually correct) not brief's stale 3.
  Minor (for final review): (a) no test exercises hyperbolic-FINITE dispatch (infinite_p=false, perfect-sq Δ e.g. x^2-y^2-24) nor parabolic dispatch via solve_diophantine [parabolic covered by Task 12 case 4; hyperbolic-finite still a gap]; (b) linear/xy-only/obstruction result structs omit infinite_p key (schema asymmetry, harmless); (c) 5 result list-literals repeat common-field prefix (minor dup).
Task 12: complete. test_full_integration() implemented (IT1-IT10, all 10 spec cases through solve_diophantine); print_solutions() pretty-printer added to diophantine_solver.mac. 191/191.
  Brief corrections applied per controller instructions: assoc(key,result) accessors throughout (not result[key]); hyperbolic infinite-case assertions limited to type/soluble (no top-level `solutions` key — that's `solution_data`); IT7 obstruction assertion kept to soluble=false only (real prime is 17, matches Task 11's existing note); run_all_tests() left untouched.
  print_solutions uses print() not printf(2,"...%d...",...) — manually verified (not %d) that Maxima's printf %d directive did not reliably format integers pulled from assoc()-returned lists in this build, so print() was used instead for a working pretty-printer. Also fixed a dispatch-order bug relative to the brief: type-based branches (elliptic/hyperbolic/xy-only) were shadowing the "soluble=false" obstruction branch for cases where type is set but the equation is locally obstructed, printing a misleading "Found 0 solutions:" — now the soluble=false check runs first.
  Minor (for final review): hyperbolic-FINITE dispatch (perfect-square Δ, e.g. x^2-y^2-3) through print_solutions was manually smoke-tested but has no permanent regression test in test_diophantine_solver.mac — Task 11's gap (a) above is still open.

--- Clean output + verbosity plan (2026-07-24-solver-output-and-verbosity.md), worktree clean-output, BASE ea85158 ---
Task 1: complete (commit 8fb683c, review clean/Approved by sonnet). diophantine_verbose flag + rename to %solve_diophantine_full + variables field + passthrough. 215/215.
Task 2: complete (commit 4cee42d, review clean/Approved by sonnet). solution_set empty + finite point shapes. 220/220.
Task 3: complete (commit 5a928bb, review clean/Approved by sonnet). %free_param helper + linear/parabolic parametric clauses (quoted 't/'s). 225/225. Note: implementer used return(block(...)) with if/elseif chain instead of nested return() — verified semantically identical, more idiomatic.
Task 4: complete (impl 632d4f6 + fix 53cb76d, re-review clean/Approved by sonnet). solution_set hyperbolic recurrence family. 232/232.
  Review Critical FIXED: index was hardcoded literal `n` (collides when eqn var named `n`) -> restored %free_param([v1,v2],'n).
  Latent bug FIXED (affects Task 3 too): %free_param used return(c) inside for...do, which in Maxima exits only the loop not the block, so it ALWAYS fell through to gensym(). Now uses found-flag; returns t/s/n as intended. Task 3 tests passed anyway because they discover the param dynamically via listofvars. Verified cascade: [x,y]'t->t, [t,y]'t->t1, [t,t1,t2]'t->gensym.
  Minor (for final review): test_solution_set recurrence block declares unused local `k` (inherited from plan's test code).
Task 5: complete (commit e5b3f59, review clean/Approved by sonnet). solve_diophantine(eqn,[opt]) wrapper (clean default, struct on true) + print_solutions dual-shape + 18 test calls migrated to details=true + API doc. 232/232.
Task 6: complete (impl bfeae68 + controller-fix 63bb0af, review clean/Approved by sonnet). test_clean_output + test_anchor_case. 248/248.
  Implementer initially BLOCKED with a WRONG diagnosis (proposed production guard that would make solution_set return [] for an infinite eqn). Controller root-caused: test_anchor_case bound a block-local `classes` to the class list; Maxima dynamic scoping kept it live during the later clean solve_diophantine() re-solve, and %solve_hyperbolic reads bare assoc(classes, pell) (diophantine_solver.mac:1073, `classes` NOT in its locals) -> caller-local list shadowed the key -> corrupted re-solve -> solution_set crash at classes[1]. Fix = rename test local classes->cls_list + add leaked loop var cl to locals. Production untouched.
  FOLLOW-UP for final review / handover (PRE-EXISTING, out of this plan's scope): %solve_hyperbolic uses bare `assoc(classes, pell)` with `classes` undeclared-local — any caller or global with `classes` bound to non-symbol breaks a hyperbolic solve. Robustness fix would declare/guard the key or the solver internals. Not introduced by this plan.
  Minor (final review): unused local `k` in test_solution_set recurrence block; unused local `e` in test_clean_output (both inherited from plan template).

=== ALL 6 TASKS COMPLETE (clean-output plan). Suite 248/248. Ready for final whole-branch review. ===

=== FINAL WHOLE-BRANCH REVIEW (opus): Ready to merge = With fixes. No Critical. ===
  Important (PRE-EXISTING, user DEFERRED): bare-symbol assoc-key reads in %solve_hyperbolic (classes/seed, lines 1073-1074) + %solve_diophantine_full (infinite_p/method/solutions) vulnerable to caller/global name collisions via Maxima dynamic scoping. User decision 2026-07-24: do NOT harden now; documented in docs/bare-symbol-assoc-key-cleanup.md (commit adds it) for a future session. Production solver left untouched by this branch.
  Minor (not actioned per user): unused test locals k (test_solution_set), e (test_clean_output); untested linear-all/fixed_v1/fixed_v2 + parabolic-all sub-branches.
  Follow-up doc committed. Branch feature-complete, 248/248.
