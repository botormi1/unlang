# Lesson 1 — From source text to tokens

This folder contains the Swift source and sample program as they stood at the end of lesson 1. From this folder, run:

```sh
swift Unlang.swift lesson.unlang
```

This lesson builds the tokenizer, also called a lexer. It reads the Unlang text `5 -> print` and recognizes a number, an arrow, and the keyword `print`. If the line ends with a newline, the tokenizer records that too. In lesson 2, the parser will decide how those tokens fit together into an instruction. For now, the output shows the tokens so we can inspect them.

## `Token` describes the pieces Unlang recognizes

`Token` is a Swift `enum`. Each case represents one kind of token. `.plus`, `.arrow`, `.printKeyword`, and `.newline` each tell us everything we need just by naming their kind. `.number(String)` also carries the digits as text, so `.number("5")` and `.number("123")` are the same kind of token with different contents. Keeping the original digits lets Unlang recognize a number here and deal with its numeric value and range later.

`CustomStringConvertible` tells Swift how to display a token. When the Swift code calls `print(token)`, it uses the token’s `description`. The pattern `.number(let digits)` matches the `.number` case and gives the stored string the name `digits`, so the description can display `number(123)`.

## `tokenize` walks through the file

`tokenize(_:)` takes the source as a `String` and returns an array of `Token` values. The `throws` in its signature means it can also report an error. Inside the function, `characters` holds the source as an array, `tokens` collects the results, `index` points to the next character to read, and `line` tracks the source line for errors.

Each trip through the loop reads one character and moves `index` forward. `start` remembers where that character was. A simple token such as `+` needs only that one character. A number or word may need several, so its branch moves `index` farther and takes the characters from `start` up to, but excluding, `index`. For example, in `123+5`, the scanner reads runs of digits `123` and `5` with a `plus` token between them. The word branch reads the whole word and checks whether it is `print`, so `print5` gives an unknown-word error.

### What `case let … where` means

```swift
case let digit where digit.isASCII && digit.isNumber:
```

Read this as “call the current character `digit`, then take this branch if it’s an ASCII numeral.” `let` gives the matched character a local name. `where` supplies the test that lets one branch handle all ten digits. For `7`, `digit` is `"7"` and the test passes. For `p`, the test fails and Swift tries the next branch, which checks for a letter. This uses the same idea as `.number(let digits)`: give something from a match a name so you can work with it.

### When spaces matter

The space and tab branch skips whitespace as the loop encounters it between tokens. When the loop reads `-`, it enters the arrow branch and looks at the very next character. It can produce one `.arrow` token only if that character is `>`. That is why `2+3  ->  print` works and `2+3 - > print` gives an error. The scanner has to know which characters can form a token together.

The digit branch follows the same principle. `12` gives one number token, while `1 2` gives two. The lexer recognizes both numbers in `1 2`. Deciding whether they form a valid instruction is the parser’s job. A newline is also kept as a token because lines will separate instructions in Unlang.

## Errors and the command line

`LexerError` carries a line number and a message. It describes problems such as an incomplete arrow or an unknown character. The code at the bottom is the command-line entry point. It checks that you supplied one source file, reads the file as UTF-8 using Foundation, and calls `tokenize`. It then uses Swift’s `print` to display the token list. If the file read or tokenization fails, the `catch` block writes the message to the terminal’s error stream and exits with a failure status.

## Try it

- In a copy of the sample, change `5 -> print` to `5->print`. The token list stays the same.
- Change it to `5 - > print`. Predict the error, then check the line number.
- Try `12` and `1 2` and count how many number tokens each produces.

The Lesson 2 snapshot (see `git show lesson-02:README.md`) uses these tokens to build and run instructions.
