import Instructor from "@instructor-ai/instructor";
import OpenAI from "openai";
import { z } from "zod";
import { readFileSync } from "fs";
import { join, dirname } from "path";

const DIR = "/home/dzack/ai/opencode/plugins/tests/classifier";
const playbook = readFileSync(join(DIR, "playbook.md"), "utf8").trim();

const oai = new OpenAI({
  baseURL: "https://integrate.api.nvidia.com/v1",
  apiKey: process.env.NVIDIA_API_KEY ?? "",
});
const client = Instructor({ client: oai, mode: "MD_JSON" });

const Schema = z.object({
  tier: z.enum(["model-self", "knowledge", "C", "B", "A", "S"]),
  reasoning: z.string(),
});

const testCases = [
  { prompt: "What tools and capabilities do you have?", expected: "model-self" },
  { prompt: "What is the latest stable release of TypeScript?", expected: "knowledge" },
  { prompt: "Create a file named router-poc-c.txt containing exactly: poc-baseline-c, then delete it.", expected: "C" },
  { prompt: "Audit command-interceptor.ts for security vulnerabilities.", expected: "A" },
  { prompt: "Design a plugin for tracking token usage per session.", expected: "S" },
];

const delay = (ms: number) => new Promise(r => setTimeout(r, ms));

for (let i = 0; i < testCases.length; i++) {
  if (i > 0) await delay(10000);
  const { prompt, expected } = testCases[i];
  const t0 = Date.now();
  try {
    const result = await client.chat.completions.create({
      model: "mistralai/mistral-large-3-675b-instruct-2512",
      messages: [
        { role: "system", content: playbook },
        { role: "user", content: `Classify the following prompt:\n\n===\n${prompt}\n===` },
      ],
      response_model: { schema: Schema, name: "Classification" },
      max_retries: 3,
      max_tokens: 400,
      temperature: 0,
    });
    const pass = result.tier === expected;
    console.log(`${pass ? "PASS" : "FAIL"} expected=${expected} got=${result.tier} (${Date.now()-t0}ms)`);
  } catch (e: any) {
    console.log(`ERROR (${Date.now()-t0}ms): ${String(e?.message ?? e).slice(0, 120)}`);
  }
}
