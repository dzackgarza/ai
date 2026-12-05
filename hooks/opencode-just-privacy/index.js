import { spawn } from "node:child_process"
import path from "node:path"
import { fileURLToPath } from "node:url"

const SCRIPT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../just-privacy.py")
const SHELL_TOOLS = new Set(["bash", "shell", "pty_spawn"])

function extractCommand(tool, input) {
  if (!input || typeof input !== "object") return null
  if (tool === "pty_spawn") {
    const cmd = typeof input.command === "string" ? input.command : ""
    const args = Array.isArray(input.args) ? input.args.map(String) : []
    return cmd ? [cmd, ...args] : null
  }
  const cmd = input.command ?? input.cmd
  if (typeof cmd === "string" && cmd.trim()) return cmd
  if (Array.isArray(cmd) && cmd.length) return cmd.map(String)
  return null
}

function runHook(payload) {
  return new Promise((resolve, reject) => {
    const child = spawn("uv", ["run", "--locked", "--script", SCRIPT], {
      stdio: ["pipe", "pipe", "pipe"],
      env: process.env,
    })
    let stdout = ""
    let stderr = ""
    child.stdout.on("data", (chunk) => {
      stdout += chunk.toString()
    })
    child.stderr.on("data", (chunk) => {
      stderr += chunk.toString()
    })
    child.on("error", reject)
    child.on("close", (code) => {
      if (code !== 0 && !stdout.trim()) {
        reject(new Error(`just-privacy hook failed (exit ${code}): ${stderr.trim()}`))
        return
      }
      resolve(stdout.trim())
    })
    child.stdin.end(JSON.stringify(payload))
  })
}

export default {
  id: "just-privacy",
  async setup(ctx) {
    const baseDir = ctx?.location?.directory || process.cwd()
    await ctx.tool.hook("execute.before", async (event) => {
      if (!SHELL_TOOLS.has(event?.tool)) return
      const input = event.input && typeof event.input === "object" ? event.input : {}
      const command = extractCommand(event.tool, input)
      if (!command) return
      const workdir = typeof input.workdir === "string" ? input.workdir : undefined
      const raw = await runHook({
        cwd: baseDir,
        tool_input: { command, ...(workdir ? { workdir } : {}) },
      })
      if (!raw) return
      const parsed = JSON.parse(raw)
      const out = parsed?.hookSpecificOutput
      if (out?.permissionDecision === "deny") {
        throw new Error(out.permissionDecisionReason || "Command blocked by just-privacy hook.")
      }
    })
  },
}
