# Lesson 7 — Execution trace

From this folder, run:

```sh
swift Test.swift
./.build/unlang --trace lesson.unlang
```

The suite runs 32 checks using its [archived inputs](tests/fixtures/). The example prints `3`, a blank line, and `30` to stdout. Stderr shows which values were discarded or printed, and reports the bare `print` before it writes the blank line.

Run `./.build/unlang --trace lesson.unlang > program-output.txt` to save the program output and leave the trace visible in the terminal. The first trace message is `[trace] line 2: 3 (discarded)`. The comment on line 1 produces no trace message.
