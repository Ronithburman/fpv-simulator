# Task: diagnose one failed check

Reproduction command: <command>
Run summary/log path: <path; include only relevant error tail>
Expected result: <assertion or behavior>
Allowed change scope: <tests, automation, or explicitly authorized game system>

Inspect the failing test and its implementation, Git status and AGENTS.md. Reproduce
once, identify the cause, and fix the smallest authorized scope. Do not weaken an
assertion to hide a defect. Stop for missing software or conflicting edits. Run the
failed test and relevant regression suite. Report cause, change, exact results and
remaining issues; preserve unrelated work and do not commit/push.
