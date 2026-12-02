// Minimal stand-in for the `vscode` module so pure logic can be unit tested in plain Node.
const noop = () => ({ dispose() {} });
exports.window = { terminals: [], createOutputChannel: () => ({ appendLine() {}, clear() {}, show() {}, dispose() {} }), createStatusBarItem: () => ({ show() {}, hide() {}, dispose() {} }), showErrorMessage: async () => undefined, showWarningMessage: async () => undefined, showInformationMessage: async () => undefined };
// The QuickPick closes as soon as it is shown; the last one is kept for assertions.
exports.window.createQuickPick = () => {
  const qp = { items: [], selectedItems: [], show() {}, hide() {}, dispose() {}, onDidAccept: noop, onDidHide: (cb) => { setTimeout(cb, 0); return { dispose() {} }; } };
  exports.window.lastQuickPick = qp;
  return qp;
};
exports.workspace = { workspaceFolders: undefined, getConfiguration: () => ({ get: (_k, d) => d, update: async () => {}, inspect: () => undefined }), onDidChangeConfiguration: noop };
exports.commands = { registerCommand: noop, executeCommand: async () => undefined };
exports.debug = { registerDebugConfigurationProvider: noop, startDebugging: async () => true, onDidStartDebugSession: noop, onDidChangeActiveStackItem: noop, onDidTerminateDebugSession: noop };
exports.extensions = { getExtension: () => undefined };
exports.languages = { getDiagnostics: () => [] };
exports.env = { shell: "/bin/bash", openExternal: async () => true };
exports.Uri = { file: (p) => ({ fsPath: p, toString: () => "file://" + p }), parse: (s) => ({ toString: () => s }), joinPath: (u, ...parts) => ({ fsPath: [u.fsPath, ...parts].join("/") }) };
exports.ConfigurationTarget = { Global: 1, Workspace: 2, WorkspaceFolder: 3 };
exports.DiagnosticSeverity = { Error: 0, Warning: 1, Information: 2, Hint: 3 };
exports.ProgressLocation = { SourceControl: 1, Window: 10, Notification: 15 };
exports.ViewColumn = { One: 1, Two: 2 };
exports.StatusBarAlignment = { Left: 1, Right: 2 };
exports.QuickPickItemKind = { Separator: -1, Default: 0 };
exports.WorkspaceEdit = class { set() {} };
