#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

swift tests/RunTests.swift
mkdir -p "$HOME/.local/bin"
install -m 755 .build/unlang "$HOME/.local/bin/unlang"

work_dir=$(mktemp -d "$PWD/.build/install.XXXXXX")
trap 'rm -rf "$work_dir"' EXIT

printf '5\n20\n7\n' > "$work_dir/expected"
"$HOME/.local/bin/unlang" script.unlang > "$work_dir/actual"
diff -u "$work_dir/expected" "$work_dir/actual"
"$HOME/.local/bin/unlang" - < script.unlang > "$work_dir/actual-stdin"
diff -u "$work_dir/expected" "$work_dir/actual-stdin"
printf '%s\n' 'Installed unlang passed the file and standard input checks.'

status=0
"$HOME/.local/bin/unlang" examples/missing-operand.unlang > "$work_dir/actual" 2> "$work_dir/diagnostic" || status=$?
if [ "$status" -ne 1 ] || [ -s "$work_dir/actual" ]; then
    printf '%s\n' 'Expected the diagnostic example to fail with status 1 and no standard output.' >&2
    exit 1
fi
cat > "$work_dir/expected" <<'DIAGNOSTIC'
Error: Expected a number or '(' after '+', but found '.'.
 --> examples/missing-operand.unlang:1:5
  |
1 | 2 + .
  |     ^
  = Try replacing the marked character with a number, such as 3.
DIAGNOSTIC
diff -u "$work_dir/expected" "$work_dir/diagnostic"
printf '%s\n' 'Installed unlang reported the expected message, source line, and caret.'

vscode_app_cli='/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code'
if command -v code >/dev/null 2>&1; then
    vscode_cli=code
elif [ -x "$vscode_app_cli" ]; then
    vscode_cli=$vscode_app_cli
else
    printf '%s\n' 'VS Code extension update failed: install VS Code or add its code command to PATH.' >&2
    exit 1
fi

extension_id=botormi1.unlang
extension_dir="$PWD/vscode-extension"
grammar_path=syntaxes/unlang.tmLanguage.json

if ! command -v node >/dev/null 2>&1; then
    printf '%s\n' 'VS Code extension update failed: install Node.js 22 or newer with npm.' >&2
    exit 1
fi

extension_is_current() {
    installed_dir=$("$vscode_cli" --locate-extension "$extension_id") || return 1
    [ -n "$installed_dir" ] &&
        cmp -s "$extension_dir/$grammar_path" "$installed_dir/$grammar_path" &&
        node --input-type=module - "$extension_dir/package.json" "$installed_dir/package.json" <<'JS'
import { readFileSync } from "node:fs";
import { isDeepStrictEqual } from "node:util";

const [sourcePath, installedPath] = process.argv.slice(2);
const source = JSON.parse(readFileSync(sourcePath, "utf8"));
const installed = JSON.parse(readFileSync(installedPath, "utf8"));
delete installed.__metadata;
process.exitCode = isDeepStrictEqual(source, installed) ? 0 : 1;
JS
}

if extension_is_current; then
    printf '%s\n' 'Unlang syntax highlighting is already current in VS Code.'
    exit 0
fi

if ! command -v npx >/dev/null 2>&1; then
    printf '%s\n' 'VS Code extension update failed: install Node.js 22 or newer with npm.' >&2
    exit 1
fi

vsix="$work_dir/unlang.vsix"
if ! (cd "$extension_dir" && npx --yes @vscode/vsce@4.1.1 package --out "$vsix" --allow-missing-repository) ||
    ! "$vscode_cli" --install-extension "$vsix" --force ||
    ! extension_is_current; then
    printf '%s\n' 'VS Code extension update failed. Fix the error above and rerun ./scripts/build-and-install.sh from the project root.' >&2
    exit 1
fi
printf '%s\n' 'Installed Unlang syntax highlighting in VS Code.'
