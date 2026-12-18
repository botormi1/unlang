# Lessons 09–12

## What we wanted

Grow the expression grammar in small steps and keep earlier programs working.

## How the plan evolved

1. **Lesson 09** let addition repeat and checked each intermediate sum for overflow.
2. **Lesson 10** let a leading `-> print` continue the immediately preceding expression. Indentation made examples readable and carried no grammatical meaning. A separate `print` still produced a blank line.
3. **Lesson 11** added a single multiplication with overflow checks.
4. **Lesson 12** gave multiplication precedence over addition. Examples such as `2 + 3 * 4` and `2 * 3 + 4` made the effect easy to see.

Based on *Unlang Lessons 9–12*. The REPL came up as a future idea. This group also established the habit of verifying an installed build after each lesson.
