WITH candidates AS MATERIALIZED (
  SELECT s.id, s.host, (s.started AT TIME ZONE 'UTC')::date AS day,
         r.row AS header, u.request
  FROM session s
  JOIN session_source ss ON ss.session_id = s.id AND ss.tbl = 'session_v2'
  CROSS JOIN LATERAL (
    SELECT row FROM source_row
    WHERE (host, db_path, tbl, pk) = (s.host, ss.db_path, ss.tbl, ss.pk)
      AND NOT deleted LIMIT 1
  ) r
  CROSS JOIN LATERAL (
    SELECT min(text) FILTER (WHERE role = 'user') AS request
    FROM message WHERE session_id = s.id
    HAVING count(*) FILTER (WHERE role = 'user') = 1 AND count(*) = count(time)
  ) u
  WHERE s.harness = 'opencode' AND s.origin = 'rack'
    AND s.started >= '2026-12-12 00:00+00' AND s.started < '2026-12-17 00:00+00'
    AND r.row->>'agent' = 'orchestrator' AND r.row->>'title' = 'OpenMath cycle'
    AND r.row->>'parent_id' IS NULL AND r.row->>'fork_session_id' IS NULL
    AND r.row->>'idle_outcome' = 'succeeded'
), cohort AS MATERIALIZED (
  SELECT id, host, day, header FROM candidates WHERE request = (
    SELECT request FROM candidates GROUP BY request ORDER BY count(*) DESC, request LIMIT 1
  )
), usage AS MATERIALIZED (
  SELECT c.id, c.host, c.day, m.output, m.ms FROM cohort c
  CROSS JOIN LATERAL (
    SELECT sum((j#>>'{tokens,output}')::bigint) AS output,
           max((j#>>'{time,completed}')::bigint) - min((j#>>'{time,created}')::bigint) AS ms
    FROM session_source ss
    CROSS JOIN LATERAL (
      SELECT (row->>'data')::jsonb AS j FROM source_row
      WHERE (host, db_path, tbl, pk) = (c.host, ss.db_path, ss.tbl, ss.pk)
        AND NOT deleted AND row->>'type' = 'assistant' LIMIT 1
    ) r
    WHERE ss.session_id = c.id AND ss.tbl = 'session_message'
    HAVING count(*) FILTER (WHERE j->>'finish' = 'stop') = 1
       AND count(*) = count(*) FILTER (WHERE
         j#>>'{model,id}' = 'moonshotai/kimi-k3.1-pro'
         AND j#>>'{model,providerID}' = 'openmathos'
         AND (j#>>'{time,completed}')::bigint >= (j#>>'{time,created}')::bigint
         AND j#>>'{tokens,output}' IS NOT NULL)
       AND sum((j#>>'{tokens,output}')::bigint) = (c.header->>'tokens_output')::bigint
       AND sum((j#>>'{tokens,reasoning}')::bigint) = (c.header->>'tokens_reasoning')::bigint
       AND sum((j#>>'{tokens,input}')::bigint) = (c.header->>'tokens_input')::bigint
       AND sum((j#>>'{tokens,cache,read}')::bigint) = (c.header->>'tokens_cache_read')::bigint
  ) m
), actions AS MATERIALIZED (
  SELECT u.id, (j#>>'{time,completed}')::bigint AS at_ms,
         regexp_match(j#>>'{state,input,command}',
            'speckit-flow advance ([[:xdigit:]]+) ([A-Za-z0-9./_-]+ [A-Za-z0-9._-]+)') AS cmd,
         j#>>'{state,content,0,text}' AS receipt
  FROM usage u JOIN session_source ss ON ss.session_id = u.id AND ss.tbl = 'session_part'
  CROSS JOIN LATERAL (
    SELECT (row->>'data')::jsonb AS j FROM source_row
    WHERE (host, db_path, tbl, pk) = (u.host, ss.db_path, ss.tbl, ss.pk)
      AND NOT deleted AND row->>'type' = 'tool' LIMIT 1
  ) r
  WHERE j->>'name' = 'shell' AND j#>>'{state,status}' = 'completed'
    AND coalesce(j#>>'{state,metadata,exit}', '0') = '0'
    AND j#>>'{state,input,command}' LIKE '%speckit-flow advance %'
), gates AS MATERIALIZED (
  SELECT id, at_ms, cmd[1] AS run, cmd[2] AS step,
         CASE WHEN receipt LIKE '{%' AND pg_input_is_valid(receipt, 'jsonb')
              THEN receipt::jsonb END AS result
  FROM actions
), paths AS (
  SELECT id, run, array_agg(step ORDER BY at_ms) AS steps
  FROM gates
  WHERE result->>'run_id' = run AND result->>'workflow_id' = 'openmath-orchestrator'
  GROUP BY id,run
  HAVING (array_agg(result->>'status' ORDER BY at_ms DESC))[1] = 'completed'
     AND (array_agg(result->>'execution_state' ORDER BY at_ms DESC))[1] = 'completed'
), matched AS (
  SELECT u.id, u.day, u.output, u.ms,
         split_part(p.steps[cardinality(p.steps)], ' ', 2) AS branch
  FROM paths p JOIN usage u USING (id)
  WHERE steps[1:4] = ARRAY['agents none','capacity low_disk','disk-repair none',
                            'lane-loop/0/select-lane none_due']
    AND ((cardinality(steps) = 5 AND steps[5] IN (
      'recover-if-capacity/stalled-assignments/recover waiting',
      'recover-if-capacity/stalled-assignments/recover intervened'))
      OR (cardinality(steps) = 6 AND steps[5] = 'recover-if-capacity/stalled-assignments/recover prepared'
      AND steps[6] IN ('recover-if-capacity/stalled-assignments/dispatch waiting',
                      'recover-if-capacity/stalled-assignments/dispatch intervened')))
)
SELECT day, id, output, ms, branch FROM matched ORDER BY day, id
