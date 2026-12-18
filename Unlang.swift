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

enum Instruction {
    case printNumber(String)
    case printBlankLine
    case discardNumber(String)
}

func parse(_ tokens: [Token]) throws -> [Instruction] {
    let lines = tokens.split(omittingEmptySubsequences: false) { token in
        if case .newline = token { return true }
        return false
    }
    var instructions: [Instruction] = []

    for (offset, tokensOnLine) in lines.enumerated() {
        let line = offset + 1
        var remaining = tokensOnLine
        guard let first = remaining.popFirst() else { continue }

        let instruction: Instruction
        switch first {
        case .printKeyword:
            instruction = .printBlankLine
        case .number(let digits):
            if let next = remaining.popFirst() {
                guard case .arrow = next else {
                    throw SourceError(line: line, message: "Unexpected \(next) after \(digits). Expected '-> print' or end of line.")
                }
                guard case .printKeyword? = remaining.popFirst() else {
                    throw SourceError(line: line, message: "Expected 'print' after '->'.")
                }
                instruction = .printNumber(digits)
            } else {
                instruction = .discardNumber(digits)
            }
        default:
            throw SourceError(line: line, message: "Expected a number or 'print' at the start of the line.")
        }

        if let extra = remaining.first {
            throw SourceError(line: line, message: "Unexpected \(extra) after a complete instruction.")
        }
        instructions.append(instruction)
    }

    return instructions
}

func execute(_ instructions: [Instruction]) {
    for instruction in instructions {
        switch instruction {
        case .printNumber(let digits):
            print(digits)
        case .printBlankLine:
            print()
        case .discardNumber:
            continue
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
    execute(instructions)
} catch {
    FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
    exit(EXIT_FAILURE)
}
