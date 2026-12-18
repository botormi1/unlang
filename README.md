# Unlang

## Current lesson · 22 — Point to the source of an error

Run `unlang examples/missing-operand.unlang` on [this broken expression](examples/missing-operand.unlang).

```text
Error: Expected a number or '(' after '+', but found '.'.
 --> examples/missing-operand.unlang:1:5
  |
1 | 2 + .
  |     ^
  = Try replacing the marked character with a number, such as 3.
```

The tokenizer records the dot at column 5. The parser knows it comes after `+`, where the expression needs another value. Try `2 + .`, `2 + |`, and `2 +` at the prompt to see how the error changes. The [language reference](SPEC.md#when-a-script-fails) explains the caret and location.

## Run Unlang

Run `unlang` in a terminal to open the prompt. Type `2 + 3` and press Enter once to see `5`.

```text
Unlang. Type .quit to exit.
> 2 + 3
5
> 2 + 3 | print
5
```

To enter more than one source line, press Shift+Enter if your terminal sends it as a distinct key. Use **Control-J** if Shift+Enter submits the entry. The continuation prompt is `.`. Press Enter to run everything you've entered.

```text
> (2 + 3) * 4
.   | print
20
```

Each arithmetic expression fits on one source line, and `| print` may start the next line. Use Left and Right to edit and Up and Down to browse the session history. Terminals with bracketed paste insert multiple lines together so you can review them before pressing Enter.

Press Control-C once to erase the source line under the cursor and move to the start of that line. Press it again before typing or moving the cursor to erase the entire entry in place. Type `.quit` as its own entry and press Enter to exit, or press Control-D from an empty prompt.

Run [the example](script.unlang) with `unlang script.unlang` or `unlang - < script.unlang`. Both print `5`, `20`, and `7`. Script mode prints only explicit `print` output and returns a failure status if reading or running the script fails.

From the project root on macOS, build and run the regression checks with `swift tests/RunTests.swift`. Try the resulting prompt with `./.build/unlang`.

The current interpreter expects `|`. To run an older script with the current command, change each print arrow from `->` to `|`. The tags for Lessons 1–16 contain the interpreters and syntax used at those stages.

## Install the command and VS Code highlighting

```sh
./scripts/build-and-install.sh
```

The installer runs the suite, including an interactive terminal check. It installs the tested executable in `~/.local/bin`, checks `script.unlang` in both file and standard input mode, and verifies the diagnostic example. It also refreshes the [Unlang extension](vscode-extension/) if the installed copy differs. The extension step uses VS Code and Node.js. Packaging an update requires Node.js 22 or newer and npm.

If your shell cannot find `unlang`, add the following line to `~/.zshrc` and open a new terminal.

```sh
export PATH="$HOME/.local/bin:$PATH"
```

From the project root, run `unlang script.unlang`. You can run it from another directory by giving it the path to a source file. Open `script.unlang` in VS Code to see the highlighting for numbers, arithmetic operators, the pipe, `print`, and `::` comments.

## Earlier lessons

Unlang 0.2.0 brings together the pipe syntax and the terminal REPL. The `lesson-20` and `v0.2.0` tags point to the release commit. Lesson 19 introduced Git checkpoints, and the `lesson-19` tag names that stage in the reconstructed history. Build output, Finder metadata, dependency folders, and packaged VS Code extensions are ignored.

```sh
git status --short
git log -1 --oneline --decorate
git show lesson-19:README.md
git verify-commit lesson-19
```

`git status` shows local changes. `git log` shows the latest commit and its tag. `git show` reads a file from the tagged checkpoint. `git verify-commit` verifies its OpenPGP signature when the signer's public key is available.

The lesson tags point to runnable checkpoints. Earlier commits were reconstructed from saved snapshots. They use the dates on which the commits were made. Each checkpoint's README explains how to build and run that version.

```sh
git tag --list 'lesson-*'
git show lesson-10:README.md
git worktree add --detach ../unlang-lesson-10 lesson-10
```

A separate worktree lets you explore an earlier lesson while keeping your current files in place. The intermediate stages have their own tags, `lesson-04alpha` and `lesson-06-bash`.

## Planning notes

- [Lessons 01–04](plans/lessons-01-04.md)
- [Lessons 05–08](plans/lessons-05-08.md)
- [Lessons 09–12](plans/lessons-09-12.md)
- [Lessons 13–16](plans/lessons-13-16.md)
- [Lessons 17–20](plans/lessons-17-20.md)
