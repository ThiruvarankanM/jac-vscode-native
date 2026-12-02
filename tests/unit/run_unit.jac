import from ..harness { Suite }
import from .versions_spec { register as versions_tests }
import from .runner_spec { register as runner_tests }
import from .debugger_spec { register as debugger_tests }
import from .visual_debugger_spec { register as visual_debugger_tests }
import from .env_manager_spec { register as env_manager_tests }

async def main {
    suite = Suite(title="Jac extension unit tests");
    for register in [versions_tests, runner_tests, debugger_tests, visual_debugger_tests, env_manager_tests] {
        register(suite);
    }
    failures = await suite.run_all();
    if failures {
        raise Exception(f"{failures} unit test(s) failed");
    }
}

with entry {
    main();
}
