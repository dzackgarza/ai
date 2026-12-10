#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.12"
# dependencies = [
#     "pyyaml",
#     "tomlkit",
# ]
# ///
"""
MCP Configuration Synchronizer
==============================
Reads mcp-servers.yml and propagates MCP server configurations to all harnesses.
Only updates the MCP section - preserves all other config data.

Supports:
- JSON configs (opencode, amp, claude, kilo, gemini, qwen, antigravity)
- TOML configs (codex)

Usage:
    just sync-mcp-configs [--dry-run] [--harness <name>]
    python3 mcp/sync_mcp_configs.py [--dry-run] [--harness <name>]
"""

import argparse
import json
import os
import re
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Any

import tomlkit
import yaml


@dataclass
class HarnessFormat:
    """Descriptor for how a harness expects its MCP configuration."""

    name: str
    remote_url_key: str = "url"
    remote_type: str | None = None
    remote_headers: bool = False
    local_type: str | None = None
    command_as_list: bool = False
    args_key: str | None = "args"
    env_key: str = "env"
    include_enabled: bool = False
    json_path: str = "mcp"
    is_toml: bool = False


HARNESS_FORMATS = {
    "opencode": HarnessFormat(
        name="opencode",
        remote_type="remote",
        local_type="local",
        env_key="environment",
        command_as_list=True,
        args_key=None,
    ),
    "claude": HarnessFormat(
        name="claude",
        remote_url_key="url",
        remote_type="http",
        local_type="stdio",
    ),
    "amp": HarnessFormat(
        name="amp",
        json_path="amp.mcpServers",
    ),
    "kilo": HarnessFormat(
        name="kilo",
    ),
    "gemini": HarnessFormat(
        name="gemini",
        remote_url_key="httpUrl",
    ),
    "qwen": HarnessFormat(
        name="qwen",
        remote_url_key="httpUrl",
    ),
    "antigravity-cli": HarnessFormat(
        name="antigravity-cli",
        remote_url_key="serverUrl",
        remote_headers=True,
    ),
    "codex": HarnessFormat(
        name="codex",
        include_enabled=True,
        is_toml=True,
        json_path="mcp_servers",
    ),
}


PROJECT_FILES = {
    "claude": (".mcp.json", "mcpServers"),
    "opencode": ("opencode.json", "mcp"),
    "codex": (".codex/config.toml", "mcp_servers"),
}

ENV_TOKEN_PATTERN = re.compile(r"\{env:([^}]+)\}")
RECOMMENDED_SYNC_RECIPE = "just sync-mcp-configs"


def expand_path(path: str) -> Path:
    """Expand ~ and environment variables in path."""
    return Path(os.path.expandvars(os.path.expanduser(path)))


def resolve_env_tokens(value: Any) -> Any:
    """Resolve {env:VAR_NAME} placeholders in string values."""
    if isinstance(value, str):
        matches = ENV_TOKEN_PATTERN.findall(value)
        for var_name in matches:
            env_val = os.environ.get(var_name)
            if env_val is None:
                raise ValueError(
                    f"Required environment variable '{var_name}' is not set"
                )
            value = value.replace(f"{{env:{var_name}}}", env_val)
        return value
    elif isinstance(value, list):
        return [resolve_env_tokens(item) for item in value]
    elif isinstance(value, dict):
        return {k: resolve_env_tokens(v) for k, v in value.items()}
    return value


def resolve_local_server_fields(config: dict) -> tuple[str, list[str], dict, str]:
    """Extract and resolve fields for a local server."""
    command = config.get("command", "")
    args = config.get("args", [])
    env = config.get("env", {})
    cwd = config.get("cwd", "")

    return (
        resolve_env_tokens(command),
        resolve_env_tokens(args),
        resolve_env_tokens(env),
        resolve_env_tokens(cwd),
    )


def build_server_config(config: dict, server_type: str, fmt: HarnessFormat) -> dict:
    """Unified builder for any harness format."""
    result = {}

    if server_type == "remote":
        if fmt.remote_type:
            result["type"] = fmt.remote_type
        result[fmt.remote_url_key] = resolve_env_tokens(config.get("url", ""))
        if fmt.remote_headers and config.get("headers"):
            result["headers"] = resolve_env_tokens(config["headers"])
    else:
        command, args, env, cwd = resolve_local_server_fields(config)

        if fmt.local_type:
            result["type"] = fmt.local_type

        if fmt.command_as_list:
            result["command"] = [command] + args
        else:
            result["command"] = command
            if fmt.args_key:
                result[fmt.args_key] = args

        if env:
            result[fmt.env_key] = env
        if cwd:
            result["cwd"] = cwd

    if fmt.include_enabled:
        result["enabled"] = config.get("enabled", True)

    return result


def existing_project_dirs(server_config: dict) -> list[Path]:
    return [d for d in map(expand_path, server_config.get("projects", [])) if d.is_dir()]


def build_mcp_config_for_harness(
    yaml_config: dict,
    harness_name: str,
    fmt: HarnessFormat,
    project_dir: Path | None = None,
) -> dict:
    """Build a complete MCP config dict for a specific harness."""
    mcp_servers = {}

    for name, server_config in yaml_config.get("common", {}).items():
        if not server_config.get("enabled", True):
            continue

        projects = server_config.get("projects")
        if project_dir is not None:
            if project_dir not in map(expand_path, projects or []):
                continue
        elif projects and (
            harness_name in PROJECT_FILES or not existing_project_dirs(server_config)
        ):
            continue

        if server_config.get("preserve", False):
            continue

        if harness_name in server_config.get("exclude_harnesses", []):
            continue

        server_type = server_config.get("type", "local")
        try:
            mcp_servers[name] = build_server_config(server_config, server_type, fmt)
        except ValueError as exc:
            raise ValueError(f"{harness_name}.{name}: {exc}") from exc

    return mcp_servers


def preserved_server_names(yaml_config: dict) -> set[str]:
    """Names of servers written by an external tool, which this sync must not clobber.

    The sync replaces a harness's whole MCP section, so a server some other program
    injects (and keeps up to date) would be deleted on every run. Listing it with
    `preserve: true` keeps whatever that program last wrote.
    """
    return {
        name
        for name, server_config in yaml_config.get("common", {}).items()
        if server_config.get("preserve", False)
    }


def carry_over_preserved(
    mcp_servers: dict, existing: dict, preserve: set[str]
) -> dict:
    """Re-add externally owned servers from the harness's current config."""
    for name in preserve:
        if name in existing:
            mcp_servers[name] = existing[name]
    return mcp_servers


def load_yaml_config(path: Path) -> dict:
    """Load and parse the master MCP YAML config."""
    with open(path) as f:
        return yaml.safe_load(f)


def ensure_required_sync_environment():
    """Ensure direnv has loaded the required env variables."""
    if os.environ.get("DIRENV_DIR") is None:
        print(
            "ERROR: direnv .envrc was not loaded before syncing MCP configs.\n"
            "Run this script via `just sync-mcp-configs` so direnv loads the required environment.",
            file=sys.stderr,
        )
        sys.exit(1)


def set_nested_value(config: dict, json_path: str, value: Any) -> None:
    """Set a value in a nested dict using dot notation path.
    Supports literal keys with dots if they are already present.
    """
    if json_path in config:
        config[json_path] = value
        return

    keys = json_path.split(".")
    current = config
    for key in keys[:-1]:
        if key not in current:
            current[key] = {}
        current = current[key]
    current[keys[-1]] = value


def get_nested_value(config: dict, json_path: str) -> dict:
    """Read the current MCP section, mirroring set_nested_value's path handling."""
    if json_path in config:
        current = config[json_path]
    else:
        current = config
        for key in json_path.split("."):
            if not isinstance(current, dict) or key not in current:
                return {}
            current = current[key]
    return current if isinstance(current, dict) else {}


def sync_json_harness(
    config_path: Path,
    mcp_servers: dict,
    json_path: str,
    dry_run: bool = False,
    preserve: set[str] | None = None,
) -> bool:
    """Sync MCP configuration to a JSON harness (preserves all other config)."""
    if config_path.exists():
        with open(config_path) as f:
            config = json.load(f)
    else:
        config = {}

    if preserve:
        mcp_servers = carry_over_preserved(
            dict(mcp_servers), get_nested_value(config, json_path), preserve
        )

    set_nested_value(config, json_path, mcp_servers)

    if dry_run:
        print(f"  Would update {config_path}")
        print(f"  MCP servers: {list(mcp_servers.keys())}")
        return True

    config_path.parent.mkdir(parents=True, exist_ok=True)
    with open(config_path, "w") as f:
        json.dump(config, f, indent=2)
        f.write("\n")

    print(f"  ✓ Updated {config_path}")
    print(f"  MCP servers: {list(mcp_servers.keys())}")
    return True


def sync_toml_harness(
    config_path: Path,
    mcp_servers: dict,
    toml_key: str,
    dry_run: bool = False,
    preserve: set[str] | None = None,
    create_missing: bool = False,
) -> bool:
    """Sync MCP configuration to a TOML harness."""
    if not config_path.exists() and not create_missing:
        print(f"  ERROR: Config file not found: {config_path}")
        return False

    config = tomlkit.document()
    if config_path.exists():
        with open(config_path) as f:
            config = tomlkit.parse(f.read())

    if preserve:
        mcp_servers = carry_over_preserved(
            dict(mcp_servers), config.get(toml_key, {}), preserve
        )

    mcp_section = tomlkit.table()
    for name, server_config in mcp_servers.items():
        mcp_section[name] = server_config

    config[toml_key] = mcp_section

    if dry_run:
        print(f"  Would update {config_path}")
        print(f"  MCP servers: {list(mcp_servers.keys())}")
        return True

    config_path.parent.mkdir(parents=True, exist_ok=True)
    with open(config_path, "w") as f:
        f.write(tomlkit.dumps(config))

    print(f"  ✓ Updated {config_path}")
    print(f"  MCP servers: {list(mcp_servers.keys())}")
    return True


def sync_projects(yaml_config: dict, dry_run: bool, only: str | None) -> None:
    directories = sorted(
        {
            expand_path(d)
            for server_config in yaml_config.get("common", {}).values()
            if server_config.get("enabled", True)
            for d in server_config.get("projects", [])
        }
    )
    for directory in directories:
        if not directory.is_dir():
            print(f"Skipping project {directory}: directory does not exist on this host\n")
            continue
        for name, harness_config in yaml_config.get("harnesses", {}).items():
            if name not in PROJECT_FILES or (only and only != name):
                continue
            if not harness_config.get("enabled", True):
                continue
            relative, key = PROJECT_FILES[name]
            fmt = HARNESS_FORMATS[name]
            mcp_servers = build_mcp_config_for_harness(yaml_config, name, fmt, directory)
            if not mcp_servers:
                continue
            print(f"Syncing {name} for project {directory}...")
            target = directory / relative
            if fmt.is_toml:
                sync_toml_harness(target, mcp_servers, key, dry_run, create_missing=True)
            else:
                sync_json_harness(target, mcp_servers, key, dry_run)
            print()


def main():
    parser = argparse.ArgumentParser(description="Sync MCP configurations")
    parser.add_argument("--dry-run", action="store_true", help="Dry run")
    parser.add_argument("--harness", type=str, help="Sync specific harness")
    parser.add_argument(
        "--config", type=str, default="mcp/mcp-servers.yml", help="YAML config"
    )
    args = parser.parse_args()

    ensure_required_sync_environment()

    config_path = Path(args.config)
    if not config_path.exists():
        print(f"Error: Config file not found: {config_path}")
        sys.exit(1)

    yaml_config = load_yaml_config(config_path)
    preserve = preserved_server_names(yaml_config)
    print(f"Loaded MCP configuration from {config_path}\n")

    for name, harness_config in yaml_config.get("harnesses", {}).items():
        if args.harness and args.harness != name:
            continue

        if not harness_config.get("enabled", True):
            print(f"⊘ Skipping {name} (disabled)")
            continue

        print(f"Syncing {name}...")

        if name not in HARNESS_FORMATS:
            print(
                f"  ERROR: Unknown harness format '{name}'. Valid formats are: {', '.join(HARNESS_FORMATS.keys())}"
            )
            import sys

            sys.exit(1)
        fmt = HARNESS_FORMATS[name]

        try:
            mcp_servers = build_mcp_config_for_harness(yaml_config, name, fmt)
        except ValueError as exc:
            print(f"  ERROR: {exc}\n")
            continue

        config_file_path = expand_path(harness_config["config_path"])
        json_path = harness_config.get("json_path", fmt.json_path)

        if fmt.is_toml:
            success = sync_toml_harness(
                config_file_path, mcp_servers, json_path, args.dry_run, preserve
            )
        else:
            success = sync_json_harness(
                config_file_path, mcp_servers, json_path, args.dry_run, preserve
            )

            if name == "opencode":
                skeleton = config_file_path.parent / "configs" / "config_skeleton.json"
                if skeleton.exists():
                    sync_json_harness(
                        skeleton, mcp_servers, json_path, args.dry_run, preserve
                    )

        if not success:
            print(f"  ✗ Failed to sync {name}")
        print()

    sync_projects(yaml_config, args.dry_run, args.harness)

    print("Done!" if not args.dry_run else "Dry run complete!")


if __name__ == "__main__":
    main()
