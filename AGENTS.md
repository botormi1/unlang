# Unlang lessons

Work one lesson at a time. Finish and verify the current lesson, then pause. Begin the next lesson only when the project owner explicitly asks to start it.

Before marking any lesson complete, run `swift Test.swift` from the project root after the final changes. The full suite must pass, including for lessons that only change tooling or documentation.

After the suite passes, install the tested executable with `install -m 755 .build/unlang "$HOME/.local/bin/unlang"`. Run the installed `unlang` command on the current lesson’s example and check the expected result before marking the lesson complete.
