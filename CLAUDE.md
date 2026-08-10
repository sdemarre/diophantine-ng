# diophantine_solver — project instructions

## Git

- **The default branch is `master`. There is no `main`** — do not create one.
  Commits and PRs target `master`; the harness may report "main" as the main
  branch, which is its fallback guess for a repo with no remote, and is wrong
  here.
- There is no remote. `git push` has nothing to push to.

## Looking up Maxima itself

The manual is in the running Maxima, not on the web — consult it before
guessing at a builtin's name, signature or behaviour. Two commands:

- `? subject` — exact lookup, prints the manual entry.
- `?? partial_subject` — inexact search across topic names.

These are shorthand for `describe(subject, exact)` and
`describe(subject, inexact)`; `describe` is equally fine and is the better
choice inside a script, being an ordinary function call with none of the
line-swallowing quirk below.

From a shell, one lookup per invocation:

```sh
maxima --very-quiet --batch-string='? isqrt;'
maxima --very-quiet --batch-string='?? sqrt;'
maxima --very-quiet --batch-string='describe("isqrt", exact);'
```

Four behaviours worth knowing, all measured here (Maxima 5.49, SBCL):

- **`?` and `??` swallow the rest of the LINE**, semicolons included. Put one
  on a line by itself: `?? sqrt; disp("hi");` looks up the subject
  `sqrt; disp("hi")` and finds nothing. `describe("sqrt", inexact)` has no
  such problem — it is parsed like any other call.
- **`??` with several matches prints a numbered list, then prompts.** Non
  interactively the prompt hits end-of-file and prints `Maxima encountered a
  Lisp error: end of file`. It is harmless — Maxima continues with the next
  statement — and the numbered list, which is the part you wanted, has
  already been printed.
- The **reliable two-step** is therefore `??` to find the exact name, then `?`
  on that name to read the entry. (Piping a selection — `printf '1\n' |
  maxima -b file.mac` — also answers the prompt, but only for `-b`; with
  `--batch-string` the prompt does not read stdin.)
- `??` with exactly one matching topic skips the prompt and prints the entry.

## Tests

The main suite is one batch run, and it is the gate for every change:

```sh
maxima --very-quiet -b test_diophantine_solver.mac
```

It ends with `Results: <n> passed, <m> failed`. Read that line — individual
assertions print `PASS:`/`FAIL:` above it, and a run can also die mid-way with
a Maxima error, in which case no `Results:` line is printed at all.

Two sibling modules carry their own independent suites, neither of which is
covered by the run above:

```sh
maxima --very-quiet -b test_linear_diophantine_conditions.mac
maxima --very-quiet -b test_smith_normal_form.mac
```

Both end with the same `Results: <n> passed, <m> failed` line and the same
caveat: a run that dies mid-way prints no `Results:` line at all, so its
absence is a failure. `test_smith_normal_form.mac` takes a couple of minutes —
most of it the randomised property sweep.
