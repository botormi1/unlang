# Lesson 11 — Multiplication

From this folder, run the archived suite and example.

```sh
swift Test.swift
./.build/unlang --trace lesson.unlang
```

The suite runs 45 checks using its [archived inputs](tests/fixtures/). The example prints `6` and `0`. The trace also shows the discarded product `20`.

The lexer recognizes `*`, the parser builds a product of two numbers, and the evaluator uses `multipliedReportingOverflow(by:)` to check the result. At this stage an expression can be a sum or a single product. Lesson 12 (see `git show lesson-12:README.md`) adds expressions that use both operators.
