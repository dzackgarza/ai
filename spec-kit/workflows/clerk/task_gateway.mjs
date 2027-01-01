import { createServer as createLocalEndpoint } from "node:http"
import { createServer } from "node:https"
import { createInterface } from "node:readline"
import { execFileSync } from "node:child_process"
import { gunzipSync } from "node:zlib"
import { createMitmCA, disposeMitmCASync } from "./node_modules/@anthropic-ai/sandbox-runtime/dist/sandbox/mitm-ca.js"
import { secureContextFor } from "./node_modules/@anthropic-ai/sandbox-runtime/dist/sandbox/mitm-leaf.js"
import { buildMaskedFileBinds, MaskedFileStore } from "./node_modules/@anthropic-ai/sandbox-runtime/dist/sandbox/credential-mask-files.js"
import { SentinelRegistry } from "./node_modules/@anthropic-ai/sandbox-runtime/dist/sandbox/credential-sentinel.js"

const routes = {
  claude: { hosts: ["api.anthropic.com"], paths: ["/v1/messages"], limit: "max_tokens" },
  codex: { hosts: ["chatgpt.com"], paths: ["/backend-api/codex/responses"], limit: "max_output_tokens" },
  agy: {
    hosts: ["cloudcode-pa.googleapis.com", "daily-cloudcode-pa.googleapis.com", "www.googleapis.com"],
    paths: ["/v1internal:generateContent", "/v1internal:streamGenerateContent"],
    limit: "maxOutputTokens",
  },
}

function usage(client, text) {
  const frames = text.split(/\r?\n/).filter(line => line.startsWith("data:"))
    .map(line => line.slice(5).trim()).filter(value => value && value !== "[DONE]").map(value => JSON.parse(value))
  if (!frames.length) frames.push(JSON.parse(text))
  const last = frames.at(-1)
  if (client === "codex") {
    if (!["response.completed", "response.incomplete"].includes(last.type)) return null
    return last.response?.usage?.output_tokens
  }
  if (client === "claude") {
    if (last.type === "message") return last.usage?.output_tokens
    if (last.type !== "message_stop") return null
    return frames.findLast(f => f.type === "message_delta")?.usage?.output_tokens
  }
  const counts = (last.response ?? last).usageMetadata
  if (!counts || !Number.isSafeInteger(counts.candidatesTokenCount)) return null
  return counts.candidatesTokenCount + (counts.thoughtsTokenCount ?? 0)
}

function decode(bytes, encoding) {
  if (!encoding || encoding === "identity") return bytes
  if (encoding === "gzip") return gunzipSync(bytes, {maxOutputLength: 64 << 20})
  if (encoding === "zstd") return execFileSync("/usr/bin/zstd", ["-dc"], {input: bytes, maxBuffer: 64 << 20})
  throw Error("Unsupported request encoding")
}

async function relay(req, res, options, registry, control) {
  const {client, model} = options
  const route = routes[client]
  const host = req.socket.servername
  const url = new URL(req.url, "https://" + host)
  const valid = route.hosts.includes(host) && url.origin === "https://" + host && !url.username && !url.password
  const profile = host === "www.googleapis.com"
  const generation = !profile && req.method === "POST" && route.paths.includes(url.pathname)
  const discovery = (client === "codex" && req.method === "GET" &&
      ["/backend-api/codex/models", "/backend-api/wham/accounts/check"].includes(url.pathname))
    || (client === "agy" && profile && req.method === "GET" && url.pathname === "/oauth2/v2/userinfo")
    || (client === "agy" && !profile && req.method === "POST" &&
        ["/v1internal:loadCodeAssist", "/v1internal:fetchAvailableModels", "/v1internal:fetchAdminControls",
         "/v1internal:fetchUserInfo", "/v1internal:retrieveUserQuotaSummary"].includes(url.pathname))
  if (!valid || !(generation || discovery)) return res.writeHead(403).end()
  const chunks = []
  let size = 0
  for await (const part of req) {
    size += part.length
    if (size > 64 << 20) throw Error("Request too large")
    chunks.push(part)
  }
  const headers = {authorization: req.headers.authorization}
  if (!headers.authorization) return res.writeHead(401).end()
  registry.substituteInHeaders(headers, host, (name, allowed) => name === allowed)
  if (headers.authorization === req.headers.authorization) return res.writeHead(401).end()
  for (const key of ["user-agent", "content-type", "accept", "anthropic-version", "anthropic-beta",
                     "chatgpt-account-id", "openai-beta", "originator", "session_id", "x-goog-api-client",
                     "x-app", "x-stainless-runtime", "x-stainless-lang"]) {
    if (req.headers[key]) headers[key] = req.headers[key]
  }
  let body
  if (req.method === "POST") {
    const input = JSON.parse(decode(Buffer.concat(chunks), req.headers["content-encoding"]))
    if (generation) {
      if (input.model !== model && !(client === "agy" && input.model === model + "-high")) {
        return res.writeHead(400).end()
      }
      const target = client === "agy" ? (input.request.generationConfig ??= {}) : input
      if (client === "agy") target.candidateCount = 1
      target[route.limit] = await control({request: target[route.limit] ?? null})
    }
    body = JSON.stringify(input)
  }
  const reply = await fetch(url, {method: req.method, headers, body, redirect: "error", signal: AbortSignal.timeout(300000)})
  if (!reply.ok) {
    if (generation) await control({refused: reply.status})
    return res.writeHead(reply.status).end()
  }
  const content = await reply.text()
  if (generation) await control({generated: usage(client, content) ?? null})
  res.writeHead(reply.status, {"content-type": reply.headers.get("content-type") ?? "application/json"}).end(content)
}

async function main(options) {
  const {client, address, login, domains} = options
  const input = createInterface({input: process.stdin})
  input.on("close", () => process.exit(0))
  const replies = input[Symbol.asyncIterator]()
  async function control(event) {
    console.log(JSON.stringify(event))
    const {value} = await replies.next()
    return JSON.parse(value)
  }
  let tail = Promise.resolve()
  if (client === "opencode") {
    const endpoint = createLocalEndpoint((req, res) => {
      if (req.method !== "POST" || req.url !== "/v1/chat/completions") return res.writeHead(400).end()
      tail = tail.then(async () => {
        const chunks = []
        let size = 0
        req.setTimeout(30000, () => req.destroy())
        for await (const part of req) {
          size += part.length
          if (size > 64 << 20) throw Error("Request too large")
          chunks.push(part)
        }
        req.setTimeout(0)
        const reply = await control({completion: JSON.parse(Buffer.concat(chunks))})
        res.writeHead(200, {"content-type": reply.type}).end(reply.content)
      }).catch(() => process.exit(1))
    })
    endpoint.listen(address, () => console.log("{}"))
    return
  }
  const hosts = routes[client].hosts
  if (!hosts.every(host => domains.includes(host))) throw Error("Unknown provider")
  const store = new MaskedFileStore()
  const registry = new SentinelRegistry()
  const ca = createMitmCA({})
  const close = () => {
    store.dispose()
    disposeMitmCASync(ca)
  }
  process.once("exit", close)
  process.once("SIGTERM", () => process.exit(0))
  const {binds} = buildMaskedFileBinds([login], hosts, registry, store)
  if (binds.length !== 1) throw Error("No masked login")
  const server = createServer({
    SNICallback(name, callback) {
      if (!hosts.includes(name)) return callback(Error("Unknown host"))
      callback(null, secureContextFor(ca, name))
    },
  }, (req, res) => {
    tail = tail.then(() => relay(req, res, options, registry, control)).catch(() => process.exit(1))
  })
  const endpoint = createLocalEndpoint((req, res) => res.writeHead(403).end())
  endpoint.on("connect", (req, socket, head) => {
    if (!hosts.some(host => req.url === host + ":443") || head.length) return socket.destroy()
    socket.write("HTTP/1.1 200 Connection Established\r\n\r\n")
    server.emit("connection", socket)
  })
  endpoint.listen(address, () => {
    console.log(JSON.stringify({login: binds[0].fakePath, trust: ca.certPath}))
  })
}

await main(JSON.parse(process.argv[2]))
