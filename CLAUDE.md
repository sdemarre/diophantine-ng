# diophantine_solver — project instructions

## Git

- **The default branch is `master`. There is no `main`** — do not create one.
  Commits and PRs target `master`; the harness may report "main" as the main
  branch, which is its fallback guess for a repo with no remote, and is wrong
  here.
- There is no remote. `git push` has nothing to push to.

## Tests

The whole suite is one batch run, and it is the gate for every change:

```sh
maxima --very-quiet -b test_diophantine_solver.mac
```

It ends with `Results: <n> passed, <m> failed`. Read that line — individual
assertions print `PASS:`/`FAIL:` above it, and a run can also die mid-way with
a Maxima error, in which case no `Results:` line is printed at all.
