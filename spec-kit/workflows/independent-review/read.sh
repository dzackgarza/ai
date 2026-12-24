#!/usr/bin/env bash
set -uo pipefail

export PATH=$HOME/.opencode/bin:$PATH
prompt=$PWD/ai/spec-kit/workflows/independent-review/prompt.md
mkdir -p result
cd review || exit 1
echo '[]' > ../result/attempts.json
models=(opencode/big-pickle opencode/deepseek-v4.1-flash-free opencode/nemotron-3.5-super-vl-free)
for model in "${models[@]}"; do
  name=${model#*/}
  started=$(date -u +%FT%TZ)
  env -u GITHUB_TOKEN timeout 1100 opencode run --format json --model "$model" "$(cat "$prompt")" \
    > "../result/$name.jsonl" 2> "../result/$name.err" < /dev/null
  code=$?
  jq -rs '[.[] | select(.type == "text") | .part.text] | last // ""' "../result/$name.jsonl" > ../result/answer.txt || : > ../result/answer.txt
  jq -n --slurpfile attempts ../result/attempts.json --rawfile answer ../result/answer.txt --arg model "$model" \
    --arg started "$started" --arg ended "$(date -u +%FT%TZ)" --argjson code "$code" \
    --arg transcript "$(sha256sum < "../result/$name.jsonl" | cut -d' ' -f1)" \
    --arg prompt "$(sha256sum < "$prompt" | cut -d' ' -f1)" \
    '$attempts[0] + [{model: $model, started: $started, ended: $ended, exit: $code, prompt_sha256: $prompt,
      transcript_sha256: $transcript, answer: $answer}]' > ../result/next.json
  mv ../result/next.json ../result/attempts.json
  tail -c 2000 "../result/$name.err"
  if grep -q '"verdict"' ../result/answer.txt; then exit 0; fi
done
echo "No model returned a verdict." >&2
exit 1
