import Darwin
import Foundation

enum ExpectedError {
    case exact(String)
    case diagnostic(line: Int, columns: Range<Int>, displayColumn: Int? = nil, precedingTrace: String = "")
    case nonEmpty
}

struct TestCase {
    let name: String
    let arguments: [String]
    var input: String? = nil
    var status: Int32 = 0
    var stdout = ""
    var stderr: ExpectedError = .exact("")
}

struct CommandResult {
    let status: Int32
    let stdout: Data
    let stderr: Data
}

func run(_ executable: URL, arguments: [String], input: String? = nil, in project: URL, capturingIn work: URL) throws -> CommandResult {
    // Files let the child write to both streams without filling a pipe while we wait.
    let outputURL = work.appendingPathComponent("stdout")
    let errorURL = work.appendingPathComponent("stderr")
    try Data().write(to: outputURL)
    try Data().write(to: errorURL)

    let output = try FileHandle(forWritingTo: outputURL)
    defer { output.closeFile() }
    let errors = try FileHandle(forWritingTo: errorURL)
    defer { errors.closeFile() }
    let standardInput = try input.map { try FileHandle(forReadingFrom: project.appendingPathComponent($0)) }
    defer { standardInput?.closeFile() }

    let process = Process()
    process.executableURL = executable
    process.arguments = arguments
    process.currentDirectoryURL = project
    process.standardInput = standardInput ?? FileHandle.nullDevice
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
    case .diagnostic(let line, let columns, let displayColumn, let precedingTrace):
        let path = test.arguments.last ?? ""
        let source = path == "-" ? "<stdin>" : path
        let actual = String(decoding: result.stderr, as: UTF8.self)
        let lines = actual.dropFirst(precedingTrace.count).split(separator: "\n")
        let gutter = String(repeating: " ", count: String(line).count)
        let indent = String(repeating: " ", count: (displayColumn ?? columns.lowerBound) - 1)
        let underline = String(repeating: "~", count: max(0, columns.count - 1))
        let location = " --> \(source):\(line):\(columns.lowerBound)"
        let caret = "\(gutter) | \(indent)^\(underline)"
        stderrMatches = actual.hasPrefix(precedingTrace) && (5...6).contains(lines.count) &&
            lines[0].hasPrefix("Error: ") && lines[1] == location &&
            lines[2] == "\(gutter) |" && lines[3].hasPrefix("\(line) | ") && lines[4] == caret &&
            (lines.count == 5 || lines[5].hasPrefix("\(gutter) = "))
        if !stderrMatches {
            report("\(test.name): expected a diagnostic with location \(String(reflecting: location)) and caret \(String(reflecting: caret)), got \(String(reflecting: actual))\n")
        }
    case .nonEmpty:
        stderrMatches = !result.stderr.isEmpty
        if !stderrMatches {
            report("\(test.name): expected an error message on stderr\n")
        }
    }
    return statusMatches && stdoutMatches && stderrMatches
}

struct TerminalTestError: LocalizedError {
    let errorDescription: String?
    init(_ message: String) { errorDescription = message }
}

func checkInteractiveREPL(_ executable: URL) throws {
    var masterFD: Int32 = -1
    var slaveFD: Int32 = -1
    guard openpty(&masterFD, &slaveFD, nil, nil, nil) == 0 else {
        throw TerminalTestError("Could not open a terminal for the REPL test.")
    }
    let master = FileHandle(fileDescriptor: masterFD, closeOnDealloc: true)
    let slave = FileHandle(fileDescriptor: slaveFD, closeOnDealloc: true)
    var originalMode = termios()
    guard tcgetattr(slaveFD, &originalMode) == 0 else {
        throw TerminalTestError("Could not read the test terminal settings.")
    }
    let process = Process()
    process.executableURL = executable
    process.standardInput = slave
    process.standardOutput = slave
    process.standardError = slave
    try process.run()
    defer {
        if process.isRunning { process.terminate() }
        process.waitUntilExit()
    }

    var output = Data()
    @discardableResult
    func expect(_ text: String) throws -> Data {
        let expected = Data(text.utf8)
        let deadline = Date().addingTimeInterval(3)
        var buffer = [UInt8](repeating: 0, count: 4096)
        while Date() < deadline {
            if let match = output.range(of: expected) {
                let preceding = Data(output[..<match.lowerBound])
                output.removeSubrange(..<match.upperBound)
                return preceding
            }
            var terminal = pollfd(fd: masterFD, events: Int16(POLLIN), revents: 0)
            if poll(&terminal, 1, 50) > 0 {
                let count = read(masterFD, &buffer, buffer.count)
                if count > 0 { output.append(contentsOf: buffer.prefix(count)) }
            }
        }
        let observed = String(decoding: output, as: UTF8.self)
        throw TerminalTestError("Expected terminal output \(String(reflecting: text)), got \(String(reflecting: observed)).")
    }
    func type(_ keys: String) throws {
        try master.write(contentsOf: Data(keys.utf8))
    }
    func result(_ value: Int) throws {
        try expect("\n\(value)\r\n")
    }
    func redrawInPlace(_ frame: String) throws {
        let preceding = try expect(frame)
        guard preceding.isEmpty else {
            throw TerminalTestError("Unexpected terminal output before the cancellation redraw.")
        }
    }

    try expect("Unlang. Type .quit to exit.\r\n")
    try expect("> \r\u{1B}[2C")
    try type("2 + 3\r")
    try result(5)
    try type("3 + 4 | print\r")
    try result(7)
    let afterExplicitPrint = try expect("> \r\u{1B}[2C")
    guard afterExplicitPrint.range(of: Data("7\r\n".utf8)) == nil else {
        throw TerminalTestError("Explicit print displayed a second result.")
    }

    try type("(2 + 3) * 4\u{1B}[13;2u| print\r")
    try result(20)
    try type("9-2\n| print\r")
    try result(7)
    try type("4+6\u{1B}[D\u{7F}\r")
    try result(46)
    try type("\u{1B}[A\r")
    try result(46)
    try type("\u{1B}[200~11 | print\r\n12 | print\u{1B}[201~")
    try expect(". 12 | print")
    try type("\r")
    try expect("\n11\r\n12\r\n")

    let emptyPrompt = "> \r\u{1B}[2C"
    try expect(emptyPrompt)
    try type("98\n| prnit")
    try expect(". | prnit\r\u{1B}[9C")
    try type("\u{03}")
    let clearedContinuation = "\r\u{1B}[1A\u{1B}[J> 98\r\r\n. \r\u{1B}[2C"
    try redrawInPlace(clearedContinuation)
    try type("x")
    try expect(". x\r\u{1B}[3C")
    try type("\u{03}")
    try redrawInPlace(clearedContinuation)
    try type("| print\r")
    try result(98)
    try expect(emptyPrompt)

    try type("98\n| prnit")
    try expect(". | prnit\r\u{1B}[9C")
    try type("\u{03}")
    try redrawInPlace(clearedContinuation)
    try type("\u{03}")
    try redrawInPlace("\r\u{1B}[1A\u{1B}[J" + emptyPrompt)

    try type("11\n80\n12\u{1B}[D\u{1B}[D\u{1B}[D")
    try expect(". 12\u{1B}[1A\r\u{1B}[4C")
    try type("\u{03}")
    try redrawInPlace("\r\u{1B}[1A\u{1B}[J> 11\r\r\n. \r\r\n. 12\u{1B}[1A\r\u{1B}[2C")
    try type("\u{1B}[D")
    try expect(". 12\u{1B}[2A\r\u{1B}[4C")
    try type("\u{03}")
    try redrawInPlace("\r\u{1B}[J> \r\r\n. \r\r\n. 12\u{1B}[2A\r\u{1B}[2C")
    try type("\u{03}")
    try redrawInPlace("\r\u{1B}[J" + emptyPrompt)

    try type("  \r1 / 0\r")
    try expect("Error: Cannot divide by zero.\r\n --> <repl>:1:3\r\n  |\r\n1 | 1 / 0\r\n  |   ^\r\n")
    try type("2 + .\r")
    try expect("Error: Expected a number or '(' after '+', but found '.'.\r\n --> <repl>:1:5\r\n  |\r\n1 | 2 + .\r\n  |     ^\r\n")
    try type("2 + |\r")
    try expect("Error: Expected a number or '(' after '+', but found '|'.\r\n --> <repl>:1:5\r\n  |\r\n1 | 2 + |\r\n  |     ^\r\n")
    try type("2 +\r")
    try expect("Error: Expected a number or '(' after '+', but found end of line.\r\n --> <repl>:1:4\r\n  |\r\n1 | 2 +\r\n  |    ^\r\n")
    try type("8\r")
    try result(8)
    try type(".quit\r")
    try expect("\u{1B}[?2004l")
    process.waitUntilExit()
    guard process.terminationStatus == 0 else {
        throw TerminalTestError("REPL did not exit cleanly.")
    }
    var restoredMode = termios()
    let localFlags = tcflag_t(ICANON | ECHO | ISIG | IEXTEN)
    guard tcgetattr(slaveFD, &restoredMode) == 0,
          restoredMode.c_lflag & localFlags == originalMode.c_lflag & localFlags,
          restoredMode.c_iflag == originalMode.c_iflag,
          restoredMode.c_oflag == originalMode.c_oflag else {
        throw TerminalTestError("REPL did not restore terminal settings on .quit.")
    }
}

func testCases(in work: URL) throws -> [TestCase] {
    // Write these fixtures here to control line endings and the last byte.
    let empty = work.appendingPathComponent("empty.unlang")
    let lineEndings = work.appendingPathComponent("line endings.unlang")
    let commentAtEOF = work.appendingPathComponent("comment-at-eof.unlang")
    let crlfError = work.appendingPathComponent("CRLF error.unlang")
    let missingAtEOF = work.appendingPathComponent("missing-at-eof.unlang")
    let noBreakSpace = work.appendingPathComponent("no-break-space.unlang")
    let extraNumber = work.appendingPathComponent("extra-number.unlang")
    let nestedTooDeep = work.appendingPathComponent("nested-too-deep.unlang")
    let laterInvalidCharacter = work.appendingPathComponent("later-invalid-character.unlang")
    let controlCharacter = work.appendingPathComponent("control-character.unlang")
    try Data().write(to: empty)
    try Data(":: a comment\r\n\t0\t+\t0\t|\tprint\r\n\r\nprint\r\n9 | print".utf8).write(to: lineEndings)
    try Data("7 | print:: zażółć gęślą jaźń".utf8).write(to: commentAtEOF)
    try Data("9 | print\r\n\t2 + | print\r\n".utf8).write(to: crlfError)
    try Data("2 +".utf8).write(to: missingAtEOF)
    try Data("5 | print\u{00A0}".utf8).write(to: noBreakSpace)
    try Data("print 5".utf8).write(to: extraNumber)
    try Data("2 + |\n.\n".utf8).write(to: laterInvalidCharacter)
    try Data("2 + \u{001B}".utf8).write(to: controlCharacter)
    let nested = String(repeating: "(", count: 257) + "1" + String(repeating: ")", count: 257)
    try Data(nested.utf8).write(to: nestedTooDeep)

    let usage = ExpectedError.exact("Usage: unlang (interactive terminal)\n       unlang [--trace] <source-file>\n       unlang [--trace] -\n       unlang --version\n")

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
            stderr: .diagnostic(line: 2, columns: 7..<7)
        ),
        TestCase(
            name: "empty group requires an operand",
            arguments: ["tests/fixtures/group-empty.unlang"],
            status: 1,
            stderr: .diagnostic(line: 1, columns: 6..<7)
        ),
        TestCase(
            name: "extra closing parenthesis is rejected",
            arguments: ["tests/fixtures/group-extra-close.unlang"],
            status: 1,
            stderr: .diagnostic(line: 1, columns: 8..<9)
        ),
        TestCase(
            name: "group can evaluate to a zero divisor",
            arguments: ["tests/fixtures/group-zero-divisor.unlang"],
            status: 1,
            stderr: .diagnostic(line: 1, columns: 3..<4)
        ),
        TestCase(
            name: "dividing the minimum by negative one reports overflow",
            arguments: ["tests/fixtures/group-division-overflow.unlang"],
            status: 1,
            stderr: .diagnostic(line: 1, columns: 31..<32)
        ),
        TestCase(
            name: "multiplying by a negative factor can go below the minimum",
            arguments: ["tests/fixtures/group-product-overflow.unlang"],
            status: 1,
            stderr: .diagnostic(line: 1, columns: 21..<22)
        ),
        TestCase(
            name: "adding a negative group can go below the minimum",
            arguments: ["tests/fixtures/group-sum-overflow.unlang"],
            status: 1,
            stderr: .diagnostic(line: 1, columns: 29..<30)
        ),
        TestCase(
            name: "subtracting a negative group can exceed the maximum",
            arguments: ["tests/fixtures/group-difference-overflow.unlang"],
            status: 1,
            stderr: .diagnostic(line: 1, columns: 21..<22)
        ),
        TestCase(
            name: "missing divisor prevents all execution",
            arguments: ["tests/fixtures/division-missing-operand.unlang"],
            status: 1,
            stderr: .diagnostic(line: 2, columns: 5..<6)
        ),
        TestCase(
            name: "division by zero in a discarded expression stops execution",
            arguments: ["tests/fixtures/division-by-zero.unlang"],
            status: 1,
            stdout: "7\n",
            stderr: .diagnostic(line: 2, columns: 7..<8)
        ),
        TestCase(
            name: "missing subtraction operand prevents all execution",
            arguments: ["tests/fixtures/subtraction-missing-operand.unlang"],
            status: 1,
            stderr: .diagnostic(line: 2, columns: 5..<6)
        ),
        TestCase(
            name: "subtraction accepts the minimum and stops on the first out-of-range difference",
            arguments: ["tests/fixtures/subtraction-overflow.unlang"],
            status: 1,
            stdout: "-9223372036854775808\n",
            stderr: .diagnostic(line: 2, columns: 29..<30)
        ),
        TestCase(name: "empty file", arguments: [empty.path]),
        TestCase(name: "comment-only file", arguments: ["tests/fixtures/comment-only.unlang"]),
        TestCase(name: "CRLF, tabs, blank lines and zero addition", arguments: [lineEndings.path], stdout: "0\n\n9\n"),
        TestCase(name: "inline Unicode comment without final newline", arguments: [commentAtEOF.path], stdout: "7\n"),
        TestCase(
            name: "CRLF advances one line and a tab occupies one column",
            arguments: [crlfError.path],
            status: 1,
            stderr: .diagnostic(line: 2, columns: 6..<7, displayColumn: 9)
        ),
        TestCase(
            name: "missing operand at the end of input marks an insertion point",
            arguments: [missingAtEOF.path],
            status: 1,
            stderr: .exact("""
                Error: Expected a number or '(' after '+', but found end of line.
                 --> \(missingAtEOF.path):1:4
                  |
                1 | 2 +
                  |    ^
                  = Add a value at the caret, such as 3.

                """)
        ),
        TestCase(
            name: "an invisible character is identified by name and code point",
            arguments: [noBreakSpace.path],
            status: 1,
            stderr: .exact("""
                Error: Expected end of line after the instruction, but found U+00A0 (no-break space).
                 --> \(noBreakSpace.path):1:10
                  |
                1 | 5 | print\u{00A0}
                  |          ^
                  = Replace the no-break space with a regular space.

                """)
        ),
        TestCase(
            name: "unexpected numbers are shown as source text",
            arguments: [extraNumber.path],
            status: 1,
            stderr: .exact("""
                Error: Expected end of line after the instruction, but found '5'.
                 --> \(extraNumber.path):1:7
                  |
                1 | print 5
                  |       ^

                """)
        ),
        TestCase(
            name: "an earlier syntax error gets reported before an invalid character on the next line",
            arguments: [laterInvalidCharacter.path],
            status: 1,
            stderr: .exact("""
                Error: Expected a number or '(' after '+', but found '|'.
                 --> \(laterInvalidCharacter.path):1:5
                  |
                1 | 2 + |
                  |     ^
                  = Add a value at the caret, such as 3.

                """)
        ),
        TestCase(
            name: "control characters are displayed as text under the correct caret",
            arguments: [controlCharacter.path],
            status: 1,
            stderr: .exact("""
                Error: Expected a number or '(' after '+', but found U+001B.
                 --> \(controlCharacter.path):1:5
                  |
                1 | 2 + \\u{1B}
                  |     ^~~~~~
                  = Try replacing the marked character with a number, such as 3.

                """)
        ),
        TestCase(
            name: "nesting limit points to the opening parenthesis that exceeded it",
            arguments: [nestedTooDeep.path],
            status: 1,
            stderr: .diagnostic(line: 1, columns: 257..<258)
        ),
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
            stderr: .diagnostic(line: 1, columns: 1..<20)
        ),
        TestCase(
            name: "discarded sum overflows and stops execution",
            arguments: ["tests/fixtures/discarded-overflow.unlang"],
            status: 1,
            stdout: "7\n",
            stderr: .diagnostic(line: 4, columns: 21..<22)
        ),
        TestCase(
            name: "missing operand prevents all execution",
            arguments: ["tests/fixtures/missing-operand.unlang"],
            status: 1,
            stderr: .diagnostic(line: 4, columns: 5..<5)
        ),
        TestCase(
            name: "missing multiplication operand prevents all execution",
            arguments: ["tests/fixtures/multiplication-missing-operand.unlang"],
            status: 1,
            stderr: .diagnostic(line: 2, columns: 5..<6)
        ),
        TestCase(
            name: "discarded product overflows and stops execution",
            arguments: ["tests/fixtures/multiplication-overflow.unlang"],
            status: 1,
            stdout: "7\n",
            stderr: .diagnostic(line: 2, columns: 21..<22)
        ),
        TestCase(
            name: "sum of a number and a product checks overflow",
            arguments: ["tests/fixtures/mixed-arithmetic-overflow.unlang"],
            status: 1,
            stderr: .diagnostic(line: 1, columns: 21..<22)
        ),
        TestCase(
            name: "missing operand after a later '*' prevents all execution",
            arguments: ["tests/fixtures/chained-multiplication-missing-operand.unlang"],
            status: 1,
            stderr: .diagnostic(line: 2, columns: 9..<10)
        ),
        TestCase(
            name: "chained multiplication checks each running product for overflow",
            arguments: ["tests/fixtures/chained-multiplication-overflow.unlang"],
            status: 1,
            stdout: "7\n",
            stderr: .diagnostic(line: 2, columns: 25..<26)
        ),
        TestCase(
            name: "unknown word prevents all execution",
            arguments: ["tests/fixtures/unknown-word.unlang"],
            status: 1,
            stderr: .diagnostic(line: 4, columns: 1..<5)
        ),
        TestCase(
            name: "a separated minus and greater-than sign is invalid",
            arguments: ["tests/fixtures/broken-arrow.unlang"],
            status: 1,
            stderr: .diagnostic(line: 1, columns: 5..<6)
        ),
        TestCase(
            name: "the former print arrow is rejected",
            arguments: ["tests/fixtures/removed-arrow.unlang"],
            status: 1,
            stderr: .diagnostic(line: 1, columns: 4..<5)
        ),
        TestCase(
            name: "missing print after pipe",
            arguments: ["tests/fixtures/missing-print.unlang"],
            status: 1,
            stderr: .diagnostic(line: 1, columns: 4..<4)
        ),
        TestCase(
            name: "missing print on continuation reports the pipe line and prevents execution",
            arguments: ["tests/fixtures/continuation-missing-print.unlang"],
            status: 1,
            stderr: .diagnostic(line: 3, columns: 4..<4)
        ),
        TestCase(
            name: "leading pipe after a blank line is invalid",
            arguments: ["tests/fixtures/continuation-after-blank-line.unlang"],
            status: 1,
            stderr: .diagnostic(line: 3, columns: 3..<4)
        ),
        TestCase(
            name: "overflow in a continued instruction reports the expression line",
            arguments: ["tests/fixtures/continuation-overflow.unlang"],
            status: 1,
            stderr: .diagnostic(line: 1, columns: 21..<22)
        ),
        TestCase(
            name: "single colon",
            arguments: ["tests/fixtures/single-colon.unlang"],
            status: 1,
            stderr: .diagnostic(line: 1, columns: 1..<2)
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
            stderr: .diagnostic(line: 2, columns: 9..<10)
        ),
        TestCase(
            name: "chained addition checks the running total for overflow",
            arguments: ["tests/fixtures/chained-addition-overflow.unlang"],
            status: 1,
            stderr: .diagnostic(line: 1, columns: 25..<26)
        ),
        TestCase(
            name: "stdin runs as a script with the standard file grammar",
            arguments: ["-"],
            input: "tests/fixtures/stdin-batches.unlang",
            stdout: "5\n7\n20\n"
        ),
        TestCase(
            name: "stdin reports a syntax error and exits unsuccessfully",
            arguments: ["-"],
            input: "tests/fixtures/stdin-syntax-error.unlang",
            status: 1,
            stderr: .diagnostic(line: 2, columns: 5..<5)
        ),
        TestCase(
            name: "stdin does not require a final newline or echo bare expressions",
            arguments: ["-"],
            input: "tests/fixtures/stdin-last-line.unlang",
            stdout: "9\n"
        ),
        TestCase(
            name: "trace mode works with stdin",
            arguments: ["--trace", "-"],
            input: "tests/fixtures/stdin-last-line.unlang",
            stdout: "9\n",
            stderr: .exact("[trace] line 1: 7 (discarded)\n[trace] line 2: 9 (printing)\n")
        ),
        TestCase(name: "the former REPL flag is rejected", arguments: ["--repl"], status: 1, stderr: usage),
        TestCase(name: "the former ASCII flag is rejected", arguments: ["--ascii"], status: 1, stderr: usage),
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
            stderr: .diagnostic(line: 4, columns: 21..<22, precedingTrace: "[trace] line 1: 7 (printing)\n")
        ),
        TestCase(
            name: "parse error produces no execution trace",
            arguments: ["--trace", "tests/fixtures/missing-operand.unlang"],
            status: 1,
            stderr: .diagnostic(line: 4, columns: 5..<5)
        ),
        TestCase(
            name: "lex error produces no execution trace",
            arguments: ["--trace", "tests/fixtures/unknown-word.unlang"],
            status: 1,
            stderr: .diagnostic(line: 4, columns: 1..<5)
        ),
        TestCase(name: "trace without a source argument", arguments: ["--trace"], status: 1, stderr: usage),
        TestCase(name: "unknown flag", arguments: ["--verbose"], status: 1, stderr: usage),
        TestCase(name: "unknown flag after trace", arguments: ["--trace", "--verbose"], status: 1, stderr: usage),
        TestCase(name: "version", arguments: ["--version"], stdout: "unlang 0.2.0\n"),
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
        arguments: ["swiftc", "Unlang.swift", "REPL.swift", "-o", executable.path],
        in: project,
        capturingIn: work
    )
    FileHandle.standardOutput.write(compilation.stdout)
    FileHandle.standardError.write(compilation.stderr)
    guard compilation.status == 0 else { return compilation.status }

    let tests = try testCases(in: work)
    var failureCount = 0
    for test in tests {
        let result = try run(executable, arguments: test.arguments, input: test.input, in: project, capturingIn: work)
        if !check(test, result: result) {
            failureCount += 1
        }
    }
    do {
        try checkInteractiveREPL(executable)
    } catch {
        report("Interactive REPL: \(error.localizedDescription)\n")
        failureCount += 1
    }
    let testCount = tests.count + 1

    guard failureCount == 0 else {
        report("\(failureCount) of \(testCount) tests failed.\n")
        return 1
    }

    // Publish the tested executable in one rename, after every case has passed.
    let output = build.appendingPathComponent("unlang")
    guard rename(executable.path, output.path) == 0 else {
        throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
    }
    print("All \(testCount) tests passed.")
    return 0
}

do {
    exit(try runTests())
} catch {
    report("Test runner: \(error.localizedDescription)\n")
    exit(1)
}
