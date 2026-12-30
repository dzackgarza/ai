#!/usr/bin/env bash
# Export only turn timings and token counters from shared memory.
# One file per session keeps parallel exports separate. No transcript text is retained.
set -euo pipefail

if [[ ${1-} == --session ]]; then
    session=$2
    memory export "$session" --to - | jq -cn --argjson session "$session" '
      reduce inputs as $e ({};
        $e.payload as $p | $p.turn_id as $id |
        if $id == null then .
        elif $e.type == "event_msg" and $p.type == "task_started" then
          .[$id].starts += 1
        elif $e.type == "turn_context" then
          .[$id].models += [$p.model]
        elif $e.type == "token_usage_record" and $p.turn_token_usage.output_tokens != null then
          .[$id].outputs += [$p.turn_token_usage.output_tokens] |
          .[$id].usage = $p.turn_token_usage
        elif $e.type == "event_msg" and $p.type == "task_complete" then
          .[$id].ends += [$p.duration_ms]
        else . end)
      | to_entries[]
      | .key as $turn | .value
      | select(.starts == 1 and (.ends|length)==1 and (.models|unique|length)==1)
      | select(.models[0] != null and .ends[0] > 0 and (.outputs|length)>0)
      | select(.outputs == (.outputs|sort))
      | select(.usage.input_tokens != null and .usage.cached_input_tokens != null)
      | {session:$session, turn:$turn, model:.models[0], ms:.ends[0], output:.outputs[-1],
         input:.usage.input_tokens, total:.usage.total_tokens, cached:.usage.cached_input_tokens}' > "$3/$session"
    exit
fi

# Frozen December sample. The latest 20 sessions per origin in the 0.1–30 MB
# size window, plus the seven local operations from evidence.json.
sessions=(
    10419 10418 10416 10415 10414 10350 10349 10348 10345 10343
    10339 10336 10335 10334 10333 10331 10205 10203 10202 10201
    10383 10275 10274 10273 10272 10271 10270 10269 10268 10267
    10266 10265 10264 10263 10262 10261 10260 10259 10258 10257
    356 355 354 353 352 351 350 349 348 347
    346 345 344 343 342 341 340 339 338 337
    471 608 671 490 694 553 579
)
scratch=$(mktemp -d)
trap 'rm -f "$scratch"/*; rmdir "$scratch"' EXIT
printf '%s\n' "${sessions[@]}" | xargs -P 3 -I ID bash "$0" --session ID "$scratch"
# Exclude copied turn IDs across forks and hosts.
jq -sc 'group_by(.turn) | map(select(length == 1) | .[0]) | sort_by(.session, .turn)' "$scratch"/*
