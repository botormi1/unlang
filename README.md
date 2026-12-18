# Lesson 14 — Subtraction

From this folder, run the archived suite and example.

```sh
swift tests/RunTests.swift
./.build/unlang --trace lesson.unlang
```

The suite runs 53 checks using [its own fixtures](tests/fixtures/) and `lesson.unlang`. The example prints `7`, `-2`, `10`, and `5`.

In [Unlang.swift](Unlang.swift), the lexer reads `->` as one token and a `-` on its own as subtraction. The parser stores each `+` or `-` together with the term that follows it. The evaluator finishes each term’s multiplication before applying its operator to the running total. Addition and subtraction have the same precedence, so `10 - 3 - 2` is evaluated as `7 - 2`.

Subtraction can produce negative results. Write `0 - 5` to get `-5`. Each subtraction checks the result against the signed `Int64` range. The suite checks that the minimum value prints successfully and that subtracting one more reports an error.

The snapshot includes the [VS Code extension](vscode-extension/) and the [installer](scripts/build-and-install.sh). The commands above build locally. Run `./scripts/build-and-install.sh` from this folder to install the archived command in `~/.local/bin` and refresh the local Unlang extension.
