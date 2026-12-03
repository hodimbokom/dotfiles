---
name: review
description: Review the current task's branch diff against its acceptance criteria by dispatching to the code-reviewer subagent. Rerunnable after fixes. Use after implementation slices are committed, and again after any fix. For an arbitrary PR outside this task, use the code-review skill instead.
---

# review

Build the diff without noise: the branch diff against `git merge-base HEAD origin/main`, excluding
lockfiles, snapshots, and build output (`':(exclude)pnpm-lock.yaml' ':(exclude)package-lock.json'
':(exclude)yarn.lock' ':(exclude)*.snap' ':(exclude)dist/*' ':(exclude)build/*'`).

Dispatch to the `code-reviewer` subagent via Task with the acceptance criteria (and
`.claude/spec.md` from the worktree, if it exists) and that diff. The file count it reports is for
this filtered diff.

Then dispatch one `review-verifier` per finding, all in one message so they run in parallel. Each
brief is the finding itself (category, location, problem, evidence, failure scenario) and the merge
base. Keep only findings the verifier confirms. List refuted findings in one line each with the
verifier's reason. Findings marked unverifiable go in a separate line, not among the confirmed ones.

Judge what is left yourself. Discard ones that are wrong, speculative, outside the changed lines, or
not caused by them, and say which you discarded and why. If the reviewer reports fewer files read
than changed, run it again on the unread files before you report.

Do not dispatch fixes yourself — report the confirmed findings and let me decide how to act on them.
Fixing happens as normal conversation, not through this skill. Once fixes land, run this skill again
to re-check.

If two `review` runs in a row still find the same real issue, stop and explain the blocker instead
of running a third time.

End with:

- What changed, in two or three sentences.
- The main files touched.
- Each acceptance criterion and whether it is met.
- The checks run and their results.
- Confirmed findings, and what got discarded and why.
- UI validation result, if the `validate` skill has also run for this task — otherwise "not
  applicable".
- Known limitations.
- `git status`, `git log` of this branch's commits, and a summary of any uncommitted `git diff`.
