"""Compile the Jac sources to JavaScript and bundle them into out/extension.js."""

import os;
import shutil;
import subprocess;
import sys;

glob ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
     JS_DIR = os.path.join(ROOT, ".jac", "js"),
     ESBUILD = os.path.join(ROOT, "node_modules", ".bin", "esbuild"),
     JAC = os.environ.get("JAC_EXECUTABLE") or shutil.which("jac") or "jac";

def fail(msg: str) -> None {
    print(f"build failed: {msg}", file=sys.stderr);
    sys.`exit(1);
}

def jac_sources(folder: str) -> list[str] {
    found: list[str] = [];
    for (base, _, files) in os.walk(os.path.join(ROOT, folder)) {
        for name in sorted(files) {
            if name.endswith(".jac") {
                found.append(os.path.join(base, name));
            }
        }
    }
    return sorted(found);
}

def compile_to_js(src: str) -> None {
    rel = os.path.relpath(src, ROOT);
    dest = os.path.join(JS_DIR, rel[:-len(".jac")] + ".js");
    os.makedirs(os.path.dirname(dest), exist_ok=True);
    r = subprocess.run([JAC, "tool", "jac2js", rel], cwd=ROOT, capture_output=True, text=True);
    # jac2js can report errors and still exit 0, so check its output too.
    if r.returncode != 0 or "Error" in r.stderr or not r.stdout.strip() {
        print(r.stderr, file=sys.stderr);
        fail(f"could not compile {rel}");
    }
    with open(dest, "w") as f {
        f.write(r.stdout);
    }
}

def bundle(entry: str, outfile: str, minify: bool) -> None {
    args = [
        ESBUILD, entry, "--bundle", f"--outfile={outfile}", "--external:vscode",
        "--format=cjs", "--platform=node", "--target=node20", "--log-level=warning"
    ];
    if minify {
        args.append("--minify");
    } else {
        args.append("--sourcemap");
    }
    if subprocess.run(args, cwd=ROOT).returncode != 0 {
        fail(f"esbuild could not bundle {entry}");
    }
}

def copy_wasm -> None {
    src = os.path.join(ROOT, "node_modules", "vscode-oniguruma", "release", "onig.wasm");
    if not os.path.isfile(src) {
        fail("vscode-oniguruma is not installed; run npm install");
    }
    os.makedirs(os.path.join(ROOT, "vendor"), exist_ok=True);
    shutil.copyfile(src, os.path.join(ROOT, "vendor", "onig.wasm"));
}

with entry {
    if not os.path.isfile(ESBUILD) {
        fail("esbuild is not installed; run npm install");
    }
    minify = "--minify" in sys.argv;
    with_tests = "--tests" in sys.argv;
    if os.path.isdir(JS_DIR) {
        shutil.rmtree(JS_DIR);
    }
    folders = ["extension"] + (["tests"] if with_tests else []);
    for folder in folders {
        for src in jac_sources(folder) {
            compile_to_js(src);
        }
    }
    bundle(os.path.join(JS_DIR, "extension", "main.js"), os.path.join(ROOT, "out", "extension.js"), minify);
    if with_tests {
        for src in jac_sources("tests") {
            name = os.path.relpath(src, ROOT)[:-len(".jac")];
            if os.path.basename(name).startswith("test_") or os.path.basename(name) in ("run_unit", "run_integration", "suite") {
                bundle(os.path.join(JS_DIR, name + ".js"), os.path.join(ROOT, "out", name + ".js"), False);
            }
        }
    }
    copy_wasm();
    print("built out/extension.js");
}
