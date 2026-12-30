# Unlang lessons

Work one lesson at a time. Finish and verify the current lesson, then pause. Begin the next lesson only on an explicit request to start it.

Earlier lessons have runnable Git checkpoints. Save each verified lesson as a Git commit and tag it `lesson-NN`. Check that the tag points to the tested commit and that the working tree is clean before marking the lesson complete.

Before marking any lesson complete, run `swift tests/RunTests.swift` from the project root after the final changes. The full suite must pass, including for lessons that only change tooling or documentation.

After the suite passes, install the tested executable with `install -m 755 .build/unlang "$HOME/.local/bin/unlang"`. Run the installed `unlang` command on the current lesson’s example and check the expected result before marking the lesson complete.

Use `./scripts/build-and-install.sh` to run those steps and refresh the local VS Code extension. Keep the command’s example and expected output current as lessons progress. When a lesson changes the language’s syntax, update the grammar in `vscode-extension/syntaxes` and verify its highlighting with the lesson example.

For collaborative commits with Codex, include `Co-authored-by: Codex <noreply@openai.com>` in the commit message.
