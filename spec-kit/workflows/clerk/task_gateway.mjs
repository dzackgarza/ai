import { createServer as createLocalEndpoint } from "node:http"
import { createServer } from "node:https"
import { createInterface } from "node:readline"
import { execFileSync } from "node:child_process"
import { gunzipSync } from "node:zlib"
import { createMitmCA, disposeMitmCASync } from "./node_modules/@anthropic-ai/sandbox-runtime/dist/sandbox/mitm-ca.js"
import { secureContextFor } from "./node_modules/@anthropic-ai/sandbox-runtime/dist/sandbox/mitm-leaf.js"
import { buildMaskedFileBinds, MaskedFileStore } from "./node_modules/@anthropic-ai/sandbox-runtime/dist/sandbox/credential-mask-files.js"
import { SentinelRegistry } from "./node_modules/@anthropic-ai/sandbox-runtime/dist/sandbox/credential-sentinel.js"
import { fileURLToPath } from "node:url"

function standalone({client, model}, operation) {
  const flow = fileURLToPath(new URL("../formal/.lake/build/bin/flow", import.meta.url))
  const input = JSON.stringify({client, model, operation}) + "\n"
  const reply = JSON.parse(execFileSync(flow, ["decide", "task-provider"], {input}))
  if (!Object.hasOwn(reply, "ok")) throw Error("Provider operation unavailable")
  return reply.ok
}

function metadata(text) {
  const frames = text.split(/\r?\n/).filter(line => line.startsWith("data:"))
    .map(line => line.slice(5).trim()).filter(value => value && value !== "[DONE]").map(value => JSON.parse(value))
  if (!frames.length) frames.push(JSON.parse(text))
  return frames.map(({type, usage, usageMetadata, response}) => ({
    type, usage, usageMetadata,
    response: response && {usage: response.usage, usageMetadata: response.usageMetadata},
  }))
}

function decode(bytes, encoding) {
  if (!encoding || encoding === "identity") return bytes
  if (encoding === "gzip") return gunzipSync(bytes, {maxOutputLength: 64 << 20})
  if (encoding === "zstd") return execFileSync("/usr/bin/zstd", ["-dc"], {input: bytes, maxBuffer: 64 << 20})
  throw Error("Unsupported request encoding")
}

async function relay(req, res, hosts, registry, control, decide) {
  const host = req.socket.servername
  const url = new URL(req.url, "https://" + host)
  if (!hosts.includes(host) || url.origin !== "https://" + host || url.username || url.password) {
    return res.writeHead(403).end()
  }
  const chunks = []
  let size = 0
  for await (const part of req) {
    size += part.length
    if (size > 64 << 20) throw Error("Request too large")
    chunks.push(part)
  }
  const input = req.method === "POST" ? JSON.parse(decode(Buffer.concat(chunks), req.headers["content-encoding"])) : undefined
  const {status, budget} = await decide({admit: {
    host, method: req.method, path: url.pathname, model: typeof input?.model === "string" ? input.model : null,
  }})
  if (status !== 200) return res.writeHead(status).end()
  const headers = {authorization: req.headers.authorization}
  if (!headers.authorization) return res.writeHead(401).end()
  registry.substituteInHeaders(headers, host, (name, allowed) => name === allowed)
  if (headers.authorization === req.headers.authorization) return res.writeHead(401).end()
  for (const key of ["user-agent", "content-type", "accept", "anthropic-version", "anthropic-beta",
                     "chatgpt-account-id", "openai-beta", "originator", "session_id", "x-goog-api-client",
                     "x-app", "x-stainless-runtime", "x-stainless-lang"]) {
    if (req.headers[key]) headers[key] = req.headers[key]
  }
  if (budget) {
    const {parent, child, field, fixed} = budget
    const target = parent ? (input[parent][child] ??= {}) : input
    if (!target || typeof target !== "object" || Array.isArray(target)) return res.writeHead(400).end()
    const cap = await control({request: target[field] ?? null})
    if (!Number.isSafeInteger(cap) || cap < 1) throw Error("No grant")
    Object.assign(target, fixed, {[field]: cap})
  }
  const body = JSON.stringify(input)
  const reply = await fetch(url, {method: req.method, headers, body, redirect: "error", signal: AbortSignal.timeout(300000)})
  if (!reply.ok) {
    if (budget) await control({refused: reply.status})
    return res.writeHead(reply.status).end()
  }
  const content = await reply.text()
  if (budget) {
    const generated = await decide({frames: metadata(content)})
    if (await control({generated}) !== true) throw Error("No usage receipt")
  }
  res.writeHead(reply.status, {"content-type": reply.headers.get("content-type") ?? "application/json"}).end(content)
}

async function main(options) {
  const {address, login} = options
  const input = createInterface({input: process.stdin})
  input.on("close", () => process.exit(0))
  const replies = input[Symbol.asyncIterator]()
  async function control(event) {
    console.log(JSON.stringify(event))
    const {value} = await replies.next()
    return JSON.parse(value)
  }
  let tail = Promise.resolve()
  const decide = options.provider
    ? provider => control({provider})
    : operation => standalone(options, operation)
  const {local, hosts} = options.provider ?? await decide({domains: options.domains})
  if (local) {
    const endpoint = createLocalEndpoint((req, res) => {
      if (req.method !== local.method || req.url !== local.path) return res.writeHead(400).end()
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
    tail = tail.then(() => relay(req, res, hosts, registry, control, decide)).catch(() => process.exit(1))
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
