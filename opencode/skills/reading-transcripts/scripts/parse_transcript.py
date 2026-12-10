import argparse
import subprocess
import sys

from parse_agy_log import parse_agy
from parse_claude_log import parse_transcript as parse_claude
from parse_codex_log import parse_codex_jsonl
from parse_gemini_log import parse_gemini_json
from parse_kilocode_log import parse_kilocode_json
from parse_qwen_log import parse_qwen_jsonl

OCM_PACKAGE = "git+https://github.com/dzackgarza/opencode-manager.git"

PARSERS = {
    "claude": parse_claude,
    "codex": parse_codex_jsonl,
    "kilocode": parse_kilocode_json,
    "gemini": parse_gemini_json,
    "agy": parse_agy,
    "qwen": parse_qwen_jsonl,
}


def main():
    parser = argparse.ArgumentParser(
        description="Unified transcript parser for all agent CLIs"
    )
    parser.add_argument(
        "--harness",
        type=str,
        required=True,
        choices=["opencode", *PARSERS],
        help="Which agent CLI produced this transcript",
    )
    parser.add_argument("identifier", type=str, help="File path or ID to parse")

    args = parser.parse_args()

    try:
        if args.harness == "opencode":
            subprocess.run(
                [
                    "uvx",
                    "--from",
                    OCM_PACKAGE,
                    "ocm",
                    "transcript",
                    args.identifier,
                ],
                check=True,
            )
        else:
            PARSERS[args.harness](args.identifier)

    except subprocess.CalledProcessError as e:
        print(f"Error parsing transcript: {e}")
        sys.exit(1)
    except (BrokenPipeError, KeyboardInterrupt):
        sys.exit(0)


if __name__ == "__main__":
    main()
