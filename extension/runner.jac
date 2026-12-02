import from "vscode" { window, env as vsenv }
import from .constants { TERMINAL_NAME }
import from .platform { is_windows }
import from .proc { run_file }

glob SERVE_CMD_RE: any = new(RegExp, "^\\s+serve\\s", "m");

# jac path -> serve args; `jac serve` was folded into `jac run --serve`.
glob serve_cache: dict[str, list[str]] = {};

def:pub shell_kind(shell_path: str) -> str {
    name = (shell_path or "").replace("\\", "/").split("/")[-1].lower();
    if name.startswith("pwsh") or name.startswith("powershell") {
        return "pwsh";
    }
    if name.startswith("cmd") {
        return "cmd";
    }
    if not name and is_windows() {
        return "pwsh";
    }
    return "posix";
}

def:pub quote_arg(arg: str, kind: str) -> str {
    if kind == "pwsh" {
        return "'" + arg.replace("'", "''") + "'";
    }
    if kind == "cmd" {
        return "\"" + arg + "\"";
    }
    return "'" + arg.replace("'", "'\\''") + "'";
}

# PowerShell treats a quoted first word as a string, so it needs the & call operator.
def:pub build_command_line(jac_path: str, args: list[str], kind: str) -> str {
    exe = quote_arg(jac_path, kind);
    line = " ".join([exe] + [a if a.startswith("-") or a.isalnum() else quote_arg(a, kind) for a in args]);
    return "& " + line if kind == "pwsh" else line;
}

def:pub serve_args_from_help(help_text: str) -> list[str] {
    return ["serve"] if SERVE_CMD_RE.test(help_text) else ["run", "--serve"];
}

async def:pub serve_args(jac_path: str) -> list[str] {
    cached = serve_cache.get(jac_path);
    if cached {
        return cached;
    }
    r: any = await run_file(jac_path, ["--help"], 15000);
    if not r.ok and not r.stdout {
        return ["run", "--serve"];
    }
    found = serve_args_from_help(r.stdout + "\n" + r.stderr);
    serve_cache[jac_path] = found;
    return found;
}

def get_terminal -> any {
    for t in window.terminals {
        if t.name == TERMINAL_NAME and t.exitStatus == None {
            return t;
        }
    }
    return window.createTerminal(TERMINAL_NAME);
}

# Saves the file first: running stale disk contents is a common surprise.
async def:pub active_jac_file -> any {
    editor: any = window.activeTextEditor;
    if not editor or editor.document.languageId != "jac" {
        window.showErrorMessage("Open a Jac file first.");
        return None;
    }
    doc = editor.document;
    if doc.isUntitled {
        window.showErrorMessage("Save this file before running it.");
        return None;
    }
    if doc.isDirty and not await doc.save() {
        return None;
    }
    return doc;
}

async def:pub run_in_terminal(jac_path: str, sub_args: list[str]) -> bool {
    doc: any = await active_jac_file();
    if not doc {
        return False;
    }
    terminal = get_terminal();
    terminal.show();
    terminal.sendText(build_command_line(jac_path, sub_args + [doc.uri.fsPath], shell_kind(vsenv.shell)));
    return True;
}
