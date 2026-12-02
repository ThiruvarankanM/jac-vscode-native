import from "vscode" { window, workspace, commands, languages, extensions, Uri, DiagnosticSeverity, ConfigurationTarget }
import from "path" { join }
import from ..harness { Suite, expect, expect_eq, wait_for, sleep }

glob EXT_ID: str = "jaseci-labs.jaclang-extension";

def fixture(name: str) -> any {
    return Uri.file(join(workspace.workspaceFolders[0].uri.fsPath, name));
}

async def open_doc(name: str) -> any {
    doc = await workspace.openTextDocument(fixture(name));
    await window.showTextDocument(doc);
    return doc;
}

def setting(key: str) -> any {
    config: any = workspace.getConfiguration("jaclang-extension");
    read_fn: any = config["get"];
    return read_fn(key);
}

async def set_setting(key: str, value: any) {
    config: any = workspace.getConfiguration("jaclang-extension");
    write_fn: any = config["update"];
    await write_fn(key, value, ConfigurationTarget.Workspace);
}

async def:pub run {
    ext = extensions.getExtension(EXT_ID);
    api: any = await ext.activate();
    suite = Suite(title="Jac extension (real VS Code)");

    suite.add_case("registers every contributed command", lambda -> any {
        return check_commands(ext);
    });
    suite.add_case("finds a jac environment and starts the language server", lambda -> any {
        return check_startup(api);
    });
    suite.add_case("reports type errors from the language server", lambda -> any {
        return check_diagnostics();
    });
    suite.add_case("getJacPath / getPythonPath commands return real paths", lambda -> any {
        return check_path_commands(api);
    });
    suite.add_case("toggle developer mode flips the real setting", lambda -> any {
        return check_dev_mode();
    });
    suite.add_case("lintfix formats a messy file", lambda -> any {
        return check_lintfix();
    });
    suite.add_case("token inspector runs on a jac file", lambda -> any {
        return check_inspector();
    });
    suite.add_case("visual debugger opens a webview", lambda -> any {
        return check_visualizer();
    });
    suite.add_case("syntaxHighlightingOnly stops and restarts the server live", lambda -> any {
        return check_highlight_only(api);
    });
    suite.add_case("restart command brings the server back", lambda -> any {
        return check_restart(api);
    });

    failures = await suite.run_all();
    if failures {
        raise Exception(f"{failures} integration test(s) failed");
    }
}

async def check_commands(ext: any) {
    all_cmds: list[str] = await commands.getCommands(True);
    for c in ext.packageJSON.contributes.commands {
        expect(c.command in all_cmds, f"command not registered: {c.command}");
    }
    expect("extension.jaclang-extension.getJacPath" in all_cmds, "getJacPath not registered");
}

async def check_startup(api: any) {
    started = await api.ready;
    expect(started, "language server did not start (api.ready resolved false)");
    env_manager = api.getEnvManager();
    expect(env_manager.get_jac_path(), "no jac path selected");
    expect(env_manager.get_version(), "jac version was not detected");
    expect(api.getLspManager().is_running(), "client is not running");
}

async def check_diagnostics {
    doc = await open_doc("type_error.jac");
    found = await wait_for(lambda -> any {
        return len([d for d in languages.getDiagnostics(doc.uri) if d.severity == DiagnosticSeverity.Error]) > 0;
    }, 60000);
    expect(found, "no error diagnostics for type_error.jac");
    clean = await open_doc("hello.jac");
    await sleep(1500);
    errors = [d for d in languages.getDiagnostics(clean.uri) if d.severity == DiagnosticSeverity.Error];
    expect_eq(len(errors), 0, "errors in hello.jac");
}

async def check_path_commands(api: any) {
    jac_path = await commands.executeCommand("extension.jaclang-extension.getJacPath");
    expect_eq(jac_path, api.getEnvManager().get_jac_path(), "getJacPath");
    py = await commands.executeCommand("extension.jaclang-extension.getPythonPath");
    expect(py and "python" in py, f"getPythonPath returned {py}");
}

async def check_dev_mode {
    before = bool(setting("developerMode"));
    await commands.executeCommand("jaclang-extension.toggleDeveloperMode");
    ok = await wait_for(lambda -> any { return bool(setting("developerMode")) != before; }, 5000);
    expect(ok, "developerMode did not change");
    await commands.executeCommand("jaclang-extension.toggleDeveloperMode");
    ok = await wait_for(lambda -> any { return bool(setting("developerMode")) == before; }, 5000);
    expect(ok, "developerMode did not toggle back");
}

async def check_lintfix {
    doc = await open_doc("messy.jac");
    original = doc.getText();
    try {
        await commands.executeCommand("jac.lintfixFormat");
        changed = await wait_for(lambda -> any { return doc.getText() != original; }, 20000);
        expect(changed, "lintfix did not change messy.jac");
        expect("def greet(name: str) -> str" in doc.getText(), f"unexpected result:\n{doc.getText()}");
    } finally {
        await commands.executeCommand("workbench.action.files.revert");
    }
}

async def check_inspector {
    await open_doc("hello.jac");
    await commands.executeCommand("jaclang-extension.inspectTokenScopes");
}

async def check_visualizer {
    await commands.executeCommand("jaclang-extension.visualizeGraph");
    found = await wait_for(lambda -> any {
        for group in window.tabGroups.all {
            for tab in group.tabs {
                if tab.label == "Jac Visual Debugger" {
                    return True;
                }
            }
        }
        return False;
    }, 5000);
    expect(found, "Jac Visual Debugger tab did not open");
}

async def check_highlight_only(api: any) {
    lsp = api.getLspManager();
    await set_setting("syntaxHighlightingOnly", True);
    stopped = await wait_for(lambda -> any { return not lsp.is_running(); }, 15000);
    expect(stopped, "server still running in highlight-only mode");
    await set_setting("syntaxHighlightingOnly", None);
    restarted = await wait_for(lambda -> any { return lsp.is_running(); }, 60000);
    expect(restarted, "server did not come back after leaving highlight-only mode");
}

async def check_restart(api: any) {
    ok = await commands.executeCommand("jaclang-extension.restartLanguageServer");
    expect(ok, "restart command returned false");
    expect(api.getLspManager().is_running(), "server not running after restart");
}
