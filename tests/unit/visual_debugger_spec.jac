import from ...extension.visual_debugger { graph_expression, decode_graph_result, fill_template }
import from "buffer" { Buffer }
import from ..harness { Suite, expect, expect_eq }

def:pub register(suite: Suite) {
    suite.add_case("visual debugger: decodes the quoted base64 debugger result", lambda {
        sample = {"nodes": [{"id": 1, "label": "root's \"node\""}], "edges": []};
        encoded: any = Buffer.from(JSON.stringify(sample)).toString("base64");
        expect_eq(decode_graph_result("'" + encoded + "'"), sample);
        expect_eq(decode_graph_result(encoded), sample);
    });
    suite.add_case("visual debugger: expression targets the given module", lambda {
        expect("jaclang.runtime.builtin" in graph_expression("jaclang.runtime.builtin"), "module name missing");
    });
    suite.add_case("visual debugger: fills every placeholder occurrence", lambda {
        expect_eq(fill_template("<a n='{{nonce}}'>{{nonce}} {{x}}</a>", {"nonce": "N", "x": "1"}), "<a n='N'>N 1</a>");
    });
}
