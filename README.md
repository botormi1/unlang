# Lesson 18 — Multiline REPL

Build and test the archived interpreter from this folder, then open the prompt.

```sh
swift tests/RunTests.swift
./.build/unlang
```

Type `2 + 3` and press Enter once to see `5`. To put `| print` on the next line, press Shift+Enter where your terminal supports it or use Control-J. The prompt changes to `.` and Enter submits the full entry. An explicit `| print` displays its result once. Arithmetic expressions fit on one source line.

Left and Right move through the entry. Up and Down recall commands from this session. A terminal with bracketed paste lets you paste and review multiple lines before submitting.

Control-C erases the source line under the cursor and moves to the start of that line. Press Control-C a second time before typing or moving the cursor to erase the whole entry in place. The startup message shows how to exit. Submit `.quit` as its own entry, or press Control-D from an empty prompt.

[REPL.swift](REPL.swift) handles the terminal and editor. [Unlang.swift](Unlang.swift) reads scripts and contains the interpreter both modes call. The REPL asks the interpreter to display bare expressions. File and standard input modes print only when the script explicitly requests output.

Run [script.unlang](script.unlang) from a file or from standard input:

```sh
./.build/unlang script.unlang
./.build/unlang - < script.unlang
```

Both print `5`, `20`, and `7`. The 74 checks use this snapshot's own [fixtures](tests/fixtures/) and a test terminal. The snapshot also includes its [VS Code extension](vscode-extension/) and [installer](scripts/build-and-install.sh).
