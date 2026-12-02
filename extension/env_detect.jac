import from "path" { join }
import from "process" { env }
import from "fs/promises" { readdir, readFile }
import from .env_version { dev_build_root }
import from .platform {
    is_windows, jac_exe_name, env_bin_dir, home_dir, path_dirs, file_exists,
    is_file, real_path, is_absolute_path, which
}

glob MAX_CONDA_ENVS: int = 30,
     VENV_WALK_DEPTH: int = 2,
     SKIP_DIRS: list[str] = ["node_modules", ".git", "__pycache__", ".jac", "zig-out", ".zig-cache", "zig-cache"];

obj:pub JacEnv {
    has path: str,
        kind: str;
}

async def subdirs(base: str) -> list[str] {
    try {
        entries: any = await readdir(base, {"withFileTypes": True});
        return [join(base, e.name) for e in entries if e.isDirectory() and e.name not in SKIP_DIRS];
    } except Exception {
        return [];
    }
}

async def:pub jac_in_env(env_path: str) -> any {
    candidate = join(env_path, env_bin_dir(), jac_exe_name());
    return candidate if await is_file(candidate) else None;
}

async def walk_for_venvs(base: str, depth: int) -> list[str] {
    if depth <= 0 {
        return [];
    }
    found: list[str] = [];
    for d in await subdirs(base) {
        if await file_exists(join(d, "pyvenv.cfg")) {
            jac = await jac_in_env(d);
            if jac {
                found.append(jac);
            }
        } elif depth > 1 {
            found.extend(await walk_for_venvs(d, depth - 1));
        }
    }
    return found;
}

# Source builds of jac (`zig build`) at <repo>/zig-out/bin/jac, in the workspace or one folder down.
async def:pub find_dev_builds(base: str, depth: int = VENV_WALK_DEPTH) -> list[str] {
    found: list[str] = [];
    candidate = join(base, "zig-out", "bin", jac_exe_name());
    if await is_file(candidate) {
        found.append(candidate);
    }
    if depth > 1 {
        for d in await subdirs(base) {
            found.extend(await find_dev_builds(d, depth - 1));
        }
    }
    return found;
}

async def keep_files(candidates: list[str]) -> list[str] {
    found: list[str] = [];
    for c in candidates {
        if await is_file(c) {
            found.append(c);
        }
    }
    return found;
}

# Well-known install spots, so a fresh install shows up before PATH is updated.
async def find_default_binaries -> list[str] {
    home = home_dir();
    if is_windows() {
        local = env.LOCALAPPDATA or join(home, "AppData", "Local");
        return await keep_files([join(local, "Programs", "jac", "jac.exe"), join(local, "jac", "bin", "jac.exe")]);
    }
    return await keep_files([join(home, ".local", "bin", "jac"), "/opt/homebrew/bin/jac", "/usr/local/bin/jac"]);
}

async def find_in_path -> list[str] {
    return await keep_files([join(d, jac_exe_name()) for d in path_dirs()]);
}

async def find_in_conda -> list[str] {
    home = home_dir();
    env_paths: list[str] = [];
    try {
        text: str = await readFile(join(home, ".conda", "environments.txt"), "utf-8");
        for line in text.split("\n") {
            if line.strip() {
                env_paths.append(line.strip());
            }
        }
    } except Exception {}
    roots = [
        join(home, "anaconda3"), join(home, "miniconda3"), join(home, "miniforge3"),
        join(home, "mambaforge"), "/opt/anaconda3", "/opt/miniconda3"
    ];
    for conda_root in roots {
        env_paths.append(conda_root);
        env_paths.extend(await subdirs(join(conda_root, "envs")));
    }
    found: list[str] = [];
    seen: list[str] = [];
    for p in env_paths {
        if p in seen or len(seen) >= MAX_CONDA_ENVS {
            continue;
        }
        seen.append(p);
        jac = await jac_in_env(p);
        if jac {
            found.append(jac);
        }
    }
    return found;
}

async def find_in_home_stores -> list[str] {
    home = home_dir();
    if not home {
        return [];
    }
    stores = [
        join(home, ".virtualenvs"), join(home, ".venvs"),
        join(home, ".local", "share", "virtualenvs"), join(home, ".local", "pipx", "venvs")
    ];
    found: list[str] = [];
    for store in stores {
        found.extend(await walk_for_venvs(store, VENV_WALK_DEPTH));
    }
    return found;
}

# Priority: workspace > dev build > default install > PATH > conda > home venvs.
# Duplicates are dropped by real path, so a symlink and its target show once.
async def:pub discover_environments(workspace_roots: list[str]) -> list[JacEnv] {
    groups: list[any] = [];
    for ws in workspace_roots {
        groups.append(["workspace", await walk_for_venvs(ws, VENV_WALK_DEPTH)]);
    }
    for ws in workspace_roots {
        groups.append(["dev", await find_dev_builds(ws)]);
    }
    groups.append(["global", await find_default_binaries()]);
    groups.append(["global", await find_in_path()]);
    groups.append(["conda", await find_in_conda()]);
    groups.append(["venv", await find_in_home_stores()]);

    envs: list[JacEnv] = [];
    seen: list[str] = [];
    for (kind, paths) in groups {
        for p in paths {
            key = await real_path(p);
            if key not in seen {
                seen.append(key);
                envs.append(JacEnv(path=p, kind="dev" if dev_build_root(p) else kind));
            }
        }
    }
    return envs;
}

async def:pub validate_jac_executable(jac_path: str) -> bool {
    if not jac_path {
        return False;
    }
    if is_absolute_path(jac_path) {
        return await is_file(jac_path);
    }
    return bool(await which(jac_path));
}
