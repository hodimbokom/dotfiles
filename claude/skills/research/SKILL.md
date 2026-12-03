---
name: research
description: Start research for the current task by dispatching to the researcher subagent — Jira, Figma, the notes vault, and the codebase. Use right after cctask, or whenever the user asks to start research or gather context on a task.
---

# research

Do not touch any source file yourself.

Dispatch to the `researcher` subagent via Task with a brief: the task description, the Jira key if
known, and the current worktree path. Wait for its result.

Present what it found: acceptance criteria, scope, risks, and anything relevant from Jira, Figma,
the notes vault, or the codebase, with where each fact came from.

Pass risks through exactly as the researcher returned them. If it returned none, write `Risks: none`.
Do not add risks of your own and do not fill an empty section.

Stop here. Do not compose an implementation plan — that is the `plan` skill, run separately after
this.

Check each blocker the researcher reports. Keep it as a blocker only when implementation cannot
start without the answer, or a wrong guess would be costly to undo. Move the rest to assumptions with
the default you would take. Ask me only about the blockers that remain.

If the task is unclear, interview me. Unclear means two or more real blockers remain, or you cannot
write the acceptance criteria. Ask one question at a time, each with the default you would take. Stop
when you could write the spec. Then write `.claude/spec.md` in the worktree: goal, acceptance
criteria, scope, assumptions, and the decisions from the interview. That path is gitignored in the
repo and goes away with the worktree on `cctask done`. For a clear task skip the interview and write
no spec.
