import from ...extension.env_manager { env_name, sort_by_version, EnvChoice }
import from ...extension.env_detect { JacEnv }
import from ...extension.platform { tildify, home_dir }
import from "path" { join }
import from ..harness { Suite, expect_eq }

def choice(path: str, version: any) -> EnvChoice {
    return EnvChoice(env=JacEnv(path=path, kind="test"), version=version);
}

def:pub register(suite: Suite) {
    suite.add_case("env: names conda, venv and plain environments", lambda {
        expect_eq(env_name("/opt/conda/envs/jac311/bin/jac"), "jac311");
        expect_eq(env_name("/home/u/proj/.venv/bin/jac"), ".venv");
        expect_eq(env_name("/home/u/tools/myenv/bin/jac"), "myenv");
    });
    suite.add_case("env: highest version first, unknown versions last in found order", lambda {
        sorted_paths = [c.env.path for c in sort_by_version([
            choice("/a", "0.9.0"), choice("/b", None), choice("/c", "0.10.1"), choice("/d", "0.10.1"), choice("/e", None)
        ])];
        expect_eq(sorted_paths, ["/c", "/d", "/a", "/b", "/e"]);
    });
    suite.add_case("env: ~ only replaces the real home folder", lambda {
        home = home_dir();
        expect_eq(tildify(join(home, "x", "jac")), join("~", "x", "jac"));
        expect_eq(tildify(home + "x/jac"), home + "x/jac");
    });
}
