# Lesson 2 — From tokens to instructions

Run the archived lesson from this folder:

```sh
swift Unlang.swift lesson.unlang
```

It prints `5`, then a blank line, then `7`. Lesson 1 showed you the tokens. This lesson takes those tokens, checks whether they form instructions, and carries out those instructions. See the lesson 1 walkthrough (see `git show lesson-01:README.md`) for how the tokenizer works.

## `Instruction` gives each valid line a meaning

The tokenizer still sees `5 -> print` as three pieces: `number(5)`, `arrow`, and `print`. The parser turns those pieces into a single Swift value, `.printNumber("5")`. That value describes what to do. We use a Swift `enum` again because there are only three possibilities at this stage.

| Unlang line | Swift instruction | What execution does |
| --- | --- | --- |
| `5 -> print` | `.printNumber("5")` | Prints `5` and a newline |
| `print` | `.printBlankLine` | Prints a newline |
| `5` | `.discardNumber("5")` | Moves to the next line without printing |

For this lesson, a number still carries its original digits as a Swift `String`. In lesson 3, we'll give those digits a numeric value so the interpreter can add numbers and check their range.

## `parse` checks one line at a time

The parser splits the tokens at `.newline`. It keeps the empty pieces in that split so there is still a one-to-one match with source line numbers. Then it skips empty lines when looking for instructions. If line 2 is blank and line 3 has an error, the report still says line 3.

For each line, `remaining` starts as the tokens on that line. `popFirst()` takes the next token off the front and gives it back to us. Moving through `5 -> print`, the parser finds a number first, then verifies that the following tokens are an arrow and `print`. Once it has a complete instruction, it checks for leftover tokens before adding the instruction to the list.

```swift
guard case .printKeyword? = remaining.popFirst() else {
    throw SourceError(line: line, message: "Expected 'print' after '->'.")
}
```

`popFirst()` returns an optional because the line might have ended already. The `?` in the pattern means “match a token that exists and is `.printKeyword`.” A missing token or a different token goes to the `else` branch.

## Why `1 2 + 3` now fails

The lexer can recognize every token in `1 2 + 3`. The parser reads `1` as the beginning of an instruction, then reaches `2`. In this lesson, the line could end after `1` or continue with `-> print`. The second number fits neither form, so the error points to that token. Addition is the next lesson, and even with addition the two adjacent numbers will need an operator between them.

Both stages now use the name `SourceError`. The message still includes the source line. The lexer reports problems recognizing the pieces, and the parser reports problems putting the pieces together.

## `execute` runs only after the whole file parses

At the bottom of the Swift file, the command-line code now calls `tokenize`, then `parse`, then `execute`. `parse` has to return the complete instruction list before `execute` starts. `execute` walks that list from top to bottom and uses a Swift `switch` to do each instruction’s work. It can use the parsed instruction directly without inspecting the arrow or the keyword again.

Try this in a copy of the sample:

```text
5 -> print

1 2 + 3 -> print
```

You should get an error on line 3, and the `5` should never appear as program output. Then replace the last line with `7 -> print` and run it again. The blank source line is skipped, so `5` and `7` print on consecutive lines. A bare `print` on line 2 would put a blank line between them.
