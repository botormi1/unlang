# Lessons 13–16

## What we wanted

Finish a small, predictable integer expression language before tackling interactive input.

## How the plan evolved

1. **Lesson 13** reused the loop from addition to evaluate chains of multiplication, checking each step for overflow.
2. **Lesson 14** added binary subtraction at the same precedence as addition. Left-to-right evaluation makes `10 - 3 - 2` produce `5`.
3. **Lesson 15** added integer division at the same precedence as multiplication. Division truncates toward zero and reports division by zero.
4. **Lesson 16** made grouped expressions factors so parentheses could override precedence. The parser still reads each arithmetic expression from one source line.

Based on *The next four Unlang lessons*. Each lesson had a tested example and a runnable snapshot. The VS Code grammar tracked syntax changes so the examples could be read and edited comfortably.
