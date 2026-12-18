# Lesson 4 — Comments after instructions

Run this archived lesson from its folder:

```sh
swift Unlang.swift lesson.unlang
```

The sample contains both comment forms and prints `5`:

```text
:: Add two numbers
2 + 3 -> print  :: Displays 5
```

## What changed from 4alpha

In lesson 4alpha (see `git show lesson-04alpha:README.md`), the lexer checked `tokens.last` before skipping a comment. Only `nil` or `.newline` passed that check, so `::` had to be the first thing on the line apart from indentation. Lesson 4 removes that check. The lexer still requires two adjacent colons, skips the comment text, and leaves the line break for the next time around the loop. Spaces before `::` are optional.

That’s the only Swift change. The parser sees the same instruction tokens with or without a trailing comment. In `2 + :: missing operand`, for example, the lexer leaves the `number(2)` and `plus` tokens. The parser still reports `Expected a number after '+'.`

## Try it

In a copy of the sample, add `7 + -> print` on line 3. Unlang should report the missing operand on line 3 before it prints anything. This shows that skipping comment text preserves line numbers and that the whole file still has to parse before it runs.
