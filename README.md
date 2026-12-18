# Lesson 12 — Operator precedence

From this folder, run the archived suite and example.

```sh
swift Test.swift
./.build/unlang --trace lesson.unlang
```

The suite runs 48 checks using its [archived inputs](tests/fixtures/). The example prints `14`, `10`, `26`, and `11`.

The parser groups each number or two-number product into a term. In `2 + 3 * 4`, it reads `2` as one term and `3 * 4` as the next. The evaluator computes `3 * 4` before adding it to `2`, so the result is `14`. Each term in this snapshot can contain one `*`. Lesson 13 (see `git show lesson-13:README.md`) adds chained multiplication.

The snapshot also includes the [VS Code extension](vscode-unlang/) and the [installer](build-and-install) from this stage. The commands above build locally. Running the installer replaces your installed Unlang command and updates the VS Code extension to the archived version.
