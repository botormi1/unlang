# Lesson 8 — Version and release

From this folder, run:

```sh
swift Test.swift
./.build/unlang --version
./.build/unlang lesson.unlang
```

The suite runs 35 checks using its [archived inputs](tests/fixtures/). The command reports `unlang 0.1.0`, and the example prints `8`. See the archived [release notes](CHANGELOG.md).

The lesson number is a teaching step. The release version identifies the built command. When preparing a release from this version of the project, update the version in [Unlang.swift](Unlang.swift), the expected `--version` output in [Test.swift](Test.swift), and the release notes before running the suite.
