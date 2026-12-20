"""Local GitHub GraphQL endpoint for tests that run itree through ``gh``.

``gh`` treats ``GH_HOST=localhost:PORT`` as a GitHub Enterprise host and sends
GraphQL to ``https://localhost:PORT/api/graphql``. This server executes those
requests with graphql-core against GitHub's published schema
(``github/schema.graphql``) over fixed fixture data written in the schema's own
shape. See ``github/README.md``.
"""

import json
import ssl
import subprocess
import tempfile
import threading
from functools import cache
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

from graphql import (
    GraphQLEnumType,
    GraphQLList,
    GraphQLNonNull,
    GraphQLObjectType,
    GraphQLScalarType,
    build_schema,
    get_named_type,
    graphql_sync,
)

GITHUB = Path(__file__).resolve().parent / "github"


@cache
def schema():
    return build_schema((GITHUB / "schema.graphql").read_text())


def connection_node_type(named):
    """The node type of a GitHub connection type, or None for any other type."""
    if not isinstance(named, GraphQLObjectType) or not named.name.endswith("Connection"):
        return None
    nodes = named.fields.get("nodes")
    return None if nodes is None else get_named_type(nodes.type)


def check(value, field_type, where):
    """Fail unless ``value`` conforms to ``field_type`` in the published schema."""
    if isinstance(field_type, GraphQLNonNull):
        if value is None:
            raise ValueError(f"{where} is non-null in the schema")
        return check(value, field_type.of_type, where)
    if value is None:
        return
    if isinstance(field_type, GraphQLList):
        if not isinstance(value, list):
            raise ValueError(f"{where} must be a list")
        for index, item in enumerate(value):
            check(item, field_type.of_type, f"{where}[{index}]")
        return
    node_type = connection_node_type(field_type)
    if node_type is not None:
        if not isinstance(value, list):
            raise ValueError(f"{where} holds the list of {node_type.name} nodes")
        for index, item in enumerate(value):
            check(item, node_type, f"{where}[{index}]")
        return
    if isinstance(field_type, GraphQLEnumType):
        if value not in field_type.values:
            raise ValueError(f"{where}: {value!r} is not a {field_type.name} value")
        return
    if isinstance(field_type, GraphQLScalarType):
        field_type.serialize(value)
        return
    if not isinstance(field_type, GraphQLObjectType) or not isinstance(value, dict):
        raise ValueError(f"{where} must be a {field_type.name} object")
    for key, item in value.items():
        field = field_type.fields.get(key)
        if field is None:
            raise ValueError(f"{where}: {field_type.name} has no field {key!r}")
        check(item, field.type, f"{where}.{key}")


def load_fixture(path):
    data = json.loads(Path(path).read_text())
    check(data, schema().query_type, Path(path).name)
    return data


def resolve(source, info, **args):
    value = source.get(info.field_name) if isinstance(source, dict) else None
    if info.parent_type.name == "Query" and info.field_name == "repository":
        if value is None or value["nameWithOwner"] != f"{args['owner']}/{args['name']}":
            return None
        return value
    if connection_node_type(get_named_type(info.return_type)) is None or not isinstance(value, list):
        return value
    nodes = [node for node in value if "states" not in args or args["states"] is None or node["state"] in args["states"]]
    start = int(args["after"]) if args.get("after") else 0
    end = start + args["first"] if args.get("first") is not None else len(nodes)
    page = nodes[start:end]
    return {
        "nodes": page,
        "totalCount": len(nodes),
        "pageInfo": {
            "hasNextPage": end < len(nodes),
            "hasPreviousPage": start > 0,
            "startCursor": str(start) if page else None,
            "endCursor": str(start + len(page)) if page else None,
        },
    }


class Handler(BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        pass

    def answer(self, status, body):
        payload = json.dumps(body).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    def do_GET(self):
        self.answer(404, {"message": f"Not Found: GET {self.path} is not served by the GraphQL fixture"})

    def do_POST(self):
        request = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        if self.path != "/api/graphql":
            self.answer(404, {"message": f"Not Found: POST {self.path} is not served by the GraphQL fixture"})
            return
        result = graphql_sync(
            schema(),
            request["query"],
            root_value=self.server.fixture,
            variable_values=request.get("variables"),
            operation_name=request.get("operationName"),
            field_resolver=resolve,
        )
        body = {"data": result.data}
        if result.errors:
            body["errors"] = [error.formatted for error in result.errors]
        self.server.requests.append(request)
        self.answer(200, body)


class GitHubGraphQL:
    """Serve one fixture over TLS; ``env`` points ``gh`` at it."""

    def __init__(self, fixture):
        self.fixture = load_fixture(fixture)

    def __enter__(self):
        self.directory = tempfile.TemporaryDirectory()
        directory = Path(self.directory.name)
        key, cert = directory / "key.pem", directory / "cert.pem"
        subprocess.run(
            ["openssl", "req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:prime256v1",
             "-nodes", "-days", "1", "-subj", "/CN=localhost", "-addext", "subjectAltName=DNS:localhost",
             "-keyout", key, "-out", cert],
            check=True, capture_output=True,
        )
        context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
        context.load_cert_chain(cert, key)
        self.server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.server.socket = context.wrap_socket(self.server.socket, server_side=True)
        self.server.fixture = self.fixture
        self.server.requests = []
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.thread.start()
        # gh verifies the server with the platform trust store plus this certificate.
        bundle = directory / "ca-bundle.pem"
        bundle.write_text(Path(ssl.get_default_verify_paths().cafile).read_text() + cert.read_text())
        self.env = {
            "GH_HOST": f"localhost:{self.server.server_port}",
            "GH_ENTERPRISE_TOKEN": "fixture",
            "SSL_CERT_FILE": str(bundle),
        }
        return self

    @property
    def requests(self):
        return list(self.server.requests)

    def __exit__(self, *exc):
        self.server.shutdown()
        self.server.server_close()
        self.thread.join()
        self.directory.cleanup()
