# Jac for VS Code, written in Jac

The Jac language extension for VS Code. It does everything the official `jaclang-extension` does, and its whole runtime is written in Jac. The Jac compiler turns it into JavaScript (`jac tool jac2js`), and esbuild bundles that into a single `extension.js`. There is no `package.json` in the repo: `jac.toml` holds the npm dependencies and the VS Code manifest, and the build generates `package.json` from it.

## Features

- **Syntax highlighting** for `.jac` and `jac.toml`, with icons and language configuration.
- **Language server**: diagnostics, hover, go-to-definition, completion and formatting from `jac lsp`.
- **Environment picker**: finds Jac on PATH, in venvs, conda, uv/pipx/pyenv and common install folders, plus side-by-side `jac-<version>` binaries and `zig-out/bin/jac` source builds. Versions load without running `jac`. It shows the version in the status bar and QuickPick, recommends the newest, and lets you type a path or browse to one.
- **neojac**: if `neojac` is installed it is listed below the jac versions, in its own section (its versions are never compared with jac's). With neojac selected, the language server is `neojac lsp`, Run is `neojac run`, and Lintfix uses neojac's fix-all and formatter. Debug and Serve are jac only.
- **Run / Serve** the current file in a terminal. Serve uses `jac serve` or `jac run --serve`, whichever your Jac has.
- **Debugging** with breakpoints in `.jac` files, through the Python Debugger. This works with the single `jac` binary and with pip installs.
- **Graph visualizer**: while you're paused, a live view of the Jac graph (nodes and edges) for the selected stack frame.
- **Lintfix**: run `jac/lintfixFormat` from the language server and apply the edits.
- **Token scope inspector** (developer mode): dumps the TextMate scopes of the current file.
- **Syntax-highlighting-only mode**: turns the language server off and on live, with no reload.

## Commands

| Command | What it does |
|---|---|
| Jac: Select Environment | Pick the `jac` to use |
| Jac: Run / Jac: Serve | Run the current file in a terminal |
| Jac: Debug | Debug the current file with the graph visualizer open |
| Jac: Visualize Graph | Open the graph visualizer |
| Jac: Restart Language Server | Restart `jac lsp` |
| Lintfix Format | Apply lint fixes and format |
| Jac: Toggle Developer Mode | Show developer commands |
| Jac: Inspect Token Scopes | Print TextMate scopes (developer mode) |

## Debugging

Press F5 on a `.jac` file, or add this to `launch.json`:

```json
{ "type": "jacdebug", "request": "launch", "name": "Jac: Debug Current File", "program": "${file}" }
```

`args`, `cwd`, `env`, `console`, `justMyCode` and `stopOnEntry` are passed through. The first time you debug, the extension offers to install the Python Debugger (`ms-python.debugpy`).

## Settings

| Setting | Default | |
|---|---|---|
| `jaclang-extension.syntaxHighlightingOnly` | `false` | Highlighting only, no language server |
| `jaclang-extension.developerMode` | `false` | Show developer commands |
| `jaclang-extension.showServeCommand` | `false` | Show Serve in the editor title bar |

## Building

You need Node 20+, Jac 0.40 or newer, and VS Code 1.96+.

```sh
jac install                          # npm packages from jac.toml -> .jac/client/node_modules
jac run scripts/build.jac            # the extension, ready to load -> build/extension/
jac run scripts/build.jac --package  # minified, plus build/jac.vsix
```

`build/extension/` is exactly what ships: the bundles, a `package.json` generated from `[vscode]` in `jac.toml`, grammars, icons and docs. Point VS Code's Extension Development Host at it to try changes.

## Testing

```sh
jac run scripts/build.jac --tests             # also builds the suites into out/tests
node out/tests/unit/run_unit.js               # plain Node, with a small vscode stub
node out/tests/integration/run_integration.js # runs the suite inside VS Code (downloads it unless VSCODE_EXECUTABLE is set)
```

The integration runner reads these variables:

| Variable | |
|---|---|
| `VSCODE_EXECUTABLE` | Use an installed VS Code instead of downloading one |
| `JAC_TEST_BIN` | Folder put first on PATH, so the tests use that `jac` |
| `JAC_TEST_DEBUG_EXTS` | An extensions folder (e.g. `~/.vscode/extensions`). The Python Debugger is linked from it, which turns on the real breakpoint test |
| `JAC_TEST_INSTALL_DEBUGPY` | Set to `1` to install the Python Debugger into the test instance (what CI does) |
| `JAC_TEST_EXTENSION` | An unpacked `.vsix` to test, instead of `build/extension` |

## Layout

```
extension/   the extension, in Jac (webview/ is the visual debugger page script)
tests/       unit + integration suites (Jac), fixture workspace
scripts/     build.jac
jac.toml     npm dependencies, the VS Code manifest, language configurations
syntaxes/    TextMate grammars
```

[BUGS.md](docs/BUGS.md) lists the bugs this rewrite fixes in the official extension, plus the Jac compiler bugs we hit while building it.
