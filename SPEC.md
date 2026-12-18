# Unlang language reference

This reference describes the language as it works in Lesson 22. Try [the arithmetic example](script.unlang) with `unlang script.unlang`.

```unlang
2 + 3 | print :: Send the sum to print.
(2 + 3) * 4
  | print :: The pipe can start the next line.
10-3|print :: Spaces around the pipe are optional.
```

The script prints `5`, `20`, and `7`, one number per line. Unlang reads the digits and symbols, groups them into expressions and instructions, then runs the instructions in order.

## Source lines

- Source files and standard input use UTF-8. Line endings can be LF, CRLF, or CR. The final line can end at the end of the input.
- Spaces and tabs may separate tokens. Indentation is optional.
- `::` starts a comment that continues to the end of the line. Empty and comment-only lines are skipped as instructions.
- An arithmetic expression takes one source line, including any parentheses. Its `| print` may follow it on the same line or start the very next source line. An empty or comment-only line between them breaks that continuation.
- `print` is the only word in the language and is case-sensitive.

## Numbers and arithmetic

Write integer literals with one or more ASCII digits (`0` through `9`). The largest literal is `9223372036854775807`. A subtraction such as `0 - 5` can produce a negative value. A leading minus, as in `-5`, is a syntax error in Lesson 22.

| Form | What it does |
| --- | --- |
| `(expression)` | Calculate the grouped expression first. Parentheses can nest up to 256 levels. |
| `*` and `/` | Multiply and divide before addition and subtraction. Integer division rounds toward zero. |
| `+` and `-` | Add and subtract. |

Operators at the same precedence are evaluated from left to right. For example, `20 / 5 * 2` gives `8`, and `10 - 3 - 2` gives `5`.

```unlang
2 + 3 * 4 | print
(2 + 3) * 4 | print
(0 - 7) / 2 | print
```

This prints `14`, `20`, and `-3`. Values use signed 64-bit integers, from `-9223372036854775808` to `9223372036854775807`. Each operation checks its result. For example, `9223372036854775807 + 1 - 1` fails at the addition even though the final mathematical result would fit. Division by zero and integer literals above the maximum also fail during evaluation.

## Printing and interactive input

| Input | In a script | At the interactive prompt |
| --- | --- | --- |
| `2 + 3` | Evaluates the expression and discards the result. | Evaluates the expression and displays `5`. |
| `2 + 3` followed by `\| print` | Prints `5` once. | Prints `5` once. |
| `print` on its own line | Prints a blank line. | Prints a blank line. |

`| print` is a single print destination in this lesson. The form `5 | print | print` is a syntax error. A bare expression still runs in a script, so `1 / 0` fails even without `| print`.

Use `unlang path/to/script.unlang` to read a file or `unlang -` to read standard input through end of input. When standard input and output are terminals, bare `unlang` opens the interactive prompt. Enter runs the entry. Control-J adds a source line to the entry, and Shift+Enter can also do this on a compatible terminal. The prompt treats each submitted entry as a separate input. Submit `.quit` on its own to exit.

`--trace` before a file path or `-` reports executed instructions to standard error. Printed values still go to standard output.

## When a script fails

Run `unlang examples/missing-operand.unlang` to see how Unlang reports the unexpected `.` in `2 + .`.

```text
Error: Expected a number or '(' after '+', but found '.'.
 --> examples/missing-operand.unlang:1:5
  |
1 | 2 + .
  |     ^
  = Try replacing the marked character with a number, such as 3.
```

The message comes first, followed by the source name, line, and column. The caret marks the unexpected input or where to insert missing input. For example, `2 +` reports that it found the end of the line. A missing value before a comment is marked at the start of the comment. Lines and columns start at 1. Columns count Swift `Character` values. A tab counts as one source column and displays as four spaces in the excerpt.

File diagnostics use the path passed to `unlang`. Standard input diagnostics use `<stdin>`, and the prompt uses `<repl>` with line numbers relative to the current entry. The parser reports the first syntax error in source order, including unexpected characters. Invisible characters are identified by Unicode code point, such as `U+00A0` for a no-break space. Arithmetic errors point to the operator that failed, or to the entire literal if it is out of range.

Unlang tokenizes and parses the entire script before executing an instruction. Compare these two scripts by running them separately.

```unlang
2 + 3 | print
7 +
```

The missing operand is a syntax error. Standard output is empty because execution never starts.

```unlang
2 + 3 | print
7 / 0 | print
9 | print
```

This script parses successfully. Execution prints `5`, then stops at the division by zero. The `5` stays on standard output, and the final line never runs. Both scripts report their error to standard error and exit with a failure status.
