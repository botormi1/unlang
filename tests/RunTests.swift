import Darwin
import Foundation

enum ExpectedError {
    case exact(String)
    case nonEmpty
}

struct TestCase {
    let name: String
    let arguments: [String]
    var status: Int32 = 0
    var stdout = ""
    var stderr: ExpectedError = .exact("")
}

struct CommandResult {
    let status: Int32
    let stdout: Data
    let stderr: Data
}

func run(_ executable: URL, arguments: [String], in project: URL, capturingIn work: URL) throws -> CommandResult {
    // Files let the child write to both streams without filling a pipe while we wait.
    let outputURL = work.appendingPathComponent("stdout")
    let errorURL = work.appendingPathComponent("stderr")
    try Data().write(to: outputURL)
    try Data().write(to: errorURL)

    let output = try FileHandle(forWritingTo: outputURL)
    defer { output.closeFile() }
    let errors = try FileHandle(forWritingTo: errorURL)
    defer { errors.closeFile() }

    let process = Process()
    process.executableURL = executable
    process.arguments = arguments
    process.currentDirectoryURL = project
    process.standardOutput = output
    process.standardError = errors
    try process.run()
    process.waitUntilExit()

    var status = process.terminationStatus
    if process.terminationReason == .uncaughtSignal {
        status += 128
    }
    return try CommandResult(status: status, stdout: Data(contentsOf: outputURL), stderr: Data(contentsOf: errorURL))
}

func report(_ message: String) {
    FileHandle.standardError.write(Data(message.utf8))
}

func compare(_ stream: String, actual: Data, expected: String, caseName: String) -> Bool {
    guard actual == Data(expected.utf8) else {
        let actualText = String(decoding: actual, as: UTF8.self)
        report("""
            \(caseName): \(stream) differs
              Expected \(String(reflecting: expected))
              Actual   \(String(reflecting: actualText))

            """)
        return false
    }
    return true
}

func check(_ test: TestCase, result: CommandResult) -> Bool {
    let statusMatches = result.status == test.status
    if !statusMatches {
        report("\(test.name): expected exit status \(test.status), got \(result.status)\n")
    }

    let stdoutMatches = compare("stdout", actual: result.stdout, expected: test.stdout, caseName: test.name)
    let stderrMatches: Bool
    switch test.stderr {
    case .exact(let expected):
        stderrMatches = compare("stderr", actual: result.stderr, expected: expected, caseName: test.name)
    case .nonEmpty:
        stderrMatches = !result.stderr.isEmpty
        if !stderrMatches {
            report("\(test.name): expected an error message on stderr\n")
        }
    }
    return statusMatches && stdoutMatches && stderrMatches
}

func testCases(in work: URL) throws -> [TestCase] {
    // Write these fixtures here to control line endings and the last byte.
    let empty = work.appendingPathComponent("empty.unlang")
    let lineEndings = work.appendingPathComponent("line endings.unlang")
    let commentAtEOF = work.appendingPathComponent("comment-at-eof.unlang")
    try Data().write(to: empty)
    try Data(":: a comment\r\n\t0\t+\t0\t|\tprint\r\n\r\nprint\r\n9 | print".utf8).write(to: lineEndings)
    try Data("7 | print:: zażółć gęślą jaźń".utf8).write(to: commentAtEOF)

    let usage = ExpectedError.exact("Usage: unlang [--trace] <source-file>\n       unlang --version\n")

    return [
        TestCase(name: "Lesson 1", arguments: ["tests/fixtures/lesson-01.unlang"], stdout: "5\n5\n"),
        TestCase(name: "Lesson 2", arguments: ["tests/fixtures/lesson-02.unlang"], stdout: "5\n\n7\n"),
        TestCase(name: "Lesson 3", arguments: ["tests/fixtures/lesson-03.unlang"], stdout: "5\n\n7\n"),
        TestCase(name: "Lesson 4 alpha", arguments: ["tests/fixtures/lesson-04alpha.unlang"], stdout: "5\n7\n"),
        TestCase(name: "Lesson 4", arguments: ["tests/fixtures/lesson-04.unlang"], stdout: "5\n"),
        TestCase(name: "Lesson 5", arguments: ["tests/fixtures/lesson-05.unlang"], stdout: "5\n"),
        TestCase(
            name: "Lesson 9 prints and discards chained sums",
            arguments: ["--trace", "tests/fixtures/lesson-09.unlang"],
            stdout: "9\n",
            stderr: .exact("[trace] line 1: 9 (printing)\n[trace] line 2: 10 (discarded)\n")
        ),
        TestCase(
            name: "Lesson 10 continues with a leading pipe and keeps bare print separate",
            arguments: ["--trace", "tests/fixtures/lesson-10.unlang"],
            stdout: "5\n6\n\n",
            stderr: .exact("""
                [trace] line 1: 5 (printing)
                [trace] line 3: 6 (printing)
                [trace] line 5: 9 (discarded)
                [trace] line 6: printing a blank line

                """)
        ),
        TestCase(
            name: "Lesson 11 prints and discards products",
            arguments: ["--trace", "tests/fixtures/lesson-11.unlang"],
            stdout: "6\n0\n",
            stderr: .exact("[trace] line 1: 6 (printing)\n[trace] line 2: 20 (discarded)\n[trace] line 3: 0 (printing)\n")
        ),
        TestCase(
            name: "Lesson 12 applies multiplication before addition",
            arguments: ["tests/fixtures/lesson-12.unlang"],
            stdout: "14\n10\n26\n11\n"
        ),
        TestCase(
            name: "Lesson 13 multiplies chains before adding",
            arguments: ["tests/fixtures/lesson-13.unlang"],
            stdout: "24\n62\n84\n"
        ),
        TestCase(
            name: "Lesson 14 subtracts, preserves precedence, and evaluates left to right",
            arguments: ["tests/fixtures/lesson-14.unlang"],
            stdout: "7\n-2\n10\n5\n"
        ),
        TestCase(
            name: "Lesson 15 divides integers at the same precedence as multiplication",
            arguments: ["tests/fixtures/lesson-15.unlang"],
            stdout: "3\n6\n7\n0\n6\n"
        ),
        TestCase(
            name: "Lesson 16 groups expressions and supports nested parentheses",
            arguments: ["tests/fixtures/lesson-16.unlang"],
            stdout: "14\n20\n12\n-3\n8\n"
        ),
        TestCase(
            name: "Lesson 17 uses a pipe on either line and without spaces",
            arguments: ["--trace", "script.unlang"],
            stdout: "5\n20\n7\n",
            stderr: .exact("[trace] line 1: 5 (printing)\n[trace] line 2: 20 (printing)\n[trace] line 4: 7 (printing)\n")
        ),
        TestCase(
            name: "missing closing parenthesis prevents all execution",
            arguments: ["tests/fixtures/group-missing-close.unlang"],
            status: 1,
            stderr: .exact("Line 2: Expected ')' to close the group.\n")
        ),
        TestCase(
            name: "empty group requires an operand",
            arguments: ["tests/fixtures/group-empty.unlang"],
            status: 1,
            stderr: .exact("Line 1: Expected a number or '(' after '('.\n")
        ),
        TestCase(
            name: "extra closing parenthesis is rejected",
            arguments: ["tests/fixtures/group-extra-close.unlang"],
            status: 1,
            stderr: .exact("Line 1: Unexpected ')' after the expression. Expected '| print' or end of line.\n")
        ),
        TestCase(
            name: "group can evaluate to a zero divisor",
            arguments: ["tests/fixtures/group-zero-divisor.unlang"],
            status: 1,
            stderr: .exact("Line 1: Cannot divide by zero.\n")
        ),
        TestCase(
            name: "dividing the minimum by negative one reports overflow",
            arguments: ["tests/fixtures/group-division-overflow.unlang"],
            status: 1,
            stderr: .exact("Line 1: Quotient of -9223372036854775808 and -1 is too large. The maximum is 9223372036854775807.\n")
        ),
        TestCase(
            name: "multiplying by a negative factor can go below the minimum",
            arguments: ["tests/fixtures/group-product-overflow.unlang"],
            status: 1,
            stderr: .exact("Line 1: Product of 9223372036854775807 and -2 is too small. The minimum is -9223372036854775808.\n")
        ),
        TestCase(
            name: "adding a negative group can go below the minimum",
            arguments: ["tests/fixtures/group-sum-overflow.unlang"],
            status: 1,
            stderr: .exact("Line 1: Sum of -9223372036854775808 and -1 is too small. The minimum is -9223372036854775808.\n")
        ),
        TestCase(
            name: "subtracting a negative group can exceed the maximum",
            arguments: ["tests/fixtures/group-difference-overflow.unlang"],
            status: 1,
            stderr: .exact("Line 1: Difference of 9223372036854775807 and -1 is too large. The maximum is 9223372036854775807.\n")
        ),
        TestCase(
            name: "missing divisor prevents all execution",
            arguments: ["tests/fixtures/division-missing-operand.unlang"],
            status: 1,
            stderr: .exact("Line 2: Expected a number or '(' after '/'.\n")
        ),
        TestCase(
            name: "division by zero in a discarded expression stops execution",
            arguments: ["tests/fixtures/division-by-zero.unlang"],
            status: 1,
            stdout: "7\n",
            stderr: .exact("Line 2: Cannot divide by zero.\n")
        ),
        TestCase(
            name: "missing subtraction operand prevents all execution",
            arguments: ["tests/fixtures/subtraction-missing-operand.unlang"],
            status: 1,
            stderr: .exact("Line 2: Expected a number or '(' after '-'.\n")
        ),
        TestCase(
            name: "subtraction accepts the minimum and stops on the first out-of-range difference",
            arguments: ["tests/fixtures/subtraction-overflow.unlang"],
            status: 1,
            stdout: "-9223372036854775808\n",
            stderr: .exact("Line 2: Difference of -9223372036854775808 and 1 is too small. The minimum is -9223372036854775808.\n")
        ),
        TestCase(name: "empty file", arguments: [empty.path]),
        TestCase(name: "comment-only file", arguments: ["tests/fixtures/comment-only.unlang"]),
        TestCase(name: "CRLF, tabs, blank lines and zero addition", arguments: [lineEndings.path], stdout: "0\n\n9\n"),
        TestCase(name: "inline Unicode comment without final newline", arguments: [commentAtEOF.path], stdout: "7\n"),
        TestCase(name: "discarded literal and sum", arguments: ["tests/fixtures/discard.unlang"]),
        TestCase(
            name: "largest literal and sum",
            arguments: ["tests/fixtures/integer-limit.unlang"],
            stdout: "9223372036854775807\n9223372036854775807\n"
        ),
        TestCase(
            name: "oversized literal",
            arguments: ["tests/fixtures/oversized-literal.unlang"],
            status: 1,
            stderr: .exact("Line 1: Number '9223372036854775808' is too large. The maximum is 9223372036854775807.\n")
        ),
        TestCase(
            name: "discarded sum overflows and stops execution",
            arguments: ["tests/fixtures/discarded-overflow.unlang"],
            status: 1,
            stdout: "7\n",
            stderr: .exact("Line 4: Sum of 9223372036854775807 and 1 is too large. The maximum is 9223372036854775807.\n")
        ),
        TestCase(
            name: "missing operand prevents all execution",
            arguments: ["tests/fixtures/missing-operand.unlang"],
            status: 1,
            stderr: .exact("Line 4: Expected a number or '(' after '+'.\n")
        ),
        TestCase(
            name: "missing multiplication operand prevents all execution",
            arguments: ["tests/fixtures/multiplication-missing-operand.unlang"],
            status: 1,
            stderr: .exact("Line 2: Expected a number or '(' after '*'.\n")
        ),
        TestCase(
            name: "discarded product overflows and stops execution",
            arguments: ["tests/fixtures/multiplication-overflow.unlang"],
            status: 1,
            stdout: "7\n",
            stderr: .exact("Line 2: Product of 4611686018427387904 and 2 is too large. The maximum is 9223372036854775807.\n")
        ),
        TestCase(
            name: "sum of a number and a product checks overflow",
            arguments: ["tests/fixtures/mixed-arithmetic-overflow.unlang"],
            status: 1,
            stderr: .exact("Line 1: Sum of 9223372036854775806 and 2 is too large. The maximum is 9223372036854775807.\n")
        ),
        TestCase(
            name: "missing operand after a later '*' prevents all execution",
            arguments: ["tests/fixtures/chained-multiplication-missing-operand.unlang"],
            status: 1,
            stderr: .exact("Line 2: Expected a number or '(' after '*'.\n")
        ),
        TestCase(
            name: "chained multiplication checks each running product for overflow",
            arguments: ["tests/fixtures/chained-multiplication-overflow.unlang"],
            status: 1,
            stdout: "7\n",
            stderr: .exact("Line 2: Product of 4611686018427387904 and 2 is too large. The maximum is 9223372036854775807.\n")
        ),
        TestCase(
            name: "unknown word prevents all execution",
            arguments: ["tests/fixtures/unknown-word.unlang"],
            status: 1,
            stderr: .exact("Line 4: Unknown word 'echo'.\n")
        ),
        TestCase(
            name: "a separated minus and greater-than sign is invalid",
            arguments: ["tests/fixtures/broken-arrow.unlang"],
            status: 1,
            stderr: .exact("Line 1: Unexpected character '>'.\n")
        ),
        TestCase(
            name: "the former print arrow is rejected",
            arguments: ["tests/fixtures/removed-arrow.unlang"],
            status: 1,
            stderr: .exact("Line 1: Unexpected character '>'.\n")
        ),
        TestCase(
            name: "missing print after pipe",
            arguments: ["tests/fixtures/missing-print.unlang"],
            status: 1,
            stderr: .exact("Line 1: Expected 'print' after '|'.\n")
        ),
        TestCase(
            name: "missing print on continuation reports the pipe line and prevents execution",
            arguments: ["tests/fixtures/continuation-missing-print.unlang"],
            status: 1,
            stderr: .exact("Line 3: Expected 'print' after '|'.\n")
        ),
        TestCase(
            name: "leading pipe after a blank line is invalid",
            arguments: ["tests/fixtures/continuation-after-blank-line.unlang"],
            status: 1,
            stderr: .exact("Line 3: A leading '|' must immediately follow an expression line without a print destination.\n")
        ),
        TestCase(
            name: "overflow in a continued instruction reports the expression line",
            arguments: ["tests/fixtures/continuation-overflow.unlang"],
            status: 1,
            stderr: .exact("Line 1: Sum of 9223372036854775807 and 1 is too large. The maximum is 9223372036854775807.\n")
        ),
        TestCase(
            name: "single colon",
            arguments: ["tests/fixtures/single-colon.unlang"],
            status: 1,
            stderr: .exact("Line 1: Expected ':' immediately after ':' to start a comment.\n")
        ),
        TestCase(
            name: "chained addition",
            arguments: ["tests/fixtures/chained-addition.unlang"],
            stdout: "6\n"
        ),
        TestCase(
            name: "missing operand at the end of a chain prevents all execution",
            arguments: ["tests/fixtures/chained-addition-missing-operand.unlang"],
            status: 1,
            stderr: .exact("Line 2: Expected a number or '(' after '+'.\n")
        ),
        TestCase(
            name: "chained addition checks the running total for overflow",
            arguments: ["tests/fixtures/chained-addition-overflow.unlang"],
            status: 1,
            stderr: .exact("Line 1: Sum of 9223372036854775807 and 1 is too large. The maximum is 9223372036854775807.\n")
        ),
        TestCase(name: "no source argument", arguments: [], status: 1, stderr: usage),
        TestCase(
            name: "too many source arguments",
            arguments: ["tests/fixtures/lesson-01.unlang", "tests/fixtures/lesson-02.unlang"],
            status: 1,
            stderr: usage
        ),
        // macOS can localize this error message.
        TestCase(
            name: "missing source file",
            arguments: [work.appendingPathComponent("missing.unlang").path],
            status: 1,
            stderr: .nonEmpty
        ),
        TestCase(
            name: "trace printed and discarded addition",
            arguments: ["--trace", "tests/fixtures/lesson-05.unlang"],
            stdout: "5\n",
            stderr: .exact("[trace] line 1: 3 (discarded)\n[trace] line 2: 5 (printing)\n")
        ),
        TestCase(
            name: "trace discarded values without program output",
            arguments: ["--trace", "tests/fixtures/discard.unlang"],
            stderr: .exact("[trace] line 1: 42 (discarded)\n[trace] line 2: 3 (discarded)\n")
        ),
        TestCase(
            name: "trace skips comments and empty lines but reports a printed blank line",
            arguments: ["--trace", lineEndings.path],
            stdout: "0\n\n9\n",
            stderr: .exact("""
                [trace] line 2: 0 (printing)
                [trace] line 4: printing a blank line
                [trace] line 5: 9 (printing)

                """)
        ),
        TestCase(
            name: "runtime error keeps earlier trace and output",
            arguments: ["--trace", "tests/fixtures/discarded-overflow.unlang"],
            status: 1,
            stdout: "7\n",
            stderr: .exact("""
                [trace] line 1: 7 (printing)
                Line 4: Sum of 9223372036854775807 and 1 is too large. The maximum is 9223372036854775807.

                """)
        ),
        TestCase(
            name: "parse error produces no execution trace",
            arguments: ["--trace", "tests/fixtures/missing-operand.unlang"],
            status: 1,
            stderr: .exact("Line 4: Expected a number or '(' after '+'.\n")
        ),
        TestCase(
            name: "lex error produces no execution trace",
            arguments: ["--trace", "tests/fixtures/unknown-word.unlang"],
            status: 1,
            stderr: .exact("Line 4: Unknown word 'echo'.\n")
        ),
        TestCase(name: "trace without a source argument", arguments: ["--trace"], status: 1, stderr: usage),
        TestCase(name: "unknown flag", arguments: ["--verbose"], status: 1, stderr: usage),
        TestCase(name: "unknown flag after trace", arguments: ["--trace", "--verbose"], status: 1, stderr: usage),
        TestCase(name: "version", arguments: ["--version"], stdout: "unlang 0.1.0\n"),
        TestCase(
            name: "version with a source argument",
            arguments: ["--version", "tests/fixtures/lesson-05.unlang"],
            status: 1,
            stderr: usage
        ),
        TestCase(name: "version combined with trace", arguments: ["--trace", "--version"], status: 1, stderr: usage),
    ]
}

func runTests() throws -> Int32 {
    let project = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
    let build = project.appendingPathComponent(".build")
    let work = build.appendingPathComponent("unlang-tests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: work, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: work) }

    let executable = work.appendingPathComponent("unlang")
    let compilation = try run(
        URL(fileURLWithPath: "/usr/bin/env"),
        arguments: ["swiftc", "Unlang.swift", "-o", executable.path],
        in: project,
        capturingIn: work
    )
    FileHandle.standardOutput.write(compilation.stdout)
    FileHandle.standardError.write(compilation.stderr)
    guard compilation.status == 0 else { return compilation.status }

    let tests = try testCases(in: work)
    var failureCount = 0
    for test in tests {
        let result = try run(executable, arguments: test.arguments, in: project, capturingIn: work)
        if !check(test, result: result) {
            failureCount += 1
        }
    }

    guard failureCount == 0 else {
        report("\(failureCount) of \(tests.count) tests failed.\n")
        return 1
    }

    // Publish the tested executable in one rename, after every case has passed.
    let output = build.appendingPathComponent("unlang")
    guard rename(executable.path, output.path) == 0 else {
        throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
    }
    print("All \(tests.count) tests passed.")
    return 0
}

do {
    exit(try runTests())
} catch {
    report("Test runner: \(error.localizedDescription)\n")
    exit(1)
}
