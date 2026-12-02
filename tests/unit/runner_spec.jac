import from ...extension.runner { shell_kind, quote_arg, build_command_line, serve_args_from_help }
import from ..harness { Suite, expect_eq }

def:pub register(suite: Suite) {
    suite.add_case("runner: detects the shell from its path", lambda {
        expect_eq(shell_kind("/bin/zsh"), "posix");
        expect_eq(shell_kind("C:\\Windows\\System32\\WindowsPowerShell\\v1.0\\powershell.exe"), "pwsh");
        expect_eq(shell_kind("C:\\Program Files\\PowerShell\\7\\pwsh.exe"), "pwsh");
        expect_eq(shell_kind("C:\\Windows\\System32\\cmd.exe"), "cmd");
    });
    suite.add_case("runner: quotes paths with spaces and quotes", lambda {
        expect_eq(quote_arg("/tmp/my app/it's.jac", "posix"), "'/tmp/my app/it'\\''s.jac'");
        expect_eq(quote_arg("C:\\my app\\it's.jac", "pwsh"), "'C:\\my app\\it''s.jac'");
        expect_eq(quote_arg("C:\\my app\\a.jac", "cmd"), "\"C:\\my app\\a.jac\"");
    });
    suite.add_case("runner: PowerShell lines start with the call operator", lambda {
        expect_eq(
            build_command_line("C:\\Program Files\\jac\\jac.exe", ["run", "--serve", "C:\\a b\\x.jac"], "pwsh"),
            "& 'C:\\Program Files\\jac\\jac.exe' run --serve 'C:\\a b\\x.jac'"
        );
        expect_eq(build_command_line("/usr/bin/jac", ["run", "/tmp/x.jac"], "posix"), "'/usr/bin/jac' run '/tmp/x.jac'");
    });
    suite.add_case("runner: uses `jac serve` only when the CLI still has it", lambda {
        expect_eq(serve_args_from_help("commands:\n    run    Run a file\n    serve  Serve it\n"), ["serve"]);
        expect_eq(serve_args_from_help("commands:\n    run    Run a file (--serve to serve)\n"), ["run", "--serve"]);
    });
}
