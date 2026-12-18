# Lesson 10 — Multiline instructions

From this folder, run the archived suite and example.

```sh
swift Test.swift
./.build/unlang --trace lesson.unlang
```

The suite runs 42 checks using its [archived inputs](tests/fixtures/). The example prints `5`, `6`, and a blank line. A leading `->` continues an expression that has no print destination if it appears on the very next line. Indentation is optional. Blank and comment-only lines break the continuation.

The trace uses the expression’s line number. If `print` is missing after a continued arrow, the parser reports the arrow’s line number. The bare `print` at the end of the example is its own instruction and prints the blank line.
