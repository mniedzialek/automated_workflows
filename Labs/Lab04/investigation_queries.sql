-- Write and retain your diagnostic queries here. Use the notebook questions.
-- Enable enforcement when opening your own SQLite session:
PRAGMA foreign_keys = ON;

-- Q1. List requests with their number of attempts, grouped by outcome.
SELECT r.request_id, r.stage, a.status, COUNT(a.attempt_id) AS attempt_count
FROM processing_requests r
LEFT JOIN processing_attempts a ON a.request_id = r.request_id
GROUP BY r.request_id, r.stage, a.status
ORDER BY r.request_id, a.status;

-- Q2. Starting from an NDVI artifact ID, find its successful producing attempt,
-- normalized request, each input role, original Lab 3 subset, scene, band and AOI.
SELECT o.artifact_id AS output_artifact_id, a.attempt_id AS producing_attempt_id,
       r.request_id, r.stage,
       i.role AS input_role, pa.artifact_id AS input_artifact_id,
       pa.source_artifact_id,
       json_extract(pa.lineage_json, '$.collection') AS collection,
       json_extract(pa.lineage_json, '$.item_id') AS item_id,
       json_extract(pa.lineage_json, '$.asset_key') AS band,
       json_extract(pa.lineage_json, '$.aoi_key') AS aoi_key
FROM processing_outputs o
JOIN processing_attempts a ON a.attempt_id = o.attempt_id
JOIN processing_requests r ON r.request_id = a.request_id
JOIN processing_inputs i ON i.request_id = r.request_id
JOIN processing_artifacts pa ON pa.artifact_id = i.artifact_id
WHERE o.role = 'ndvi' AND a.status = 'succeeded'
ORDER BY o.artifact_id, i.role;

-- Q3. Find failed/interrupted attempts with stage and error; retain recovery rows.
SELECT a.attempt_id, a.request_id, a.status, a.stage, a.started_at, a.finished_at,
       a.error_code, a.error_message, a.reused_from_attempt_id
FROM processing_attempts a
WHERE a.status IN ('failed', 'interrupted')
ORDER BY a.started_at;

-- Q4. Find succeeded attempts whose returned artifact has no available location.
-- Explain why SQL alone cannot prove current filesystem availability.
SELECT a.attempt_id, o.role, o.artifact_id, l.location_id, l.local_path, l.status AS location_status, l.checked_at
FROM processing_attempts a
JOIN processing_outputs o ON o.attempt_id = a.attempt_id
LEFT JOIN processing_artifact_locations l ON l.artifact_id = o.artifact_id AND l.status = 'available'
WHERE a.status = 'succeeded' AND l.location_id IS NULL;

-- Q5. Find running attempts and inspect temp/final path, receipt and output links.
SELECT a.attempt_id, a.request_id, a.status, a.stage, a.started_at,
       a.temp_path, a.final_path, a.receipt_json, o.role AS output_role, o.artifact_id AS output_artifact_id
FROM processing_attempts a
LEFT JOIN processing_outputs o ON o.attempt_id = a.attempt_id
WHERE a.status = 'running'
ORDER BY a.started_at;

-- Q6. Compare original calibration metadata with the reviewed configuration.
SELECT r.request_id, i.role,
       json_extract(pa.raster_json, '$.scale') AS original_scale,
       json_extract(pa.raster_json, '$.offset') AS original_offset,
       json_extract(r.normalized_json, '$.science.scaling') AS scaling_policy,
       json_extract(r.normalized_json, '$.science.calibration.' || i.role || '.scale') AS reviewed_scale,
       json_extract(r.normalized_json, '$.science.calibration.' || i.role || '.offset') AS reviewed_offset,
       json_extract(r.normalized_json, '$.science.calibration.' || i.role || '.evidence') AS reviewed_evidence
FROM processing_requests r
JOIN processing_inputs i ON i.request_id = r.request_id
JOIN processing_artifacts pa ON pa.artifact_id = i.artifact_id
ORDER BY r.request_id, i.role;
