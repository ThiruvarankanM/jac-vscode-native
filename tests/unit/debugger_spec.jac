import from ...extension.debugger { parse_probe, build_debug_config, DebugRuntime }
import from ..harness { Suite, expect, expect_eq }

def:pub register(suite: Suite) {
    suite.add_case("debugger: reads the embedded interpreter from the probe output", lambda {
        r: any = parse_probe("Preparing...\n{\"python\": \"/rt/python/bin/python3.14\", \"path\": [\"/rt/site\", \"/rt/lib\"]}\n");
        expect_eq(r.python, "/rt/python/bin/python3.14");
        expect(r.env.PYTHONPATH.startsWith("/rt/site"), f"PYTHONPATH was {r.env.PYTHONPATH}");
    });
    suite.add_case("debugger: bad probe output gives no runtime", lambda {
        expect_eq(parse_probe("Traceback ..."), None);
        expect_eq(parse_probe("{not json"), None);
        expect_eq(parse_probe("{\"python\": null, \"path\": []}"), None);
    });
    suite.add_case("debugger: launches jaclang as a module, not the jac binary as a script", lambda {
        c: any = build_debug_config("/w/app.jac", DebugRuntime(python="/venv/bin/python"));
        expect_eq(c.type, "debugpy");
        expect_eq(c.module, "jaclang");
        expect_eq(c.args, ["run", "/w/app.jac"]);
        expect(not ("program" in c), "program must not be set");
        expect(not ("env" in c), "env must not be set for a venv python");
    });
}
