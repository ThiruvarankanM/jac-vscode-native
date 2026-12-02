import from ...extension.visual_debugger { graph_expression, decode_graph_result, fill_template, VisualDebugger }
import from "buffer" { Buffer }
import from ..harness { Suite, expect, expect_eq, sleep }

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
    suite.add_case("visual debugger: rapid frame changes end on the newest frame", lambda -> any {
        return check_coalescing();
    });
    suite.add_case("visual debugger: ignores non-Python debug sessions", lambda -> any {
        return check_ignores_other_sessions();
    });
}

# A fake debugpy session: each evaluate takes 30ms and returns a graph naming the frame it ran in.
def fake_session(kind: str, evaluated: list[int]) -> any {
    return {
        "type": kind,
        "customRequest": lambda (name: str, args: any) -> any {
            return answer(args, evaluated);
        }
    };
}

async def answer(args: any, evaluated: list[int]) -> any {
    evaluated.append(args.frameId);
    await sleep(30);
    sample = {"nodes": [{"id": args.frameId}], "edges": []};
    return {"result": Buffer.from(JSON.stringify(sample)).toString("base64")};
}

def fake_debugger(posted: list[any]) -> VisualDebugger {
    vd = VisualDebugger(context={"subscriptions": []});
    poster = lambda (m: any) -> any {
        posted.append(m);
        return True;
    };
    vd.panel = {"webview": {"postMessage": poster}};
    return vd;
}

async def check_coalescing {
    posted: list[any] = [];
    evaluated: list[int] = [];
    vd = fake_debugger(posted);
    session = fake_session("debugpy", evaluated);
    first = vd.refresh(session, "update", {"frameId": 1});
    vd.refresh(session, "update", {"frameId": 2});
    vd.refresh(session, "update", {"frameId": 3});
    await first;
    expect_eq(evaluated, [1, 3], "frames evaluated");
    expect_eq([m["data"]["nodes"][0]["id"] for m in posted], [1, 3], "graphs posted");
}

async def check_ignores_other_sessions {
    posted: list[any] = [];
    evaluated: list[int] = [];
    vd = fake_debugger(posted);
    await vd.refresh(fake_session("node", evaluated), "update", {"frameId": 1});
    expect_eq(evaluated, []);
    expect_eq(posted, []);
}
