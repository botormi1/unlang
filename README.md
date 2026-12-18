# Lesson 6 — Swift regression tests

From this folder, run:

```sh
swift Test.swift
./.build/unlang lesson.unlang
```

The suite builds this snapshot and runs 23 checks using its [archived inputs](tests/fixtures/). It checks standard output, standard error, and exit status separately. The example prints `9223372036854775807`, the largest supported integer. The original Bash runner (see `git show lesson-06-bash:README.md`) has its own snapshot.

Compare the [discarded overflow fixture](tests/fixtures/discarded-overflow.unlang) with its case in [Test.swift](Test.swift). That input prints `7`, reports an overflow on line 4, and exits with status `1` before reaching the last print instruction. The [missing operand fixture](tests/fixtures/missing-operand.unlang) starts with the same `7 -> print` instruction and produces empty stdout because parsing fails before execution begins.
