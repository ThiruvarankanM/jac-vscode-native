import from "fs" { mkdtempSync, mkdirSync, writeFileSync, chmodSync }
import from "os" { tmpdir }
import from "path" { join, dirname }

def:pub temp_dir -> str {
    return mkdtempSync(join(tmpdir(), "jvn-unit-"));
}

def:pub write_file(path: str, text: str = "", executable: bool = False) -> str {
    mkdirSync(dirname(path), {"recursive": True});
    writeFileSync(path, text);
    if executable {
        chmodSync(path, 493);
    }
    return path;
}

# A venv-shaped folder with a jac in it; returns the jac path.
def:pub fake_venv(folder: str) -> str {
    write_file(join(folder, "pyvenv.cfg"), "home = /usr/bin\n");
    return write_file(join(folder, "bin", "jac"), "#!/bin/sh\n", True);
}
