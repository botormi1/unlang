# Unlang release notes

## Unreleased

- Use `| print` to print an expression. Replace `->` with `|` when running an older script with the current interpreter.
- Run the current example with `unlang script.unlang`. Earlier lesson snapshots are in `archive/`.

## 0.1.0

First tested standalone release for macOS.

- Run source files with `unlang <source-file>` after building and installing the executable.
- Use `unlang --trace <source-file>` to see what each executed instruction did. The trace goes to stderr and includes values the program discards.
- Use `unlang --version` to print the installed version.
- Run `swift tests/RunTests.swift` to build and check the executable before installing it. The suite covers earlier lesson programs, output and line endings, syntax errors, integer limits, and command options.
