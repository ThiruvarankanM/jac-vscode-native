import from "@vscode/test-electron" { runTests }
import from "path" { resolve, join, delimiter }
import from "os" { tmpdir }
import from "fs" { mkdtempSync, cpSync }
import from "process" { env }

# Run from the repo root. VSCODE_EXECUTABLE uses a local VS Code; JAC_TEST_BIN puts a jac first on PATH.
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
        "extensionDevelopmentPath": repo,
        "extensionTestsPath": join(repo, "out", "tests", "integration", "suite.js"),
        "extensionTestsEnv": test_env,
        "launchArgs": [
            workspace_copy, "--disable-extensions", "--disable-workspace-trust",
            "--skip-welcome", "--skip-release-notes", f"--user-data-dir={user_data}"
        ]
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
