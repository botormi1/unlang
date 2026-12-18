import Foundation

enum Token: CustomStringConvertible {
    case number(String)
    case plus
    case arrow
    case printKeyword
    case newline

    var description: String {
        switch self {
        case .number(let digits): "number(\(digits))"
        case .plus: "plus"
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
            tokens.append(.plus)
        case "-":
            guard index < characters.count, characters[index] == ">" else {
                throw SourceError(line: line, message: "Expected '>' immediately after '-'.")
            }
            index += 1
            tokens.append(.arrow)
        case ":":
            guard index < characters.count, characters[index] == ":" else {
                throw SourceError(line: line, message: "Expected ':' immediately after ':' to start a comment.")
            }
            switch tokens.last {
            case nil, .newline?:
                break
            default:
                throw SourceError(line: line, message: "A comment must start on its own line.")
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

enum Expression {
    case number(String)
    case addition(String, String)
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

func parse(_ tokens: [Token]) throws -> [LocatedInstruction] {
    let lines = tokens.split(omittingEmptySubsequences: false) { token in
        if case .newline = token { return true }
        return false
    }
    var instructions: [LocatedInstruction] = []

    for (offset, tokensOnLine) in lines.enumerated() {
        let line = offset + 1
        var remaining = tokensOnLine
        guard let first = remaining.popFirst() else { continue }

        let instruction: Instruction
        switch first {
        case .printKeyword:
            instruction = .printBlankLine
        case .number(let digits):
            let expression: Expression
            if case .plus? = remaining.first {
                remaining.removeFirst()
                guard case .number(let right)? = remaining.popFirst() else {
                    throw SourceError(line: line, message: "Expected a number after '+'.")
                }
                expression = .addition(digits, right)
            } else {
                expression = .number(digits)
            }

            if let next = remaining.popFirst() {
                guard case .arrow = next else {
                    throw SourceError(line: line, message: "Unexpected \(next) after the expression. Expected '-> print' or end of line.")
                }
                guard case .printKeyword? = remaining.popFirst() else {
                    throw SourceError(line: line, message: "Expected 'print' after '->'.")
                }
                instruction = .printValue(expression)
            } else {
                instruction = .discardValue(expression)
            }
        default:
            throw SourceError(line: line, message: "Expected a number or 'print' at the start of the line.")
        }

        if let extra = remaining.first {
            throw SourceError(line: line, message: "Unexpected \(extra) after a complete instruction.")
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

    switch expression {
    case .number(let digits):
        return try readNumber(digits)
    case .addition(let leftDigits, let rightDigits):
        let left = try readNumber(leftDigits)
        let right = try readNumber(rightDigits)
        let (sum, overflow) = left.addingReportingOverflow(right)
        guard !overflow else {
            throw SourceError(line: line, message: "Sum of \(left) and \(right) is too large. The maximum is \(Int64.max).")
        }
        return sum
    }
}

func execute(_ instructions: [LocatedInstruction]) throws {
    for entry in instructions {
        switch entry.instruction {
        case .printValue(let expression):
            let value = try evaluate(expression, line: entry.line)
            print(value)
        case .printBlankLine:
            print()
        case .discardValue(let expression):
            _ = try evaluate(expression, line: entry.line)
        }
    }
}

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("Usage: swift Unlang.swift <source-file>\n".utf8))
    exit(EXIT_FAILURE)
}

do {
    let path = CommandLine.arguments[1]
    let source = try String(contentsOfFile: path, encoding: .utf8)
    let tokens = try tokenize(source)
    let instructions = try parse(tokens)
    try execute(instructions)
} catch {
    FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
    exit(EXIT_FAILURE)
}
