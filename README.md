# Lesson 4alpha — Comments on their own lines

Run the archived lesson from this folder:

```sh
swift Unlang.swift lesson.unlang
```

The sample prints `5` and `7` on consecutive lines. The two `::` lines are comments, and either can be indented with spaces or tabs. In 4alpha, a comment must be the first thing on its line apart from indentation.

## Follow the new `case ":"` in `tokenize`

1. **Look for the second colon.** By the time this branch runs, `index` points just after the first `:`. The `guard` checks that the next character is also `:`, just like the arrow branch checks for `>` immediately after `-`. A lone `:` or `: :` gives an error.
2. **Check where the comment starts.** `tokens.last` is either the last token the lexer added or `nil`. If it’s `nil`, the lexer has emitted nothing yet. If it’s `.newline`, the lexer has emitted nothing on the current line. Both are valid places for `::`. Leading spaces and tabs don’t change the last token because the tokenizer skips them.
3. **Skip the comment text.** The lexer moves past the second colon and advances `index` until it reaches a line break or the end of the source. It emits no token for the comment. On the next trip through the outer loop, the existing newline branch emits `.newline` and updates the line number. The parser sees an empty line and moves on.

That’s the whole change. The parser and evaluator work as they did in lesson 3 (see `git show lesson-03:README.md`).

## Try one small change

In a copy of the sample, move the first comment onto the same line as `2 + 3 -> print`. Run it again. The lexer now finds `print` as the last token when it reaches `::`, so it reports `A comment must start on its own line.` Lesson 4 will relax that placement rule.
