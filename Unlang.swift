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

struct LexerError: LocalizedError {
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
                throw LexerError(line: line, message: "Expected '>' immediately after '-'.")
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
                throw LexerError(line: line, message: "Unknown word '\(word)'.")
            }
            tokens.append(.printKeyword)
        default:
            throw LexerError(line: line, message: "Unexpected character '\(character)'.")
        }
    }

    return tokens
}

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("Usage: swift Unlang.swift <source-file>\n".utf8))
    exit(EXIT_FAILURE)
}

do {
    let path = CommandLine.arguments[1]
    let source = try String(contentsOfFile: path, encoding: .utf8)
    let tokens = try tokenize(source)

    for token in tokens {
        print(token)
    }
} catch {
    FileHandle.standardError.write(Data("\(error.localizedDescription)\n".utf8))
    exit(EXIT_FAILURE)
}
