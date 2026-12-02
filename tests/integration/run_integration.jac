import from "@vscode/test-electron" { runTests }
import from "path" { resolve, join, delimiter }
import from "os" { tmpdir }
import from "fs" { mkdtempSync, cpSync, mkdirSync, readdirSync, symlinkSync }
import from "process" { env }

glob DEBUG_EXTS: list[str] = ["ms-python.debugpy-", "ms-python.python-", "ms-python.vscode-python-envs-"];

# Debug tests need the Python Debugger; link only it (and what it depends on) from an existing extensions folder.
def debug_extension_args(source_dir: str, user_data: str) -> list[str] {
    if not source_dir {
        return ["--disable-extensions"];
    }
    target = join(user_data, "extensions");
    mkdirSync(target);
    for name in readdirSync(source_dir) {
        if any([name.startswith(prefix) for prefix in DEBUG_EXTS]) {
            symlinkSync(join(source_dir, name), join(target, name));
        }
    }
    return [f"--extensions-dir={target}"];
}

# Run from the repo root. VSCODE_EXECUTABLE uses a local VS Code; JAC_TEST_BIN puts a jac first on PATH;
# JAC_TEST_DEBUG_EXTS (e.g. ~/.vscode/extensions) enables the real debugger test;
# JAC_TEST_EXTENSION points at an unpacked .vsix to test the packaged build instead of the repo.
async def main {
    repo = resolve(".");
    # A short user-data-dir: VS Code's IPC socket path breaks when it is too long.
    user_data = mkdtempSync(join(tmpdir(), "jvn-"));
    # Tests change settings and files, so they run on a throwaway copy of the fixture.
    workspace_copy = join(user_data, "workspace");
    cpSync(join(repo, "tests", "fixtures", "workspace"), workspace_copy, {"recursive": True});
    test_env: dict[str, any] = {**env};
    if env.JAC_TEST_BIN {
        test_env["PATH"] = env.JAC_TEST_BIN + delimiter + (env.PATH or "");
    }
    options: dict[str, any] = {
        "extensionDevelopmentPath": env.JAC_TEST_EXTENSION or repo,
        "extensionTestsPath": join(repo, "out", "tests", "integration", "suite.js"),
        "extensionTestsEnv": test_env,
        "launchArgs": [
            workspace_copy, "--disable-workspace-trust", "--skip-welcome", "--skip-release-notes",
            f"--user-data-dir={user_data}"
        ] + debug_extension_args(env.JAC_TEST_DEBUG_EXTS or "", user_data)
    };
    if env.VSCODE_EXECUTABLE {
        options["vscodeExecutablePath"] = env.VSCODE_EXECUTABLE;
    }
    # A failed run rejects; Node then exits non-zero, which is what CI needs.
    await runTests(options);
}

with entry {
    main();
}
