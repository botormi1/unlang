# Lesson 9 — Chained addition

From this folder, run the archived suite and example.

```sh
swift Test.swift
./.build/unlang --trace lesson.unlang
```

The suite runs 38 checks using its [archived inputs](tests/fixtures/). The example prints `9`. The trace also shows the discarded sum `10`.

The parser reads the first number, then uses a `while` loop to read one more number after each `+`. The evaluator adds from left to right. For `2 + 3 + 4`, the running total goes from `2` to `5` to `9`. Each step checks for `Int64` overflow.
