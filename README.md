# Lesson 3 — From an expression to a value

Run the archived lesson from this folder:

```sh
swift Unlang.swift lesson.unlang
```

You’ll see `5`, a blank line, then `7`. The sample also contains `10 + 20`, which calculates `30` and discards it. The lesson 2 walkthrough (see `git show lesson-02:README.md`) covers how the parser groups tokens into instructions.

## An expression describes how to get a value

The new Swift `Expression` enum has two cases: `.number(String)` for one number and `.addition(String, String)` for two numbers joined by `+`. The tokenizer already knew about `+`. This lesson teaches the parser what the token means between two numbers.

| Unlang source | Expression the parser builds | Instruction that uses it |
| --- | --- | --- |
| `7 -> print` | `.number("7")` | `.printValue` |
| `2 + 3 -> print` | `.addition("2", "3")` | `.printValue` |
| `2 + 3` | `.addition("2", "3")` | `.discardValue` |

Notice that the last two lines contain the same expression. The instruction decides what happens to the value after it is calculated. Bare `print` still uses `.printBlankLine` because there is no expression to evaluate.

## The parser looks for one `+`

After reading the first number, `parse` peeks at `remaining.first`. If the next token is `.plus`, it consumes the `+` and expects one more number. Otherwise, the first number is the whole expression. Once the expression is complete, the line can end or continue with `-> print`. That’s why `2 + 3 + 4` still gives a syntax error. A second `+` is outside the expression shape this parser knows.

The parser still stores the digits as text. It now also stores each instruction’s original line number in a `LocatedInstruction`. This lets the evaluator report where a number problem happened, even after the parser has skipped blank lines.

## The evaluator calculates and checks the result

`evaluate` turns an `Expression` into a Swift `Int64`. Its local `readNumber` function calls `Int64(digits)`. This returns an optional. If the digits describe a number that fits, the optional contains the value. If the digits are too large, it returns `nil` and `readNumber` throws a `SourceError`. The largest supported value is `9223372036854775807`.

In an addition, both operands can fit even when their sum is too large. This call gives Swift two answers:

```swift
let (sum, overflow) = left.addingReportingOverflow(right)
```

`sum` is the value we can use if `overflow` is `false`. If `overflow` is `true`, `evaluate` throws an error instead of using that value. The check gives Unlang a chance to report the problem without crashing the Swift process.

`execute` calls `evaluate` for both `.printValue` and `.discardValue`. With `.discardValue`, `_ = try evaluate(...)` means “calculate it and throw away the result.” The `try` still matters. A silent line can fail if the calculation overflows.

## Try a syntax error and an evaluation error

In a copy of the sample, try these two files separately:

```text
5 -> print
7 + -> print
```

```text
5 -> print
9223372036854775807 + 1
```

In the first file, `parse` finds the missing operand on line 2 and execution never starts. In the second, both lines have valid syntax. You see `5` before the evaluator reaches line 2 and reports the overflow.
