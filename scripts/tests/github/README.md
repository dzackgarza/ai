# GitHub GraphQL fixture server

Tests that run itree through `gh api graphql` point `gh` at a local GitHub
Enterprise-style host (`GH_HOST=localhost:PORT`). `github_api.py` serves
`POST /api/graphql` there by executing each request with
[graphql-core](https://github.com/graphql-python/graphql-core) against GitHub's
published GraphQL schema. Every other path answers 404, so a request the
fixtures do not cover fails instead of reaching github.com.

- `schema.graphql` is GitHub's public GraphQL schema as published by
  [octokit/graphql-schema](https://github.com/octokit/graphql-schema) tag
  `v16.0.0` (`schema.graphql`, sha256
  `50f341397d0141b476032a7d33f932a20f51cb65bdd3524e0f5b775a9d5b2bc7`). To update
  it, replace the file with a newer tag and update the tag and hash here.
- `fixtures/*.json` hold fixed data in the schema's own shape, rooted at
  `Query`. A connection field (`issues`, `subIssues`, `pullRequests`, …) holds the
  list of its nodes; the server applies `states`, `first` and `after` and builds
  `totalCount` and `pageInfo`. Every key, enum value and non-null field is checked
  against the schema before the server starts.
  Fields of interface or union type are not supported in fixtures and fail the
  check; select concrete fields (for example `nameWithOwner` instead of
  `owner { login }`).
- REST is not served. The assignment path (`get_repo_root`, `build_dag`,
  `pending_closing_prs` in itree) uses GraphQL only. A test that needs a REST
  endpoint must add fixtures validated against GitHub's published OpenAPI
  description ([github/rest-api-description](https://github.com/github/rest-api-description))
  rather than hand-written responses.
