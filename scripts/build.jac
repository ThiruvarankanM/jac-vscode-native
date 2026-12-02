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
    for (base, dirs, files) in os.walk(os.path.join(ROOT, folder)) {
        # Fixtures are sample Jac programs opened by the tests, not code to compile.
        dirs[:] = [d for d in dirs if d != "fixtures"];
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

# jac >= 0.40 imports its runtime helpers from "@jac/prelude" instead of inlining them.
def write_prelude -> str {
    import from jaclang.compiler.backends.es.jac_runtime_js { write_jac_prelude_file }
    return write_jac_prelude_file(JS_DIR);
}

def bundle(entry_js: str, outfile: str, minify: bool, prelude: str, browser: bool = False) -> None {
    target = ["--format=iife", "--platform=browser", "--target=es2022"] if browser else ["--format=cjs", "--platform=node", "--target=node20"];
    args = [
        ESBUILD, entry_js, "--bundle", f"--outfile={outfile}", "--external:vscode",
        f"--alias:@jac/prelude={prelude}", "--log-override:duplicate-object-key=silent", "--log-level=warning"
    ] + target;
    if minify {
        args.append("--minify");
    } else {
        args.append("--sourcemap");
    }
    if subprocess.run(args, cwd=ROOT).returncode != 0 {
        fail(f"esbuild could not bundle {entry_js}");
    }
}

# Files the extension loads at runtime, copied out of node_modules so the .vsix ships them.
glob VENDOR_FILES = [
    ("vscode-oniguruma", "release/onig.wasm", "onig.wasm"),
    ("vis-network", "standalone/umd/vis-network.min.js", "vis-network.min.js")
];

def copy_vendor -> None {
    os.makedirs(os.path.join(ROOT, "vendor"), exist_ok=True);
    for (pkg, rel, name) in VENDOR_FILES {
        src = os.path.join(ROOT, "node_modules", pkg, rel);
        if not os.path.isfile(src) {
            fail(f"{pkg} is not installed; run npm install");
        }
        shutil.copyfile(src, os.path.join(ROOT, "vendor", name));
    }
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
    prelude = write_prelude();
    for folder in folders {
        for src in jac_sources(folder) {
            compile_to_js(src);
        }
    }
    bundle(os.path.join(JS_DIR, "extension", "main.js"), os.path.join(ROOT, "out", "extension.js"), minify, prelude);
    bundle(os.path.join(JS_DIR, "extension", "webview", "main.js"), os.path.join(ROOT, "out", "webview.js"), minify, prelude, True);
    if with_tests {
        for src in jac_sources("tests") {
            name = os.path.relpath(src, ROOT)[:-len(".jac")];
            if os.path.basename(name).startswith("test_") or os.path.basename(name) in ("run_unit", "run_integration", "suite") {
                bundle(os.path.join(JS_DIR, name + ".js"), os.path.join(ROOT, "out", name + ".js"), False, prelude);
            }
        }
    }
    if with_tests {
        # Unit tests run in plain Node, where `vscode` resolves to this stub.
        stub_dir = os.path.join(ROOT, "out", "tests", "unit", "node_modules", "vscode");
        os.makedirs(stub_dir, exist_ok=True);
        bundle(os.path.join(JS_DIR, "tests", "unit", "vscode_stub.js"), os.path.join(stub_dir, "index.js"), False, prelude);
    }
    copy_vendor();
    print("built out/extension.js");
}
