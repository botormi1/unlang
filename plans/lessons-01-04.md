# Lessons 01–04

## What we wanted

Build a tiny interpreter in Swift that we could follow from reading a file through printing an answer. We chose direct interpretation and a value-first line such as `2 + 3 -> print`. A bare expression evaluates and discards its value in a script. Bare `print` produces a blank line.

## How the plan evolved

1. **Lesson 01** made the tokenizer visible. Seeing the number, arrow, and keyword before running anything made it easier to learn what the lexer does.
2. **Lesson 02** taught the parser to turn tokens into instructions and run a simple print.
3. **Lesson 03** added one integer addition. The parser showed how an expression supplies the value to an instruction.
4. **Lesson 04alpha** introduced `::` comments on their own lines first. That split kept the explanation small and showed where the lexer handles comments.
5. **Lesson 04** let the same comment marker follow an instruction. Both forms preserve line breaks for diagnostics.

This summary reconstructs the early plan from the *Unlang Language Design* brief and the saved lessons. Later plans revisited the print arrow and interactive output.
