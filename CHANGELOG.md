# Changelog

## 2026.12.2

First release of the extension written in Jac. Same commands, settings and contributions as the official `jaclang-extension`, plus:

- Debugging works with the single `jac` binary and on Windows; `"type": "jacdebug"` in `launch.json` works.
- The Python extension is no longer required to activate; the Python Debugger is offered when you first debug.
- The graph visualizer follows the selected call-stack frame and loads vis-network locally under a strict CSP.
- Version detection understands `jac 0.40` output and pre-releases.
- The QuickPick opens instantly, and its title, active item and the status bar always show the same version.
- `zig-out/bin/jac` source builds are found, show the live `jac.toml` version, and are labelled Dev.
- Release binary versions are remembered on disk by binary hash, so a restart runs no subprocess.
- `syntaxHighlightingOnly` applies live; developer-mode toggle respects workspace settings.
- Serve uses `jac run --serve` when `jac serve` is gone.
- Lintfix runs on files with type errors.

See [BUGS.md](BUGS.md) for the full list.
