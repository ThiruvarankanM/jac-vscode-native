# Bugs found while rebuilding the extension

Two lists. The first is bugs in the official extension (`jaseci-labs/jac-vscode`, `2026.11.26`, `be5f44a`) that this rewrite fixes. The second is bugs in the Jac compiler and runtime (jac 0.40.3) that we hit while writing an extension in Jac, with the workaround used.

## 1. Official extension

### Debugging

| Bug | Where | Fix here |
|---|---|---|
| Debug launches debugpy with the `jac` binary as `program`. The single `jac` binary is a Python that ignores `PYTHONPATH`, so debugpy can't load into it, and on Windows `jac.exe` isn't a script at all. | `src/commands/index.ts:38`, `package.json` launch snippets | Ask `jac -c` for its embedded interpreter and `sys.path`, then launch that with `module: jaclang` (`extension/debugger.jac`) |
| The `jacdebug` debug type is declared but nothing resolves it. A `launch.json` using it does nothing. | `package.json:175` | `JacDebugProvider` turns it into a debugpy config |
| `extensionDependencies` on `ms-python.python` blocks activation without it, even for people who never debug | `package.json:266` | Dropped. Debug asks to install `ms-python.debugpy` only when used |
| The visual debugger calls `jaclang.runtimelib.builtin.printgraph`, which was renamed to `jaclang.runtime.builtin` | `src/visual_debugger/visdbg.ts:56` | Try the new module, fall back to the old |
| Graph JSON is parsed with `result.slice(1, -1)`, which breaks on escaped quotes | `src/visual_debugger/visdbg.ts:64` | Decode the repr properly |
| The graph shows toasts for any debug session, Python or not | `visdbg.ts` | Only Jac/debugpy sessions |
| The graph always uses the top frame, not the one selected in Call Stack | `visdbg.ts` | Uses the selected frame |
| Stale nodes stay after the graph shrinks | webview | Nodes and edges replaced on each update |
| The webview HTML is read from a path that doesn't exist once bundled; `stablize` typo; vis-network loaded from unpkg with no version pin and no CSP | `src/webview/visualDebugger.ts` | Bundled `vendor/vis-network.min.js`, strict CSP with a nonce |

### Environment and version detection

| Bug | Fix here |
|---|---|
| Version regex misses the new `jac 0.40.3  (Darwin arm64)` format, and pre-releases compare as `NaN` | One parser for both formats, a proper pre-release compare |
| Windows: `Lib/site-packages` dist-info is never checked, so every version needs a subprocess | Checks both layouts |
| Symlinked installs show up twice in the QuickPick | De-duplicated by real path |
| With no folder open, discovery walks `process.cwd()`, which is `/` when VS Code starts from the Dock (`src/environment/manager.ts:39`) | Skipped when there's no workspace folder |
| On Windows a bare `jac` setting is never found: PATH lookup doesn't try `.exe`/PATHEXT, reads only `PATH` (not `Path`), and accepts a folder named `jac` (`src/utils/envDetection.ts:205`) | PATHEXT-aware `which`, both variables, regular files only |
| A manually entered path isn't marked as "Currently Active" | Marked |
| QuickPick title and status bar show a stale version while the list shows the new one (issue #102) | Title and status bar re-synced from the list once versions load |
| A source build (`zig-out/bin/jac`) reports the version it was built with, not the repo's `jac.toml`, and is labelled "Global" (issue #102) | Live `jac.toml` version, labelled Dev with the repo name |
| Every window start runs `jac --version` on every install | Version read from jac's runtime cache (`rt/<hash16>/site/jaclang-*.dist-info`, both cache layouts, `~/Library/Caches/jac` on macOS), then remembered in `~/.cache/jac-vscode/versions.json`, keyed by the binary's `JACBIN01` trailer hash |
| Older side-by-side binaries (`jac-0.34.17`), uv/pipx/pyenv installs and app venvs are never listed | Discovered |
| `jac --version` timeout too short on a cold first run (official PR #101 raises it) | 30s |
| `~` shortening uses `startsWith(home)`, so `/Users/bobby` becomes `~by` for user `bob` | Only when followed by a separator |

### Commands and language server

| Bug | Where | Fix here |
|---|---|---|
| Toggle Developer Mode always writes the user setting, so a workspace value hides it and the toggle does nothing | `src/commands/index.ts:69` | Writes where the value is set |
| Lintfix refuses to run on any error, including type errors it could still format | `src/commands/index.ts:103` | Runs, and warns about syntax errors only when nothing changed |
| Serve runs `jac serve`, which no longer exists (now `jac run --serve`) | `src/commands/index.ts:48` | Detects which one the installed jac has |
| `syntaxHighlightingOnly` needs a window reload | `src/extension.ts:22` | Applied live |
| A new output channel per LSP restart; a failed start leaves the client set; a "Jac Language Server started!" popup every time | `src/lsp/lsp_manager.ts:28,41` | One channel, client cleared on failure, status bar message |
| The token inspector makes a new output channel per run, leaves `\r` in tokens, and reports tokens with their surrounding spaces (`"  x "` at 1:1-5 instead of `"x"` at 1:3-4) | `src/commands/inspectTokenScopes.ts:74,121` | One channel, CRLF split, trimmed tokens with exact columns |
| Unquoted file path in the run terminal breaks on spaces | `src/utils/jacRunner.ts` | Shell-aware quoting (bash, zsh, fish, PowerShell, cmd) |
| Listeners are never disposed | | All go through `context.subscriptions` |

## 2. Jac compiler and runtime (jac 0.40.3, JavaScript target)

| Bug | Effect | Workaround |
|---|---|---|
| `obj.get(...)`, `.update`, `.clear`, `.pop`, `.keys` ... on any plain JS object runs the Python dict method instead of the object's own function | VS Code's `getConfiguration()` and output channels are plain objects, so `config.get()` always returned the default and `update`/`clear` did nothing. `Reflect.get` is hit too | `extension/host.jac`: `call_host(target, name, args)` reads the method by subscript and calls it with `Reflect.apply` |
| `def init` in an `obj` silently replaces the generated constructor | The type checker then reports "Named argument does not match" at every construction | Name it `initialize` |
| JavaScript reserved words aren't renamed | `import ... as debugger` produces JS that esbuild rejects | Rename the alias |
| New keywords: `root`, `entry`, `graph`, `test`, `obj`, `getter`, `exit` | Can't be used as parameter or variable names | Rename, or escape with backticks |
| `import * as x from "..."` isn't supported | | Named imports only |
| The bundled prelude has a duplicate `format` key | esbuild warns on every build | `--log-override:duplicate-object-key=silent` |
| `jac run` inside a folder with a `jac.toml` starts a dev server | Scripts hang | Tests run on a temp copy outside the repo |
| The single binary ignores `PYTHONPATH` (`sys.flags.ignore_environment`) | Tools that inject modules (debugpy) can't | Use the embedded interpreter directly |
| `jac format` is gone; it's `jac fmt` | Old docs and scripts break | `jac fmt` |
| An edge needs typed endpoints: `edge Road: City --> City {}` | Untyped edges fail type checking | Typed |
