#!/bin/bash
set -eu

cd -- "$(dirname -- "$0")"
mkdir -p .build
work=$(mktemp -d .build/unlang-tests.XXXXXX)
trap 'rm -rf -- "$work"' EXIT

swiftc Unlang.swift -o "$work/unlang"

checked=0
failed=0

check() {
    local name=$1 expected_status=$2 expected_stdout=$3 expected_stderr=$4
    shift 4
    local status=0 passed=1

    "$work/unlang" "$@" > "$work/stdout" 2> "$work/stderr" || status=$?
    printf '%s' "$expected_stdout" > "$work/expected.stdout"
    printf '%s' "$expected_stderr" > "$work/expected.stderr"

    if [[ "$status" -ne "$expected_status" ]]; then
        printf '%s: expected exit status %s, got %s\n' "$name" "$expected_status" "$status" >&2
        passed=0
    fi
    if ! cmp -s "$work/expected.stdout" "$work/stdout"; then
        printf '%s: stdout differs\n' "$name" >&2
        diff -u "$work/expected.stdout" "$work/stdout" >&2 || true
        passed=0
    fi
    if [[ "$expected_stderr" == 'any error message' ]]; then
        # macOS can localize file errors, so check only that stderr has a message.
        if [[ ! -s "$work/stderr" ]]; then
            printf '%s: expected an error message on stderr\n' "$name" >&2
            passed=0
        fi
    elif ! cmp -s "$work/expected.stderr" "$work/stderr"; then
        printf '%s: stderr differs\n' "$name" >&2
        diff -u "$work/expected.stderr" "$work/stderr" >&2 || true
        passed=0
    fi

    checked=$((checked + 1))
    if [[ "$passed" -eq 0 ]]; then
        failed=$((failed + 1))
    fi
}

check 'Lesson 1' 0 $'5\n5\n' '' tests/fixtures/lesson-01.unlang
check 'Lesson 2' 0 $'5\n\n7\n' '' tests/fixtures/lesson-02.unlang
check 'Lesson 3' 0 $'5\n\n7\n' '' tests/fixtures/lesson-03.unlang
check 'Lesson 4 alpha' 0 $'5\n7\n' '' tests/fixtures/lesson-04alpha.unlang
check 'Lesson 4' 0 $'5\n' '' tests/fixtures/lesson-04.unlang
check 'Lesson 5' 0 $'5\n' '' tests/fixtures/lesson-05.unlang

# Generate these files so line endings and the last byte are explicit.
: > "$work/empty.unlang"
printf ':: a comment\r\n\t0\t+\t0\t->\tprint\r\n\r\nprint\r\n9 -> print' > "$work/line endings.unlang"
printf '%s' '7 -> print:: zażółć gęślą jaźń' > "$work/comment-at-eof.unlang"

check 'empty file' 0 '' '' "$work/empty.unlang"
check 'comment-only file' 0 '' '' tests/fixtures/comment-only.unlang
check 'CRLF, tabs, blank lines and zero addition' 0 $'0\n\n9\n' '' "$work/line endings.unlang"
check 'inline Unicode comment without final newline' 0 $'7\n' '' "$work/comment-at-eof.unlang"
check 'discarded literal and sum' 0 '' '' tests/fixtures/discard.unlang

check 'largest literal and sum' 0 $'9223372036854775807\n9223372036854775807\n' '' tests/fixtures/integer-limit.unlang
check 'oversized literal' 1 '' \
    $'Line 1: Number \'9223372036854775808\' is too large. The maximum is 9223372036854775807.\n' \
    tests/fixtures/oversized-literal.unlang
check 'discarded sum overflows and stops execution' 1 $'7\n' \
    $'Line 4: Sum of 9223372036854775807 and 1 is too large. The maximum is 9223372036854775807.\n' \
    tests/fixtures/discarded-overflow.unlang

check 'missing operand prevents all execution' 1 '' \
    $'Line 4: Expected a number after \'+\'.\n' tests/fixtures/missing-operand.unlang
check 'unknown word prevents all execution' 1 '' \
    $'Line 4: Unknown word \'echo\'.\n' tests/fixtures/unknown-word.unlang
check 'broken arrow' 1 '' \
    $'Line 1: Expected \'>\' immediately after \'-\'.\n' tests/fixtures/broken-arrow.unlang
check 'missing print after arrow' 1 '' \
    $'Line 1: Expected \'print\' after \'->\'.\n' tests/fixtures/missing-print.unlang
check 'single colon' 1 '' \
    $'Line 1: Expected \':\' immediately after \':\' to start a comment.\n' tests/fixtures/single-colon.unlang
check 'chained addition' 1 '' \
    $'Line 1: Unexpected plus after the expression. Expected \'-> print\' or end of line.\n' \
    tests/fixtures/chained-addition.unlang

check 'no source argument' 1 '' $'Usage: unlang <source-file>\n'
check 'too many source arguments' 1 '' $'Usage: unlang <source-file>\n' tests/fixtures/lesson-01.unlang tests/fixtures/lesson-02.unlang
check 'missing source file' 1 '' 'any error message' "$work/missing.unlang"

if [[ "$failed" -ne 0 ]]; then
    printf '%s of %s tests failed.\n' "$failed" "$checked" >&2
    exit 1
fi

mv -f "$work/unlang" .build/unlang
printf 'All %s tests passed.\n' "$checked"
