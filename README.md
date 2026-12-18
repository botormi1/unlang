# Lesson 17 — Pipe and archive

Unlang now uses `|` to send a value to `print`. The lesson also moves earlier snapshots into `archive/` and renames the active example to `script.unlang`.

From this folder, build and test the archived interpreter, then run [the example](script.unlang).

```sh
swift tests/RunTests.swift
./.build/unlang --trace script.unlang
```

The 67 checks use this snapshot's own [fixtures](tests/fixtures/). The example prints `5`, `20`, and `7`. The trace points to line 2 for the second result, where its expression starts.

In [Unlang.swift](Unlang.swift), `tokenize` turns one character into a `.pipe` token. The minus case now handles only subtraction. The parser looks for the pipe after an expression or at the very start of the next line. It then expects `print`. The expression and its destination still form one instruction. Update an older script by replacing its print arrows with pipes.

The snapshot includes its [VS Code extension](vscode-extension/) and [installer](scripts/build-and-install.sh). The commands above build locally. Running the installer from this folder also installs the archived command in `~/.local/bin` and refreshes the local highlighting.
