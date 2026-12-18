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

enum Token: CustomStringConvertible {
    case number(String)
    case additiveOperator(AdditiveOperator)
    case multiplicativeOperator(MultiplicativeOperator)
    case leftParen
    case rightParen
    case pipe
    case printKeyword
    case newline

    var description: String {
        switch self {
        case .number(let digits): "number(\(digits))"
        case .additiveOperator(.add): "plus"
        case .additiveOperator(.subtract): "'-'"
        case .multiplicativeOperator(let operation): "'\(operation.rawValue)'"
        case .leftParen: "'('"
        case .rightParen: "')'"
        case .pipe: "'|'"
        case .printKeyword: "print"
        case .newline: "newline"
        }
    }
}

struct SourceError: LocalizedError {
    let line: Int
    let message: String

    var errorDescription: String? {
        "Line \(line): \(message)"
    }
}

func tokenize(_ source: String) throws -> [Token] {
    let characters = Array(source)
    var tokens: [Token] = []
    var index = 0
    var line = 1

    while index < characters.count {
        let character = characters[index]
        let start = index
        index += 1

        switch character {
        case " ", "\t":
            continue
        case "\n", "\r\n", "\r":
            tokens.append(.newline)
            line += 1
        case "+":
            tokens.append(.additiveOperator(.add))
        case "*":
            tokens.append(.multiplicativeOperator(.multiply))
        case "/":
            tokens.append(.multiplicativeOperator(.divide))
        case "(":
            tokens.append(.leftParen)
        case ")":
            tokens.append(.rightParen)
        case "-":
            tokens.append(.additiveOperator(.subtract))
        case "|":
            tokens.append(.pipe)
        case ":":
            guard index < characters.count, characters[index] == ":" else {
                throw SourceError(line: line, message: "Expected ':' immediately after ':' to start a comment.")
            }
            index += 1
            while index < characters.count, characters[index] != "\n",
                  characters[index] != "\r\n", characters[index] != "\r" {
                index += 1
            }
        case let digit where digit.isASCII && digit.isNumber:
            while index < characters.count, characters[index].isASCII, characters[index].isNumber {
                index += 1
            }
            tokens.append(.number(String(characters[start..<index])))
        case let letter where letter.isASCII && letter.isLetter:
            while index < characters.count, characters[index].isASCII,
                  characters[index].isLetter || characters[index].isNumber {
                index += 1
            }
            let word = String(characters[start..<index])
            guard word == "print" else {
                throw SourceError(line: line, message: "Unknown word '\(word)'.")
            }
            tokens.append(.printKeyword)
        default:
            throw SourceError(line: line, message: "Unexpected character '\(character)'.")
        }
    }

    return tokens
}

enum Factor {
    case number(String)
    indirect case group(Expression)
}

struct Term {
    let firstFactor: Factor
    let steps: [MultiplicativeStep]
}

struct MultiplicativeStep {
    let operation: MultiplicativeOperator
    let factor: Factor
}

struct AdditiveStep {
    let operation: AdditiveOperator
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

func parseFactor(from remaining: inout ArraySlice<Token>, line: Int, depth: Int, after: String?) throws -> Factor {
    switch remaining.popFirst() {
    case .number(let digits):
        return .number(digits)
    case .leftParen:
        let maximumDepth = 256
        guard depth < maximumDepth else {
            throw SourceError(line: line, message: "Parentheses may nest at most \(maximumDepth) levels.")
        }
        let expression = try parseExpression(from: &remaining, line: line, depth: depth + 1, after: "(")
        guard case .rightParen? = remaining.popFirst() else {
            throw SourceError(line: line, message: "Expected ')' to close the group.")
        }
        return .group(expression)
    default:
        let context = after.map { " after '\($0)'" } ?? ""
        throw SourceError(line: line, message: "Expected a number or '('\(context).")
    }
}

func parseTerm(from remaining: inout ArraySlice<Token>, line: Int, depth: Int, after: String?) throws -> Term {
    let firstFactor = try parseFactor(from: &remaining, line: line, depth: depth, after: after)
    var steps: [MultiplicativeStep] = []
    while case .multiplicativeOperator(let operation)? = remaining.first {
        remaining.removeFirst()
        let factor = try parseFactor(from: &remaining, line: line, depth: depth, after: operation.rawValue)
        steps.append(MultiplicativeStep(operation: operation, factor: factor))
    }
    return Term(firstFactor: firstFactor, steps: steps)
}

func parseExpression(from remaining: inout ArraySlice<Token>, line: Int, depth: Int = 0, after: String? = nil) throws -> Expression {
    let firstTerm = try parseTerm(from: &remaining, line: line, depth: depth, after: after)
    var steps: [AdditiveStep] = []
    while case .additiveOperator(let operation)? = remaining.first {
        remaining.removeFirst()
        let term = try parseTerm(from: &remaining, line: line, depth: depth, after: operation.rawValue)
        steps.append(AdditiveStep(operation: operation, term: term))
    }
    return Expression(firstTerm: firstTerm, steps: steps)
}

func parse(_ tokens: [Token]) throws -> [LocatedInstruction] {
    let lines = tokens.split(omittingEmptySubsequences: false) { token in
        if case .newline = token { return true }
        return false
    }
    var instructions: [LocatedInstruction] = []
    var lastLineRead = 0

    while lastLineRead < lines.count {
        var remaining = lines[lastLineRead]
        lastLineRead += 1
        let line = lastLineRead
        guard let first = remaining.first else { continue }

        let instruction: Instruction
        switch first {
        case .printKeyword:
            remaining.removeFirst()
            instruction = .printBlankLine
        case .number, .leftParen:
            let expression = try parseExpression(from: &remaining, line: line)

            // A leading pipe on the next line supplies the print destination.
            if remaining.isEmpty, lastLineRead < lines.count,
               case .pipe? = lines[lastLineRead].first {
                remaining = lines[lastLineRead]
                lastLineRead += 1
            }

            if let next = remaining.popFirst() {
                guard case .pipe = next else {
                    throw SourceError(line: line, message: "Unexpected \(next) after the expression. Expected '| print' or end of line.")
                }
                guard case .printKeyword? = remaining.popFirst() else {
                    throw SourceError(line: lastLineRead, message: "Expected 'print' after '|'.")
                }
                instruction = .printValue(expression)
            } else {
                instruction = .discardValue(expression)
            }
        case .pipe:
            throw SourceError(line: line, message: "A leading '|' must immediately follow an expression line without a print destination.")
        default:
            throw SourceError(line: line, message: "Expected a number, '(', or 'print' at the start of the line.")
        }

        if let extra = remaining.first {
            throw SourceError(line: lastLineRead, message: "Unexpected \(extra) after a complete instruction.")
        }
        instructions.append(LocatedInstruction(line: line, instruction: instruction))
    }

    return instructions
}

func evaluate(_ expression: Expression, line: Int) throws -> Int64 {
    func evaluateFactor(_ factor: Factor) throws -> Int64 {
        switch factor {
        case .number(let digits):
            guard let value = Int64(digits) else {
                throw SourceError(line: line, message: "Number '\(digits)' is too large. The maximum is \(Int64.max).")
            }
            return value
        case .group(let groupedExpression):
            return try evaluate(groupedExpression, line: line)
        }
    }

    func rangeError(_ calculation: String, tooSmall: Bool) -> SourceError {
        let detail = tooSmall ? "too small. The minimum is \(Int64.min)." : "too large. The maximum is \(Int64.max)."
        return SourceError(line: line, message: "\(calculation) is \(detail)")
    }

    func evaluateTerm(_ term: Term) throws -> Int64 {
        var value = try evaluateFactor(term.firstFactor)
        for step in term.steps {
            let right = try evaluateFactor(step.factor)
            switch step.operation {
            case .multiply:
                let (product, overflow) = value.multipliedReportingOverflow(by: right)
                guard !overflow else {
                    throw rangeError("Product of \(value) and \(right)", tooSmall: (value < 0) != (right < 0))
                }
                value = product
            case .divide:
                guard right != 0 else {
                    throw SourceError(line: line, message: "Cannot divide by zero.")
                }
                let (quotient, overflow) = value.dividedReportingOverflow(by: right)
                guard !overflow else {
                    throw rangeError("Quotient of \(value) and \(right)", tooSmall: false)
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
                throw rangeError("Sum of \(total) and \(right)", tooSmall: right < 0)
            }
            total = sum
        case .subtract:
            let (difference, overflow) = total.subtractingReportingOverflow(right)
            guard !overflow else {
                throw rangeError("Difference of \(total) and \(right)", tooSmall: right > 0)
            }
            total = difference
        }
    }
    return total
}

func writeError(_ message: String) {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
}

func execute(_ instructions: [LocatedInstruction], trace: Bool, echoExpressions: Bool) throws {
    for entry in instructions {
        switch entry.instruction {
        case .printValue(let expression):
            let value = try evaluate(expression, line: entry.line)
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
            let value = try evaluate(expression, line: entry.line)
            if trace {
                writeError("[trace] line \(entry.line): \(value) (discarded)")
            }
            if echoExpressions { print(value) }
        }
    }
}

func runSource(_ source: String, trace: Bool, echoExpressions: Bool = false) throws {
    let tokens = try tokenize(source)
    let instructions = try parse(tokens)
    try execute(instructions, trace: trace, echoExpressions: echoExpressions)
}

@main
struct Unlang {
    static func main() {
        let arguments = CommandLine.arguments.dropFirst()
        if arguments.elementsEqual(["--version"]) {
            print("unlang \(version)")
            return
        }

        do {
            if arguments.isEmpty, isatty(STDIN_FILENO) == 1, isatty(STDOUT_FILENO) == 1 {
                try runREPL { source in
                    try runSource(source, trace: false, echoExpressions: true)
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

            if path == "-" {
                let bytes = try FileHandle.standardInput.readToEnd() ?? Data()
                guard let source = String(data: bytes, encoding: .utf8) else {
                    writeError("Standard input is not valid UTF-8.")
                    exit(EXIT_FAILURE)
                }
                try runSource(source, trace: trace)
            } else {
                let source = try String(contentsOfFile: path, encoding: .utf8)
                try runSource(source, trace: trace)
            }
        } catch {
            writeError(error.localizedDescription)
            exit(EXIT_FAILURE)
        }
    }
}
