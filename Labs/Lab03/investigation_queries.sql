-- Write your own diagnostic SQL for the five new tables.
-- One worked example follows. Add your case queries below it.
SELECT r.run_id,r.command,a.item_id,a.asset_key,s.aoi_key,d.status,d.stage,
       d.network_bytes,d.http_status,d.error_code,d.error_message
FROM download_attempts d JOIN runs r ON r.run_id=d.run_id
JOIN subset_requests s ON s.subset_id=d.subset_id
JOIN assets a ON a.asset_id=s.asset_id
ORDER BY d.started_at,d.attempt_id;

-- Case A: show failed band, partial success and the later recovery history.
SELECT d.attempt_id, r.run_id, r.command, r.status AS run_status,
       a.asset_key, d.status AS attempt_status, d.stage, d.network_bytes,
       d.http_status, d.error_code, d.error_message, d.artifact_id, d.started_at
FROM download_attempts d
JOIN runs r ON r.run_id = d.run_id
JOIN subset_requests s ON s.subset_id = d.subset_id
JOIN assets a ON a.asset_id = s.asset_id
ORDER BY d.started_at, d.attempt_id;

-- Case B: show successful historical acquisition but current missing/corrupt location.
SELECT a.asset_key, d.attempt_id, d.status AS attempt_status, d.stage,
       f.artifact_id, f.sha256, f.size_bytes,
       l.local_path, l.status AS location_status, l.checked_at
FROM subset_requests s
JOIN assets a ON a.asset_id = s.asset_id
LEFT JOIN artifacts f ON f.artifact_id = s.latest_artifact_id
LEFT JOIN artifact_locations l ON l.artifact_id = f.artifact_id
LEFT JOIN download_attempts d ON d.subset_id = s.subset_id AND d.status = 'succeeded'
ORDER BY a.asset_key, d.started_at;

-- AOI identity: show one source band with separate requests for two AOIs.
SELECT a.item_id, a.asset_key, s.subset_id, s.aoi_key, s.recipe_version,
       s.status AS request_status, s.latest_artifact_id,
       f.sha256 AS artifact_hash, f.size_bytes, l.local_path
FROM subset_requests s
JOIN assets a ON a.asset_id = s.asset_id
LEFT JOIN artifacts f ON f.artifact_id = s.latest_artifact_id
LEFT JOIN artifact_locations l ON l.artifact_id = f.artifact_id
ORDER BY a.asset_key, s.updated_at;
