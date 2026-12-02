import from "path" { join, dirname }
import from "fs/promises" { readdir, stat }
import from .platform { is_windows, file_exists }
import from .proc { run_file }
import from .versions { parse_version_output }

glob DIST_PREFIX: str = "jaclang-",
     DIST_SUFFIX: str = ".dist-info";

# path -> {"mtime": number, "version": str | None}, so the QuickPick does not re-spawn every jac.
glob version_cache: dict[str, any] = {};

def dist_info_version(entries: list[str]) -> any {
    for name in entries {
        if name.startswith(DIST_PREFIX) and name.endswith(DIST_SUFFIX) {
            return name[len(DIST_PREFIX):len(name) - len(DIST_SUFFIX)];
        }
    }
    return None;
}

async def list_dir(p: str) -> list[str] {
    try {
        return await readdir(p);
    } except Exception {
        return [];
    }
}

# Fast path for venv/conda installs: read jaclang-<ver>.dist-info, no subprocess.
# Only inside a real env (pyvenv.cfg), since a bin dir like ~/.local/bin can sit next to an unrelated jaclang.
async def:pub version_from_dist_info(jac_path: str) -> any {
    env_root = dirname(dirname(jac_path));
    if not await file_exists(join(env_root, "pyvenv.cfg")) {
        return None;
    }
    if is_windows() {
        return dist_info_version(await list_dir(join(env_root, "Lib", "site-packages")));
    }
    lib_dir = join(env_root, "lib");
    for py in await list_dir(lib_dir) {
        if not py.startswith("python") {
            continue;
        }
        for pkg_dir in ["site-packages", "dist-packages"] {
            found = dist_info_version(await list_dir(join(lib_dir, py, pkg_dir)));
            if found {
                return found;
            }
        }
    }
    return None;
}

async def:pub version_from_binary(jac_path: str) -> any {
    r: any = await run_file(jac_path, ["--version"], 15000);
    return parse_version_output(r.stdout + "\n" + r.stderr);
}

async def mtime_of(p: str) -> float {
    try {
        info: any = await stat(p);
        return info.mtimeMs;
    } except Exception {
        return -1;
    }
}

async def:pub get_jac_version(jac_path: str) -> any {
    mtime = await mtime_of(jac_path);
    cached: any = version_cache.get(jac_path);
    if cached and cached["mtime"] == mtime and cached["version"] {
        return cached["version"];
    }
    version = await version_from_dist_info(jac_path) or await version_from_binary(jac_path);
    version_cache[jac_path] = {"mtime": mtime, "version": version};
    return version;
}

def:pub clear_version_cache -> None {
    for k in list(version_cache.keys()) {
        del version_cache[k];
    }
}
