-- Keep the question, parameters, expected columns, empty-result interpretation and next check.

-- 1. Which expected members have never reached an application attempt?
-- Parameters: :batch_id
-- Expected columns: member_id, planned_request_id, request_id
-- Empty-result interpretation: Every expected member in the batch has at least one recorded processing attempt.
-- Next check: Inspect the latest batch_observations for each member to see whether missing attempts are ready, blocked, or failed validation.
SELECT m.member_id, m.planned_request_id, m.request_id
FROM batch_members m
LEFT JOIN processing_attempts a ON a.request_id = m.planned_request_id
WHERE m.batch_id = :batch_id
  AND a.attempt_id IS NULL
ORDER BY m.member_id;

-- 2. Which request failed or stopped and later produced a verified result?
-- Parameters: :batch_id
-- Expected columns: request_id, failed_attempt_id, failed_status, producing_attempt_id, artifact_id
-- Empty-result interpretation: No member in this batch has both an earlier failed or interrupted attempt and a later succeeded producing attempt.
-- Next check: Verify the latest batch_observations for the producing attempt to confirm the output still passes byte, grid, and provenance checks.
SELECT m.planned_request_id AS request_id,
       bad.attempt_id AS failed_attempt_id,
       bad.status AS failed_status,
       good.attempt_id AS producing_attempt_id,
       o.artifact_id
FROM batch_members m
JOIN processing_attempts bad
  ON bad.request_id = m.planned_request_id
 AND bad.status IN ('failed', 'interrupted')
JOIN processing_attempts good
  ON good.request_id = m.planned_request_id
 AND good.status = 'succeeded'
 AND (good.started_at > bad.started_at OR (good.started_at = bad.started_at AND good.attempt_id > bad.attempt_id))
JOIN processing_outputs o
  ON o.attempt_id = good.attempt_id AND o.role = 'ndvi'
WHERE m.batch_id = :batch_id
ORDER BY m.planned_request_id, bad.started_at, good.started_at;

-- 3. Which succeeded products have no location recorded as available?
-- Parameters: :batch_id
-- Expected columns: attempt_id, request_id, artifact_id
-- Empty-result interpretation: Every succeeded product in this batch has at least one location currently recorded as available in the catalogue.
-- Explanation: This only reflects the last recorded location check in processing_artifact_locations; it does not establish present filesystem state because files can be moved or corrupted after checked_at.
-- Next check: Run a fresh plan or inspect the filesystem paths directly to update checked_at and status.
SELECT a.attempt_id, a.request_id, o.artifact_id
FROM batch_members m
JOIN processing_attempts a ON a.request_id = m.planned_request_id AND a.status = 'succeeded'
JOIN processing_outputs o ON o.attempt_id = a.attempt_id
WHERE m.batch_id = :batch_id
  AND NOT EXISTS (
      SELECT 1
      FROM processing_artifact_locations l
      WHERE l.artifact_id = o.artifact_id
        AND l.status = 'available'
  )
ORDER BY a.started_at, o.artifact_id;

-- 4. Which members rely on old observations?
-- Parameters: :batch_id, :before (UTC ISO-8601 cutoff timestamp)
-- Expected columns: member_id, observation_id, state, observed_at
-- Empty-result interpretation: All observed members in this batch have their latest observation at or after :before (unobserved members have no rows here).
-- Explanation of timestamps: observed_at is when the coordinator recorded the member's state, which is distinct from processing_artifact_locations.checked_at (when a file path was checked) and report generated_at (when a report was exported).
-- Next check: Run plan or refresh observations if the latest observed_at is older than the required freshness threshold.
SELECT m.member_id, o.observation_id, o.state, o.observed_at
FROM batch_members m
JOIN batch_observations o
  ON o.batch_id = m.batch_id AND o.member_id = m.member_id
WHERE m.batch_id = :batch_id
  AND o.observation_id = (
      SELECT MAX(x.observation_id)
      FROM batch_observations x
      WHERE x.batch_id = m.batch_id AND x.member_id = m.member_id
  )
  AND o.observed_at < :before
ORDER BY m.member_id;

-- 5. Case A diagnosis: which input of which member is not available?
-- Parameters: none. Expected columns: role, status, local_path, checked_at.
-- Empty result: every registered input location is available.
-- Next check: restore the file and run the coordinator again, the member must leave the blocked state.
SELECT json_extract(a.lineage_json,'$.asset_key') AS role, l.status, l.local_path, l.checked_at
FROM processing_artifacts a JOIN processing_artifact_locations l USING(artifact_id)
WHERE a.source_artifact_id IS NOT NULL AND l.status <> 'available';

-- 6. Case B diagnosis: which attempt is still marked running and has no published output?
-- Parameters: none. Expected columns: attempt_id, request_id, stage, temp_path.
-- Empty result: no execution is unresolved.
-- Next check: check the temporary and final files and that the child process ended, then reconcile with --confirm-stopped.
SELECT a.attempt_id, a.request_id, a.stage, a.temp_path
FROM processing_attempts a
WHERE a.status = 'running'
  AND NOT EXISTS (SELECT 1 FROM processing_outputs o WHERE o.attempt_id = a.attempt_id);
