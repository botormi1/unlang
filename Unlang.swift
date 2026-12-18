import Foundation

let version = "0.2.0"

enum AdditiveOperator: String {
    case add = "+"
    case subtract = "-"
}

enum MultiplicativeOperator: String {
    case multiply = "*"
    case divide = "/"
}

enum TokenKind: CustomStringConvertible {
    case number(String)
    case additiveOperator(AdditiveOperator)
    case multiplicativeOperator(MultiplicativeOperator)
    case leftParen
    case rightParen
    case pipe
    case printKeyword
    case unknownWord(String)
    case invalidCharacter(Character)
    case colon
    case lineEnd

    var description: String {
        switch self {
        case .number(let digits): "'\(digits)'"
        case .additiveOperator(let operation): "'\(operation.rawValue)'"
        case .multiplicativeOperator(let operation): "'\(operation.rawValue)'"
        case .leftParen: "'('"
        case .rightParen: "')'"
        case .pipe: "'|'"
        case .printKeyword: "'print'"
        case .unknownWord(let word): "'\(word)'"
        case .invalidCharacter(let character): describeCharacter(character)
        case .colon: "':'"
        case .lineEnd: "end of line"
        }
    }
}

struct SourceSpan {
    let line: Int
    // Columns are one-based Swift Character positions. The end is exclusive.
    let startColumn: Int
    let endColumn: Int
}

struct Token {
    let kind: TokenKind
    let span: SourceSpan
}

enum DiagnosticCode: String {
    case incompleteComment = "E003"
    case expectedOperand = "E101"
    case expectedClosingParenthesis = "E102"
    case nestingLimit = "E103"
    case expectedPrint = "E104"
    case unexpectedLeadingPipe = "E105"
    case unexpectedStatementStart = "E106"
    case unexpectedToken = "E107"
    case integerLiteralOutOfRange = "E201"
    case arithmeticOverflow = "E202"
    case divisionByZero = "E203"
}

struct SourceError: Error {
    let code: DiagnosticCode
    let span: SourceSpan
    let message: String
    var hint: String? = nil
}

func describeCharacter(_ character: Character) -> String {
    let scalars = character.unicodeScalars
    guard character.isWhitespace || scalars.contains(where: {
        $0.properties.generalCategory == .control || $0.properties.generalCategory == .format
    }) else {
        return "'\(character)'"
    }
    return scalars.map { scalar in
        let hex = String(scalar.value, radix: 16, uppercase: true)
        let codePoint = "U+" + String(repeating: "0", count: max(0, 4 - hex.count)) + hex
        if let name = scalar.properties.name {
            return "\(codePoint) (\(name.lowercased()))"
        }
        return codePoint
    }.joined(separator: " ")
}

func isSourceLineBreak(_ character: Character) -> Bool {
    character == "\n" || character == "\r\n" || character == "\r"
}

func tokenize(_ source: String) -> (tokens: [Token], finalLineEnd: SourceSpan) {
    let characters = Array(source)
    var tokens: [Token] = []
    var index = 0
    var line = 1
    var lineStart = 0
    var commentStart: Int?

    func span(from start: Int, to end: Int) -> SourceSpan {
        SourceSpan(line: line, startColumn: start - lineStart + 1, endColumn: end - lineStart + 1)
    }

    while index < characters.count {
        let character = characters[index]
        let start = index
        index += 1
        let kind: TokenKind

        switch character {
        case " ", "\t":
            continue
        case "\n", "\r\n", "\r":
            let lineEnd = commentStart ?? start
            tokens.append(Token(kind: .lineEnd, span: span(from: lineEnd, to: lineEnd)))
            line += 1
            lineStart = index
            commentStart = nil
            continue
        case "+":
            kind = .additiveOperator(.add)
        case "*":
            kind = .multiplicativeOperator(.multiply)
        case "/":
            kind = .multiplicativeOperator(.divide)
        case "(":
            kind = .leftParen
        case ")":
            kind = .rightParen
        case "-":
            kind = .additiveOperator(.subtract)
        case "|":
            kind = .pipe
        case ":":
            if index < characters.count, characters[index] == ":" {
                commentStart = start
                index += 1
                while index < characters.count, !isSourceLineBreak(characters[index]) {
                    index += 1
                }
                continue
            }
            kind = .colon
        case let digit where digit.isASCII && digit.isNumber:
            while index < characters.count, characters[index].isASCII, characters[index].isNumber {
                index += 1
            }
            kind = .number(String(characters[start..<index]))
        case let letter where letter.isASCII && letter.isLetter:
            while index < characters.count, characters[index].isASCII,
                  characters[index].isLetter || characters[index].isNumber {
                index += 1
            }
            let word = String(characters[start..<index])
            if word == "print" {
                kind = .printKeyword
            } else {
                kind = .unknownWord(word)
            }
        default:
            kind = .invalidCharacter(character)
        }
        tokens.append(Token(kind: kind, span: span(from: start, to: index)))
    }

    let lineEnd = commentStart ?? index
    return (tokens, span(from: lineEnd, to: lineEnd))
}

enum Factor {
    case number(String, SourceSpan)
    indirect case group(Expression)
}

struct Term {
    let firstFactor: Factor
    let steps: [MultiplicativeStep]
}

struct MultiplicativeStep {
    let operation: MultiplicativeOperator
    let span: SourceSpan
    let factor: Factor
}

struct AdditiveStep {
    let operation: AdditiveOperator
    let span: SourceSpan
    let term: Term
}

struct Expression {
    let firstTerm: Term
    let steps: [AdditiveStep]
}

enum Instruction {
    case printValue(Expression)
    case printBlankLine
    case discardValue(Expression)
}

struct LocatedInstruction {
    let line: Int
    let instruction: Instruction
}

func expected(_ expectation: String, found token: Token?, at lineEnd: SourceSpan, code: DiagnosticCode,
              hint: String? = nil) -> SourceError {
    let found = token?.kind.description ?? "end of line"
    var nextStep = hint
    if case .invalidCharacter("\u{00A0}")? = token?.kind {
        nextStep = "Replace the no-break space with a regular space."
    }
    return SourceError(code: code, span: token?.span ?? lineEnd,
                       message: "Expected \(expectation), but found \(found).", hint: nextStep)
}

func parseFactor(from remaining: inout ArraySlice<Token>, lineEnd: SourceSpan, depth: Int, after: String?) throws -> Factor {
    let next = remaining.popFirst()
    let span = next?.span ?? lineEnd
    switch next?.kind {
    case .number(let digits):
        return .number(digits, span)
    case .leftParen:
        let maximumDepth = 256
        guard depth < maximumDepth else {
            throw SourceError(code: .nestingLimit, span: span,
                              message: "Parentheses may nest at most \(maximumDepth) levels.")
        }
        let expression = try parseExpression(from: &remaining, lineEnd: lineEnd, depth: depth + 1, after: "(")
        let close = remaining.popFirst()
        guard case .rightParen? = close?.kind else {
            throw expected("')' to close the group", found: close, at: lineEnd, code: .expectedClosingParenthesis,
                           hint: close == nil ? "Add ')' at the caret to close the group." : nil)
        }
        return .group(expression)
    default:
        let context = after.map { " after '\($0)'" } ?? ""
        let hint: String?
        switch next?.kind {
        case .invalidCharacter:
            hint = "Try replacing the marked character with a number, such as 3."
        case nil, .pipe, .rightParen:
            hint = "Add a value at the caret, such as 3."
        default:
            hint = nil
        }
        throw expected("a number or '('\(context)", found: next, at: lineEnd, code: .expectedOperand, hint: hint)
    }
}

func parseTerm(from remaining: inout ArraySlice<Token>, lineEnd: SourceSpan, depth: Int, after: String?) throws -> Term {
    let firstFactor = try parseFactor(from: &remaining, lineEnd: lineEnd, depth: depth, after: after)
    var steps: [MultiplicativeStep] = []
    while let token = remaining.first, case .multiplicativeOperator(let operation) = token.kind {
        remaining.removeFirst()
        let factor = try parseFactor(from: &remaining, lineEnd: lineEnd, depth: depth, after: operation.rawValue)
        steps.append(MultiplicativeStep(operation: operation, span: token.span, factor: factor))
    }
    return Term(firstFactor: firstFactor, steps: steps)
}

func parseExpression(from remaining: inout ArraySlice<Token>, lineEnd: SourceSpan, depth: Int = 0, after: String? = nil) throws -> Expression {
    let firstTerm = try parseTerm(from: &remaining, lineEnd: lineEnd, depth: depth, after: after)
    var steps: [AdditiveStep] = []
    while let token = remaining.first, case .additiveOperator(let operation) = token.kind {
        remaining.removeFirst()
        let term = try parseTerm(from: &remaining, lineEnd: lineEnd, depth: depth, after: operation.rawValue)
        steps.append(AdditiveStep(operation: operation, span: token.span, term: term))
    }
    return Expression(firstTerm: firstTerm, steps: steps)
}

func parse(_ tokens: [Token], finalLineEnd: SourceSpan) throws -> [LocatedInstruction] {
    var lines: [(tokens: ArraySlice<Token>, end: SourceSpan)] = []
    var lineStart = tokens.startIndex
    for index in tokens.indices {
        guard case .lineEnd = tokens[index].kind else { continue }
        lines.append((tokens[lineStart..<index], tokens[index].span))
        lineStart = index + 1
    }
    lines.append((tokens[lineStart...], finalLineEnd))
    var instructions: [LocatedInstruction] = []
    var lastLineRead = 0

    while lastLineRead < lines.count {
        var (remaining, lineEnd) = lines[lastLineRead]
        lastLineRead += 1
        guard let first = remaining.first else { continue }

        let instruction: Instruction
        switch first.kind {
        case .printKeyword:
            remaining.removeFirst()
            instruction = .printBlankLine
        case .number, .leftParen:
            let expression = try parseExpression(from: &remaining, lineEnd: lineEnd)

            // A leading pipe on the next line supplies the print destination.
            if remaining.isEmpty, lastLineRead < lines.count,
               case .pipe? = lines[lastLineRead].tokens.first?.kind {
                (remaining, lineEnd) = lines[lastLineRead]
                lastLineRead += 1
            }

            if let next = remaining.popFirst() {
                guard case .pipe = next.kind else {
                    throw expected("'| print' or end of line after the expression", found: next, at: lineEnd,
                                   code: .unexpectedToken)
                }
                let destination = remaining.popFirst()
                guard case .printKeyword? = destination?.kind else {
                    throw expected("'print' after '|'", found: destination, at: lineEnd, code: .expectedPrint)
                }
                instruction = .printValue(expression)
            } else {
                instruction = .discardValue(expression)
            }
        case .pipe:
            throw SourceError(code: .unexpectedLeadingPipe, span: first.span,
                              message: "A leading '|' must immediately follow an expression line without a print destination.")
        case .colon:
            throw expected("'::' to start a comment", found: first, at: lineEnd, code: .incompleteComment)
        default:
            throw expected("a number, '(', or 'print' at the start of the line", found: first, at: lineEnd,
                           code: .unexpectedStatementStart)
        }

        if let extra = remaining.first {
            throw expected("end of line after the instruction", found: extra, at: lineEnd, code: .unexpectedToken)
        }
        instructions.append(LocatedInstruction(line: first.span.line, instruction: instruction))
    }

    return instructions
}

func evaluate(_ expression: Expression) throws -> Int64 {
    func evaluateFactor(_ factor: Factor) throws -> Int64 {
        switch factor {
        case .number(let digits, let span):
            guard let value = Int64(digits) else {
                throw SourceError(code: .integerLiteralOutOfRange, span: span,
                                  message: "Number '\(digits)' is too large. The maximum is \(Int64.max).")
            }
            return value
        case .group(let groupedExpression):
            return try evaluate(groupedExpression)
        }
    }

    func rangeError(_ calculation: String, at span: SourceSpan, tooSmall: Bool) -> SourceError {
        let detail = tooSmall ? "too small. The minimum is \(Int64.min)." : "too large. The maximum is \(Int64.max)."
        return SourceError(code: .arithmeticOverflow, span: span, message: "\(calculation) is \(detail)")
    }

    func evaluateTerm(_ term: Term) throws -> Int64 {
        var value = try evaluateFactor(term.firstFactor)
        for step in term.steps {
            let right = try evaluateFactor(step.factor)
            switch step.operation {
            case .multiply:
                let (product, overflow) = value.multipliedReportingOverflow(by: right)
                guard !overflow else {
                    throw rangeError("Product of \(value) and \(right)", at: step.span, tooSmall: (value < 0) != (right < 0))
                }
                value = product
            case .divide:
                guard right != 0 else {
                    throw SourceError(code: .divisionByZero, span: step.span, message: "Cannot divide by zero.")
                }
                let (quotient, overflow) = value.dividedReportingOverflow(by: right)
                guard !overflow else {
                    throw rangeError("Quotient of \(value) and \(right)", at: step.span, tooSmall: false)
                }
                value = quotient
            }
        }
        return value
    }

    var total = try evaluateTerm(expression.firstTerm)
    for step in expression.steps {
        let right = try evaluateTerm(step.term)
        switch step.operation {
        case .add:
            let (sum, overflow) = total.addingReportingOverflow(right)
            guard !overflow else {
                throw rangeError("Sum of \(total) and \(right)", at: step.span, tooSmall: right < 0)
            }
            total = sum
        case .subtract:
            let (difference, overflow) = total.subtractingReportingOverflow(right)
            guard !overflow else {
                throw rangeError("Difference of \(total) and \(right)", at: step.span, tooSmall: right > 0)
            }
            total = difference
        }
    }
    return total
}

func writeError(_ message: String) {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
}

func sourceForDisplay(_ text: String) -> String {
    var display = ""
    for scalar in text.unicodeScalars {
        if scalar == "\t" {
            display += "    "
            continue
        }
        switch scalar.properties.generalCategory {
        case .control, .format, .lineSeparator, .paragraphSeparator:
            display += "\\u{\(String(scalar.value, radix: 16, uppercase: true))}"
        default:
            display.unicodeScalars.append(scalar)
        }
    }
    return display
}

func writeSourceError(_ error: Error, source: String, sourceName: String) {
    guard let diagnostic = error as? SourceError else {
        writeError(error.localizedDescription)
        return
    }
    let span = diagnostic.span
    let line = source.split(omittingEmptySubsequences: false, whereSeparator: isSourceLineBreak)[span.line - 1]
    let start = line.index(line.startIndex, offsetBy: span.startColumn - 1)
    let end = line.index(start, offsetBy: span.endColumn - span.startColumn)
    let before = sourceForDisplay(String(line[..<start]))
    let marked = sourceForDisplay(String(line[start..<end]))
    let after = sourceForDisplay(String(line[end...]))
    let indent = String(repeating: " ", count: before.reduce(0) { $0 + cellWidth($1) })
    let underline = String(repeating: "~", count: max(0, marked.reduce(0) { $0 + cellWidth($1) } - 1))
    let lineNumber = String(span.line)
    let gutter = String(repeating: " ", count: lineNumber.count)
    var output = """
        Error: \(diagnostic.message)
         --> \(sourceForDisplay(sourceName)):\(span.line):\(span.startColumn)
        \(gutter) |
        \(lineNumber) | \(before)\(marked)\(after)
        \(gutter) | \(indent)^\(underline)
        """
    if let hint = diagnostic.hint {
        output += "\n\(gutter) = \(hint)"
    }
    writeError(output)
}

func execute(_ instructions: [LocatedInstruction], trace: Bool, echoExpressions: Bool) throws {
    for entry in instructions {
        switch entry.instruction {
        case .printValue(let expression):
            let value = try evaluate(expression)
            if trace {
                writeError("[trace] line \(entry.line): \(value) (printing)")
            }
            print(value)
        case .printBlankLine:
            if trace {
                writeError("[trace] line \(entry.line): printing a blank line")
            }
            print()
        case .discardValue(let expression):
            let value = try evaluate(expression)
            if trace {
                writeError("[trace] line \(entry.line): \(value) (discarded)")
            }
            if echoExpressions { print(value) }
        }
    }
}

func runSource(_ source: String, named sourceName: String, trace: Bool, echoExpressions: Bool = false) -> Bool {
    do {
        let (tokens, finalLineEnd) = tokenize(source)
        let instructions = try parse(tokens, finalLineEnd: finalLineEnd)
        try execute(instructions, trace: trace, echoExpressions: echoExpressions)
        return true
    } catch {
        writeSourceError(error, source: source, sourceName: sourceName)
        return false
    }
}

@main
struct Unlang {
    static func main() {
        _ = setlocale(LC_CTYPE, "")
        let arguments = CommandLine.arguments.dropFirst()
        if arguments.elementsEqual(["--version"]) {
            print("unlang \(version)")
            return
        }

        if arguments.isEmpty, isatty(STDIN_FILENO) == 1, isatty(STDOUT_FILENO) == 1 {
            do {
                try runREPL { source in
                    _ = runSource(source, named: "<repl>", trace: false, echoExpressions: true)
                }
            } catch {
                writeError(error.localizedDescription)
                exit(EXIT_FAILURE)
            }
            return
        }

        let trace = arguments.first == "--trace"
        let sourceArguments = trace ? arguments.dropFirst() : arguments
        guard sourceArguments.count == 1, let path = sourceArguments.first,
              path == "-" || !path.hasPrefix("-") else {
            writeError("Usage: unlang (interactive terminal)\n       unlang [--trace] <source-file>\n       unlang [--trace] -\n       unlang --version")
            exit(EXIT_FAILURE)
        }

        do {
            let source: String
            if path == "-" {
                let bytes = try FileHandle.standardInput.readToEnd() ?? Data()
                guard let decoded = String(data: bytes, encoding: .utf8) else {
                    writeError("Standard input is not valid UTF-8.")
                    exit(EXIT_FAILURE)
                }
                source = decoded
            } else {
                source = try String(contentsOfFile: path, encoding: .utf8)
            }
            if !runSource(source, named: path == "-" ? "<stdin>" : path, trace: trace) {
                exit(EXIT_FAILURE)
            }
        } catch {
            writeError(error.localizedDescription)
            exit(EXIT_FAILURE)
        }
    }
}
