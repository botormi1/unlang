# Lesson 15 — Integer division

From this folder, run the archived suite and example.

```sh
swift tests/RunTests.swift
./.build/unlang --trace lesson.unlang
```

The suite runs 56 checks using [its own fixtures](tests/fixtures/) and `lesson.unlang`. The example prints `3`, `6`, `7`, `0`, and `6`.

In [Unlang.swift](Unlang.swift), `parseTerm` reads `*` and `/` in the same loop. For `7 / 2 * 2`, the evaluator divides first, drops the remainder, then multiplies `3` by `2`. A term is evaluated before it is added or subtracted, so `10 - 9 / 2` becomes `10 - 4`.

`0 / 5` gives `0`. `8 / 0` reports a division-by-zero error and stops execution, even on a line whose result would be discarded. A missing divisor is a syntax error caught before any instruction runs.

The snapshot includes the [VS Code extension](vscode-extension/) and the [installer](scripts/build-and-install.sh). The commands above build locally. Run `./scripts/build-and-install.sh` from this folder to install the archived command in `~/.local/bin` and refresh the local Unlang extension.
