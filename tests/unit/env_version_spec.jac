import from ...extension.env_version { version_from_dist_info, get_jac_version, clear_version_cache }
import from "fs" { mkdirSync, utimesSync }
import from "path" { join }
import from ..harness { Suite, expect_eq }
import from .fs_helpers { temp_dir, write_file, fake_venv }

def fake_jac_printing(path: str, line: str) -> str {
    return write_file(path, f"#!/bin/sh\necho '{line}'\n", True);
}

def:pub register(suite: Suite) {
    suite.add_case("version: read from jaclang dist-info inside a venv", lambda -> any {
        return check_dist_info();
    });
    suite.add_case("version: dist-info is ignored outside a venv", lambda -> any {
        return check_no_venv();
    });
    suite.add_case("version: falls back to running jac --version", lambda -> any {
        return check_binary();
    });
    suite.add_case("version: cached until the binary changes", lambda -> any {
        return check_cache();
    });
}

async def check_dist_info {
    ws = temp_dir();
    jac = fake_venv(join(ws, "env"));
    mkdirSync(join(ws, "env", "lib", "python3.12", "site-packages", "jaclang-0.40.3.dist-info"), {"recursive": True});
    expect_eq(await version_from_dist_info(jac), "0.40.3");
}

async def check_no_venv {
    ws = temp_dir();
    jac = write_file(join(ws, "bin", "jac"), "#!/bin/sh\n", True);
    mkdirSync(join(ws, "lib", "python3.12", "site-packages", "jaclang-0.1.0.dist-info"), {"recursive": True});
    expect_eq(await version_from_dist_info(jac), None);
}

async def check_binary {
    clear_version_cache();
    jac = fake_jac_printing(join(temp_dir(), "jac"), "jac 0.40.3  (Darwin arm64)");
    expect_eq(await get_jac_version(jac), "0.40.3");
}

async def check_cache {
    clear_version_cache();
    jac = fake_jac_printing(join(temp_dir(), "jac"), "jac 0.40.3  (Linux x86_64)");
    expect_eq(await get_jac_version(jac), "0.40.3");
    utimesSync(jac, 1000, 1000);
    expect_eq(await get_jac_version(jac), "0.40.3", "first read at this mtime");
    fake_jac_printing(jac, "jac 0.41.0  (Linux x86_64)");
    utimesSync(jac, 1000, 1000);
    expect_eq(await get_jac_version(jac), "0.40.3", "same mtime keeps the cached value");
    utimesSync(jac, 2000, 2000);
    expect_eq(await get_jac_version(jac), "0.41.0", "after the binary changed");
}
