import Foundation

let version = "0.1.0"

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
    case arrow
    case printKeyword
    case newline

    var description: String {
        switch self {
        case .number(let digits): "number(\(digits))"
        case .additiveOperator(.add): "plus"
        case .additiveOperator(.subtract): "'-'"
        case .multiplicativeOperator(let operation): "'\(operation.rawValue)'"
        case .arrow: "arrow"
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
        case "-":
            if index < characters.count, characters[index] == ">" {
                index += 1
                tokens.append(.arrow)
            } else {
                tokens.append(.additiveOperator(.subtract))
            }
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

struct Term {
    let firstFactor: String
    let steps: [MultiplicativeStep]
}

struct MultiplicativeStep {
    let operation: MultiplicativeOperator
    let factor: String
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

func parseTerm(_ digits: String, from remaining: inout ArraySlice<Token>, line: Int) throws -> Term {
    var steps: [MultiplicativeStep] = []
    while case .multiplicativeOperator(let operation)? = remaining.first {
        remaining.removeFirst()
        guard case .number(let right)? = remaining.popFirst() else {
            throw SourceError(line: line, message: "Expected a number after '\(operation.rawValue)'.")
        }
        steps.append(MultiplicativeStep(operation: operation, factor: right))
    }
    return Term(firstFactor: digits, steps: steps)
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
        guard let first = remaining.popFirst() else { continue }

        let instruction: Instruction
        switch first {
        case .printKeyword:
            instruction = .printBlankLine
        case .number(let digits):
            let firstTerm = try parseTerm(digits, from: &remaining, line: line)
            var steps: [AdditiveStep] = []
            while case .additiveOperator(let operation)? = remaining.first {
                remaining.removeFirst()
                guard case .number(let right)? = remaining.popFirst() else {
                    throw SourceError(line: line, message: "Expected a number after '\(operation.rawValue)'.")
                }
                let term = try parseTerm(right, from: &remaining, line: line)
                steps.append(AdditiveStep(operation: operation, term: term))
            }
            let expression = Expression(firstTerm: firstTerm, steps: steps)

            // A leading arrow on the next line supplies the print destination.
            if remaining.isEmpty, lastLineRead < lines.count,
               case .arrow? = lines[lastLineRead].first {
                remaining = lines[lastLineRead]
                lastLineRead += 1
            }

            if let next = remaining.popFirst() {
                guard case .arrow = next else {
                    throw SourceError(line: line, message: "Unexpected \(next) after the expression. Expected '-> print' or end of line.")
                }
                guard case .printKeyword? = remaining.popFirst() else {
                    throw SourceError(line: lastLineRead, message: "Expected 'print' after '->'.")
                }
                instruction = .printValue(expression)
            } else {
                instruction = .discardValue(expression)
            }
        case .arrow:
            throw SourceError(line: line, message: "A leading '->' must immediately follow an expression line without a print destination.")
        default:
            throw SourceError(line: line, message: "Expected a number or 'print' at the start of the line.")
        }

        if let extra = remaining.first {
            throw SourceError(line: lastLineRead, message: "Unexpected \(extra) after a complete instruction.")
        }
        instructions.append(LocatedInstruction(line: line, instruction: instruction))
    }

    return instructions
}

func evaluate(_ expression: Expression, line: Int) throws -> Int64 {
    func readNumber(_ digits: String) throws -> Int64 {
        guard let value = Int64(digits) else {
            throw SourceError(line: line, message: "Number '\(digits)' is too large. The maximum is \(Int64.max).")
        }
        return value
    }

    func evaluateTerm(_ term: Term) throws -> Int64 {
        var value = try readNumber(term.firstFactor)
        for step in term.steps {
            let right = try readNumber(step.factor)
            switch step.operation {
            case .multiply:
                let (product, overflow) = value.multipliedReportingOverflow(by: right)
                guard !overflow else {
                    throw SourceError(line: line, message: "Product of \(value) and \(right) is too large. The maximum is \(Int64.max).")
                }
                value = product
            case .divide:
                guard right != 0 else {
                    throw SourceError(line: line, message: "Cannot divide by zero.")
                }
                value /= right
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
                throw SourceError(line: line, message: "Sum of \(total) and \(right) is too large. The maximum is \(Int64.max).")
            }
            total = sum
        case .subtract:
            let (difference, overflow) = total.subtractingReportingOverflow(right)
            guard !overflow else {
                throw SourceError(line: line, message: "Difference of \(total) and \(right) is too small. The minimum is \(Int64.min).")
            }
            total = difference
        }
    }
    return total
}

func writeError(_ message: String) {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
}

func execute(_ instructions: [LocatedInstruction], trace: Bool) throws {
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
        }
    }
}

let arguments = CommandLine.arguments.dropFirst()
if arguments.count == 1, arguments.first == "--version" {
    print("unlang \(version)")
    exit(EXIT_SUCCESS)
}

let trace = arguments.first == "--trace"
let sourceArguments = trace ? arguments.dropFirst() : arguments
guard sourceArguments.count == 1, let path = sourceArguments.first, !path.hasPrefix("-") else {
    writeError("Usage: unlang [--trace] <source-file>\n       unlang --version")
    exit(EXIT_FAILURE)
}

do {
    let source = try String(contentsOfFile: path, encoding: .utf8)
    let tokens = try tokenize(source)
    let instructions = try parse(tokens)
    try execute(instructions, trace: trace)
} catch {
    writeError(error.localizedDescription)
    exit(EXIT_FAILURE)
}
