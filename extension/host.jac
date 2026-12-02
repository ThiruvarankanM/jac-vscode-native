import from .constants { CONFIG_SECTION }
import from "vscode" { workspace }

# Jac's runtime treats any plain object as a dict, so `obj.get(...)`, `obj.update(...)` or
# `obj.clear()` on a VS Code object (configs and output channels are plain frozen objects)
# would run the Python dict method instead of VS Code's. Calling through Reflect avoids that.
def:pub call_host(target: any, name: str, args: list[any] = []) -> any {
    method: any = target[name];
    return Reflect.apply(method, target, args);
}

def:pub get_setting(key: str, fallback: any = None) -> any {
    return call_host(workspace.getConfiguration(CONFIG_SECTION), "get", [key, fallback]);
}

def:pub update_setting(key: str, value: any, target: any) -> any {
    return call_host(workspace.getConfiguration(CONFIG_SECTION), "update", [key, value, target]);
}
