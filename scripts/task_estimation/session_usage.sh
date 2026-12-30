#!/usr/bin/env bash
# Inspect finalized JSONL events only. Active imports may end mid-record.
set -euo pipefail
for session in "$@"; do
    [[ $session =~ ^[0-9]+$ ]] || exit 2
    memory export "$session" --to - |
        LC_ALL=C perl -ne 'print if /\n\z/ && /^\{"timestamp":"[^"]+"(?:,"ordinal":\d+)?,"type":"(?:session_meta|turn_context|event_msg|token_usage_record|compacted)"/' |
        jq -cn --arg session "$session" '
            reduce inputs as $e ({session:$session, models:[], responses:{}, turns:{}, compactions:0};
              $e.payload as $p |
              if $e.type=="session_meta" then .thread=$p.id
              elif $e.type=="compacted" then .compactions+=1
              elif $e.type=="turn_context" then .models+=[$p.model]
              elif $e.type=="event_msg" and $p.type=="task_started" then
                .started //= $e.timestamp | .window=$p.model_context_window
              elif $e.type=="token_usage_record" and $p.turn_token_usage!=null then
                .through=$e.timestamp |
                .responses[$p.response_id]=true |
                .turns[$p.turn_id]=$p.turn_token_usage |
                .usage=$p.thread_token_usage
              else . end)
            | if .usage.total_tokens==null or
                 (.turns|map(.total_tokens)|add)!=.usage.total_tokens then
                error("No reconcilable usage snapshot")
              else . end
            | .models |= unique | .turns |= length | .responses |= length
            | .usage.uncached_input_tokens=(.usage.input_tokens-.usage.cached_input_tokens)'
done
