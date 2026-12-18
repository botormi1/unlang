import Darwin
import Foundation

private enum TerminalKey {
    case submit, newline, cancel, endOfInput, closed, backspace, delete
    case left, right, older, newer
    case text(String)
    case ignored
}

private func readByte() -> UInt8? {
    var byte: UInt8 = 0
    return read(STDIN_FILENO, &byte, 1) == 1 ? byte : nil
}

private func byteIsReady() -> Bool {
    var input = pollfd(fd: STDIN_FILENO, events: Int16(POLLIN), revents: 0)
    return poll(&input, 1, 50) > 0
}

private func readPaste() -> String {
    let end = Array("\u{1B}[201~".utf8)
    var bytes: [UInt8] = []
    while let byte = readByte() {
        bytes.append(byte)
        if bytes.suffix(end.count).elementsEqual(end) {
            bytes.removeLast(end.count)
            break
        }
    }

    let text = String(decoding: bytes, as: UTF8.self)
        .replacingOccurrences(of: "\r\n", with: "\n")
        .replacingOccurrences(of: "\r", with: "\n")
        .replacingOccurrences(of: "\t", with: "    ")
    return String(text.unicodeScalars.filter { $0 == "\n" || !CharacterSet.controlCharacters.contains($0) })
}

private func readEscape() -> TerminalKey {
    guard byteIsReady(), let prefix = readByte() else { return .ignored }
    if prefix == 0x0D || prefix == 0x0A { return .newline }
    guard prefix == 91 || prefix == 79 else { return .ignored }

    var bytes: [UInt8] = []
    while bytes.count < 32, byteIsReady(), let byte = readByte() {
        bytes.append(byte)
        if (0x40...0x7E).contains(byte) { break }
    }

    switch String(decoding: bytes, as: UTF8.self) {
    case "A": return .older
    case "B": return .newer
    case "C": return .right
    case "D": return .left
    case "3~": return .delete
    case "13u", "13;1u": return .submit
    case "13;2u", "13;2~", "27;2;13~": return .newline
    case "99;5u": return .cancel
    case "100;5u": return .endOfInput
    case "106;5u": return .newline
    case "200~": return .text(readPaste())
    default: return .ignored
    }
}

private func readKey() -> TerminalKey {
    guard let byte = readByte() else { return .closed }
    switch byte {
    case 0x03: return .cancel
    case 0x04: return .endOfInput
    case 0x08, 0x7F: return .backspace
    case 0x09: return .text("    ")
    case 0x0A: return .newline
    case 0x0D: return .submit
    case 0x1B: return readEscape()
    case 0x20...0x7E: return .text(String(UnicodeScalar(byte)))
    case 0xC2...0xF4:
        let count = byte < 0xE0 ? 2 : byte < 0xF0 ? 3 : 4
        var bytes = [byte]
        for _ in 1..<count {
            guard let next = readByte() else { break }
            bytes.append(next)
        }
        return String(bytes: bytes, encoding: .utf8).map(TerminalKey.text) ?? .ignored
    default: return .ignored
    }
}

private func cellWidth(_ character: Character) -> Int {
    character.unicodeScalars.reduce(0) { width, scalar in
        width + max(0, Int(wcwidth(Int32(scalar.value))))
    }
}

private func writeTerminal(_ text: String) {
    print(text, terminator: "")
    fflush(stdout)
}

private struct EntryEditor {
    var text: [Character] = []
    var cursor = 0
    var history: [String] = []
    var historyIndex = 0
    var draft = ""
    var screenRow = 0

    mutating func redraw() {
        var size = winsize()
        _ = ioctl(STDOUT_FILENO, TIOCGWINSZ, &size)
        let width = size.ws_col > 0 ? max(4, Int(size.ws_col)) : 80
        let height = size.ws_row > 0 ? max(1, Int(size.ws_row) - 1) : 23

        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
        let beforeCursor = text.prefix(cursor)
        let row = beforeCursor.count(where: { $0 == "\n" })
        let lineStart = beforeCursor.lastIndex(of: "\n").map { $0 + 1 } ?? 0
        let firstRow = max(0, row - height + 1)
        let visible = lines.dropFirst(firstRow).prefix(height)

        var output = "\r"
        if screenRow > 0 { output += "\u{1B}[\(screenRow)A" }
        output += "\u{1B}[J"

        var cursorColumn = 2
        for (index, line) in visible.enumerated() {
            let lineNumber = firstRow + index
            if index > 0 { output += "\r\n" }
            output += lineNumber == 0 ? "> " : ". "

            var start = line.startIndex
            if lineNumber == row {
                cursorColumn += text[lineStart..<cursor].reduce(0) { $0 + cellWidth($1) }
                while cursorColumn >= width - 1, start < cursor {
                    cursorColumn -= cellWidth(line[start])
                    start += 1
                }
            }
            var column = 2
            for character in line[start...] {
                column += cellWidth(character)
                guard column < width else { break }
                output.append(character)
            }
        }

        screenRow = row - firstRow
        let rowsBelow = visible.count - 1 - screenRow
        if rowsBelow > 0 { output += "\u{1B}[\(rowsBelow)A" }
        output += "\r\u{1B}[\(cursorColumn)C"
        writeTerminal(output)
    }

    mutating func finishLine() {
        cursor = text.count
        redraw()
        writeTerminal("\r\n")
        screenRow = 0
    }

    mutating func moveInHistory(by offset: Int) {
        let next = historyIndex + offset
        guard (0...history.count).contains(next) else { return }
        if historyIndex == history.count { draft = String(text) }
        historyIndex = next
        text = Array(next == history.count ? draft : history[next])
        cursor = text.count
    }

    mutating func eraseCurrentLine() {
        let start = text[..<cursor].lastIndex(of: "\n").map { $0 + 1 } ?? 0
        let end = text[cursor...].firstIndex(of: "\n") ?? text.endIndex
        text.removeSubrange(start..<end)
        cursor = start
    }

    mutating func reset() {
        text.removeAll()
        cursor = 0
        draft = ""
        historyIndex = history.count
    }
}

func runREPL(evaluate: (String) throws -> Void) throws {
    _ = setlocale(LC_CTYPE, "")
    var savedTerminal = termios()
    guard tcgetattr(STDIN_FILENO, &savedTerminal) == 0 else { throw POSIXError(.ENOTTY) }
    var editingTerminal = savedTerminal
    cfmakeraw(&editingTerminal)
    editingTerminal.c_oflag = savedTerminal.c_oflag
    guard tcsetattr(STDIN_FILENO, TCSANOW, &editingTerminal) == 0 else {
        throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }

    // Enable bracketed paste and request distinct escape codes for modified keys.
    writeTerminal("\u{1B}[?2004h\u{1B}[>1uUnlang. Type .quit to exit.\n")
    defer {
        writeTerminal("\u{1B}[<u\u{1B}[?2004l")
        _ = tcsetattr(STDIN_FILENO, TCSANOW, &savedTerminal)
    }

    var editor = EntryEditor()
    var previousWasCancel = false
    while true {
        editor.redraw()
        let key = readKey()
        let repeatedCancel = previousWasCancel
        if case .ignored = key { continue }
        previousWasCancel = false

        switch key {
        case .submit:
            editor.finishLine()
            let source = String(editor.text)
            if source == ".quit" { return }
            if !source.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                if editor.history.last != source { editor.history.append(source) }
                do {
                    try evaluate(source)
                } catch {
                    writeSourceError(error, sourceName: "<repl>")
                }
            }
            editor.reset()
        case .newline:
            editor.text.insert("\n", at: editor.cursor)
            editor.cursor += 1
        case .cancel:
            if repeatedCancel {
                editor.reset()
            } else {
                editor.eraseCurrentLine()
                previousWasCancel = true
            }
        case .endOfInput:
            if editor.text.isEmpty {
                editor.finishLine()
                return
            }
            if editor.cursor < editor.text.count { editor.text.remove(at: editor.cursor) }
        case .closed:
            return
        case .backspace:
            if editor.cursor > 0 {
                editor.cursor -= 1
                editor.text.remove(at: editor.cursor)
            }
        case .delete:
            if editor.cursor < editor.text.count { editor.text.remove(at: editor.cursor) }
        case .left:
            editor.cursor = max(0, editor.cursor - 1)
        case .right:
            editor.cursor = min(editor.text.count, editor.cursor + 1)
        case .older:
            editor.moveInHistory(by: -1)
        case .newer:
            editor.moveInHistory(by: 1)
        case .text(let text):
            editor.text.insert(contentsOf: text, at: editor.cursor)
            editor.cursor += text.count
        case .ignored:
            continue
        }
    }
}
