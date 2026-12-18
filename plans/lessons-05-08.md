# Lessons 05–08

## What we wanted

Run Unlang like a terminal command, see what it does with expressions, and catch regressions before marking a version complete.

## How the plan evolved

1. **Lesson 05** compiled a standalone command with `swiftc`. Building and installing became distinct steps.
2. **Lesson 06 Bash** tested stdout, stderr, and exit status from real command invocations. The Swift runner in **Lesson 06** retained that coverage and moved the test definitions into the language we were learning.
3. **Lesson 07** added `--trace` so discarded values and printed lines could be seen during execution. The trace uses stderr so script output can still be captured on its own.
4. **Lesson 08** introduced `--version`, a changelog, and the first tested standalone version, `0.1.0`.

Based on *Unlang’s next four lessons* and the saved lesson runs. The original Bash runner is a useful point of comparison with the Swift runner.
