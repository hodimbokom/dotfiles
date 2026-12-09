---
name: pixel-check
description: Manual pixel-level check of a finished UI against its Figma frame. Maps design layers to DOM elements, compares measured values with the design, and reports deviations. Run only when I ask, after review.
disable-model-invocation: true
---

# pixel-check

Read-only. Never edit source. Fixes happen as normal conversation afterwards.

Inputs: the Figma frame (URL or node id), the app URL, and the viewport width. Take what I gave. If
`.claude/spec.md` exists in the worktree, read it for the frame and the scope. If the frame or the
app URL is still missing, ask once for the missing one.

The frame may mix DOM and a Pixi canvas. Tell the agent which parts are canvas if I said so, and
how the stage is exposed on the page if I said so.

Dispatch to the `pixel-auditor` subagent via Task with those inputs, the list of changed files from
`git diff --name-only $(git merge-base HEAD origin/main)`, and the worktree path. The changed files
tell it which components are in scope.

Present its result as it came back: the mapping table, the deviations grouped by cause, the
unmapped items, and what it could not measure. Do not add findings of your own and do not drop a
deviation without a reason. If it reports a missing tool or an unreachable dev server, pass that on
as the result.
