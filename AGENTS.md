# Unlang lessons

Work one lesson at a time. Finish and verify the current lesson, then pause. Begin the next lesson only on an explicit request to start it.

Before marking a lesson complete, save a self-contained snapshot in `lessons/NN-topic/`. Capture the interpreter and any tooling as they stood at the end of that lesson. Include a `README.md` with instructions and keep `lesson.unlang` as the only top-level Unlang example in the snapshot. If the lesson has tests, include its runner and put the inputs it used at that point in the snapshot's own `tests/fixtures/`. Copy any earlier examples the tests need into that folder. Run the archived example and any archived tests from the snapshot.

Before marking any lesson complete, run `swift tests/RunTests.swift` from the project root after the final changes. The full suite must pass, including for lessons that only change tooling or documentation.

After the suite passes, install the tested executable with `install -m 755 .build/unlang "$HOME/.local/bin/unlang"`. Run the installed `unlang` command on the current lesson’s example and check the expected result before marking the lesson complete.

Use `./scripts/build-and-install.sh` to run those steps and refresh the local VS Code extension. Keep the command’s example and expected output current as lessons progress. When a lesson changes the language’s syntax, update the grammar in `vscode-extension/syntaxes` and verify its highlighting with the lesson example.
