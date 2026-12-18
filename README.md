# Lesson 13 — Chained multiplication

From this folder, run the archived suite and example.

```sh
swift tests/RunTests.swift
./.build/unlang --trace lesson.unlang
```

The suite runs 50 checks with its [archived fixtures](tests/fixtures/) and `lesson.unlang`. The example prints `24`, `62`, and `84`.

In [Unlang.swift](Unlang.swift), `parseTerm` now collects a number after each `*`. For `2 * 3 * 4`, the evaluator starts at `2`, then multiplies by `3` and by `4`, checking each running product for overflow. In `2 + 3 * 4 * 5`, the entire product is one term. It evaluates to `60` before the addition brings the result to `62`.

The snapshot also includes the [VS Code extension](vscode-extension/) and the [installer](scripts/build-and-install.sh). The commands above build locally. Running `./scripts/build-and-install.sh` from this folder installs the archived executable in `~/.local/bin` and refreshes the local Unlang extension.
