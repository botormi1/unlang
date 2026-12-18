# Lesson 5 — Standalone command

Build and run this snapshot from its folder:

```sh
swiftc Unlang.swift -o unlang
./unlang lesson.unlang
```

`swiftc` compiles `Unlang.swift` into the `unlang` executable. When you pass it `lesson.unlang`, the executable reads that file at run time, discards `1 + 2`, and prints `5`. You can inspect the previous example with `git show lesson-04:lesson.unlang`.
