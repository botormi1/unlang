# Lesson 16 — Parentheses

From this folder, run the archived suite and example.

```sh
swift tests/RunTests.swift
./.build/unlang --trace lesson.unlang
```

The suite runs 65 checks using [its own fixtures](tests/fixtures/) and `lesson.unlang`. The example prints `14`, `20`, `12`, `-3`, and `8`.

In [Unlang.swift](Unlang.swift), a factor can be a number or a grouped expression. On `(`, `parseFactor` calls `parseExpression` to read the group and then consumes `)`. The evaluator gets the group’s value before it applies an operator outside that group. So `(2 + 3) * 4` evaluates to `5 * 4`.

Groups can nest up to 256 levels, and each expression fits on one source line. The print arrow can still go on the next line. A group may produce a negative value, so division also checks for overflow when dividing the smallest `Int64` by `-1`.

The snapshot includes the [VS Code extension](vscode-extension/) and the [installer](scripts/build-and-install.sh). The commands above build locally. Run `./scripts/build-and-install.sh` from this folder to install the archived command in `~/.local/bin` and refresh the local Unlang extension.
