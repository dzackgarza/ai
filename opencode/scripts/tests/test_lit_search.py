"""Check that the combined multi-source output reports each requested source with its answer state and error."""

import importlib.util
import io
import json
import sys
import unittest
from contextlib import redirect_stdout
from pathlib import Path
from unittest import mock

import requests

SCRIPT = (
    Path(__file__).resolve().parents[2]
    / "skills/research-discovery/literature-review/scripts/lit_search.py"
)


def load_script():
    spec = importlib.util.spec_from_file_location("lit_search", SCRIPT)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class FakeResponse:
    status_code = 200
    content = b"<PubmedArticleSet/>"

    def json(self):
        return {}


class LitSearchSourcesTest(unittest.TestCase):
    def test_all_sources_lists_failed_source_with_error(self) -> None:
        module = load_script()

        def fake_get(url, **kwargs):
            if url.startswith(module.CR_BASE_URL):
                raise requests.exceptions.ConnectionError("crossref refused")
            return FakeResponse()

        output = io.StringIO()
        with (
            mock.patch.object(module.requests, "get", fake_get),
            mock.patch.object(
                sys, "argv", ["lit_search.py", "search", "q", "--source", "all"]
            ),
            redirect_stdout(output),
        ):
            module.main()

        sources = json.loads(output.getvalue())["sources"]
        self.assertEqual(
            set(sources), {"semantic_scholar", "openalex", "crossref", "pubmed"}
        )
        self.assertEqual(sources["crossref"]["state"], "failed")
        self.assertIn("crossref refused", sources["crossref"]["error"])
        self.assertEqual(sources["openalex"]["state"], "answered")


if __name__ == "__main__":
    unittest.main()
