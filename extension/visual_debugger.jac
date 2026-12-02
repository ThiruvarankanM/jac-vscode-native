import from "vscode" { window, debug, commands, Uri, ViewColumn }
import from "fs/promises" { readFile }
import from "crypto" { randomBytes }
import from "buffer" { Buffer }
import from .constants { CMD_VISUALIZE }

glob VIEW_TYPE: str = "jacvisWebview",
     PYTHON_DEBUG_TYPES: list[str] = ["debugpy", "python"],
     # jaclang.runtimelib was renamed to jaclang.runtime; try the current name first.
     BUILTIN_MODULES: list[str] = ["jaclang.runtime.builtin", "jaclang.runtimelib.builtin"];

# Base64 keeps the JSON intact through the debugger's repr() of the result string.
def:pub graph_expression(module: str) -> str {
    return (
        "__import__('base64').b64encode(__import__('" + module + "', fromlist=['printgraph'])"
        + ".printgraph(format='json').encode()).decode()"
    );
}

def:pub decode_graph_result(result: str) -> any {
    text = (result or "").strip();
    if len(text) >= 2 and text[0] == text[-1] and text[0] in ["'", "\""] {
        text = text[1:-1];
    }
    raw: any = Buffer.from(text, "base64").toString("utf8");
    return JSON.parse(raw);
}

def:pub fill_template(html: str, values: dict[str, str]) -> str {
    out: any = html;
    for key in values {
        out = out.split("{{" + key + "}}").join(values[key]);
    }
    return out;
}

obj:pub VisualDebugger {
    has context: any,
        panel: any = None,
        busy: bool = False,
        pending: any = None;

    def register {
        subs = self.context.subscriptions;
        subs.append(commands.registerCommand(CMD_VISUALIZE, lambda { self.open(); }));
        subs.append(debug.onDidStartDebugSession(lambda (s: any) { self.refresh(s, "init"); }));
        subs.append(debug.onDidChangeActiveStackItem(lambda (item: any) { self.refresh(item.session if item else None, "update", item); }));
        subs.append(debug.onDidTerminateDebugSession(lambda (s: any) { self.pending = None; self.post({"command": "clear"}); }));
    }

    async def open {
        if self.panel {
            self.panel.reveal(ViewColumn.Two, True);
            return;
        }
        vendor = Uri.joinPath(self.context.extensionUri, "vendor");
        media = Uri.joinPath(self.context.extensionUri, "media");
        self.panel = window.createWebviewPanel(
            VIEW_TYPE, "Jac Visual Debugger", {"viewColumn": ViewColumn.Two, "preserveFocus": True},
            {"enableScripts": True, "retainContextWhenHidden": True, "localResourceRoots": [vendor, media]}
        );
        self.panel.onDidDispose(lambda { self.panel = None; });
        self.panel.webview.html = await self.render_html(vendor);
        session: any = debug.activeDebugSession;
        if session {
            await self.refresh(session, "init");
        }
    }

    async def render_html(vendor: any) -> str {
        html_path = Uri.joinPath(self.context.extensionUri, "media", "visual_debugger.html").fsPath;
        html: str = await readFile(html_path, "utf8");
        webview = self.panel.webview;
        return fill_template(html, {
            "cspSource": webview.cspSource,
            "nonce": randomBytes(16).toString("hex"),
            "visUri": str(webview.asWebviewUri(Uri.joinPath(vendor, "vis-network.min.js")))
        });
    }

    def post(message: dict[str, any]) {
        if self.panel {
            self.panel.webview.postMessage(message);
        }
    }

    # While one refresh runs, only the newest request waits; so fast stepping ends on the right frame.
    async def refresh(session: any, command: str, item: any = None) {
        if not self.panel or not session or session.type not in PYTHON_DEBUG_TYPES {
            return;
        }
        if self.busy {
            self.pending = [session, command, item];
            return;
        }
        self.busy = True;
        try {
            data = await self.graph_data(session, item.frameId if item else None);
            if data {
                self.post({"command": command, "data": data});
            }
        } finally {
            self.busy = False;
        }
        if self.pending {
            (next_session, next_command, next_item) = self.pending;
            self.pending = None;
            await self.refresh(next_session, next_command, next_item);
        }
    }

    async def top_frame_id(session: any) -> any {
        threads: any = await session.customRequest("threads");
        if not threads or not threads.threads {
            return None;
        }
        trace: any = await session.customRequest("stackTrace", {"threadId": threads.threads[0].id, "levels": 1});
        if not trace or not trace.stackFrames {
            return None;
        }
        return trace.stackFrames[0].id;
    }

    # Uses the frame the user selected in the Call Stack, else the top frame.
    # Returns None while the program is running or not paused in Jac code; that is normal, not an error.
    async def graph_data(session: any, selected_frame: any = None) -> any {
        frame_id = selected_frame;
        if frame_id == None {
            try {
                frame_id = await self.top_frame_id(session);
            } except Exception {
                return None;
            }
        }
        if frame_id == None {
            return None;
        }
        last_error = "";
        for module in BUILTIN_MODULES {
            try {
                resp: any = await session.customRequest(
                    "evaluate", {"expression": graph_expression(module), "frameId": frame_id, "context": "clipboard"}
                );
                return decode_graph_result(resp.result);
            } except Exception as e {
                last_error = str(e);
            }
        }
        self.post({"command": "status", "text": f"Could not read the Jac graph: {last_error}"});
        return None;
    }
}
