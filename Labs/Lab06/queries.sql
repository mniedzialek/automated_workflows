-- Run each statement separately in your SQLite GUI. These are current-catalogue
-- investigations; comments are part of the evidence you should retain.

-- Execution succeeded but the latest scientific assessment rejected its use.
SELECT a.attempt_id, a.status AS execution_status, q.outcome,
       q.assessed_at, q.reason,
       json_extract(q.metrics_json,'$.valid_fraction') AS valid_fraction
FROM processing_attempts AS a
JOIN latest_scientific_qc AS q USING(attempt_id)
WHERE a.status='succeeded' AND q.outcome='rejected'
ORDER BY q.assessment_id;

-- Named outputs from each producing attempt; no column per optical index.
SELECT a.request_id, a.attempt_id,
       json_extract(r.normalized_json,'$.product.name') AS product,
       o.role, o.artifact_id
FROM processing_attempts AS a
JOIN processing_requests AS r USING(request_id)
JOIN processing_outputs AS o USING(attempt_id)
ORDER BY a.started_at, o.role;

-- Earlier and later scientific conclusions remain available.
SELECT attempt_id, assessment_id, assessed_at, policy_version, outcome,
       json_extract(policy_json,'$.minimum_valid_fraction') AS minimum_valid_fraction,
       json_extract(metrics_json,'$.valid_fraction') AS observed_valid_fraction
FROM scientific_qc_assessments
ORDER BY attempt_id, assessment_id;

-- Current stored location checks. Compare checked_at with the time you need.
-- Running the Version 1 coordinator refreshes the locations it inspects.
SELECT artifact_id, local_path, status, checked_at
FROM processing_artifact_locations
WHERE status<>'available'
ORDER BY checked_at DESC;

-- Expected work with no execution attempt, including unattached planned requests.
SELECT m.batch_id, m.member_id, m.planned_request_id
FROM batch_members AS m
WHERE NOT EXISTS (
 SELECT 1 FROM processing_attempts AS a WHERE a.request_id=m.planned_request_id
)
ORDER BY m.batch_id,m.member_id;

-- Unresolved executions: timestamps alone do not establish whether a process ended.
SELECT attempt_id, request_id, stage, started_at, log_path
FROM processing_attempts
WHERE status='running';

-- MNDWI area is explicitly restricted to observed pixels.
SELECT attempt_id,
       json_extract(receipt_json,'$.metrics.product_metrics.candidate_water_area_m2') AS candidate_water_area_m2,
       json_extract(receipt_json,'$.metrics.product_metrics.observed_area_m2') AS observed_area_m2,
       json_extract(receipt_json,'$.metrics.valid_fraction') AS valid_fraction
FROM processing_attempts
WHERE status='succeeded' AND json_extract(receipt_json,'$.contract')='optical-product-v1';

-- Add your own question, SQL and interpretation below.

-- ---------------------------------------------------------------------------
-- My own investigations (personal catalogue: work/personal/catalogue.sqlite,
-- NDBI product, Nowa Huta AOI). Run each statement separately.
-- ---------------------------------------------------------------------------

-- Q1. How do the two dates and the threshold variant compare for my NDBI product?
-- Parameters: none. Expected columns: attempt_id, item_id, threshold, valid_fraction,
-- builtup_fraction, builtup_area_m2, mean_ndbi.
-- Empty result: no succeeded NDBI attempt exists yet, so run the batch first.
-- Next check: compare rows with the same item_id and a different threshold, they must share valid_fraction.
SELECT a.attempt_id,
       json_extract(r.normalized_json,'$.inputs.nir.lineage.item_id') AS item_id,
       json_extract(a.receipt_json,'$.metrics.product_metrics.threshold') AS threshold,
       json_extract(a.receipt_json,'$.metrics.valid_fraction') AS valid_fraction,
       json_extract(a.receipt_json,'$.metrics.product_metrics.candidate_builtup_fraction') AS builtup_fraction,
       json_extract(a.receipt_json,'$.metrics.product_metrics.candidate_builtup_area_m2') AS builtup_area_m2,
       json_extract(a.receipt_json,'$.metrics.product_metrics.mean_ndbi') AS mean_ndbi
FROM processing_attempts AS a
JOIN processing_requests AS r USING(request_id)
WHERE a.status='succeeded' AND json_extract(r.normalized_json,'$.product.name')='ndbi'
ORDER BY item_id, threshold;

-- Q2. Which scientific requests exist for the same scene, and did a changed parameter create a new request?
-- Parameters: none. Expected columns: item_id, requests, attempts.
-- Empty result: nothing was planned. A scene with requests = 2 and attempts = 2 means the threshold change made a new request.
-- Next check: look at the product parameters of both requests, only a scientific setting should split them.
SELECT json_extract(r.normalized_json,'$.inputs.nir.lineage.item_id') AS item_id,
       COUNT(DISTINCT r.request_id) AS requests,
       COUNT(a.attempt_id) AS attempts
FROM processing_requests AS r
LEFT JOIN processing_attempts AS a USING(request_id)
GROUP BY item_id;

-- Q3. Which attempts did a stricter QC policy reject although execution succeeded? (demo catalogue)
-- Parameters: :minimum (policy value, for example 0.995). Expected columns: attempt_id, valid_fraction, outcome.
-- Empty result: every attempt meets the stricter coverage rule.
-- Next check: decide if the rejected scenes are really unusable or if the policy is too strict for the AOI size.
SELECT q.attempt_id,
       json_extract(q.metrics_json,'$.valid_fraction') AS valid_fraction,
       q.outcome
FROM scientific_qc_assessments AS q
WHERE json_extract(q.policy_json,'$.minimum_valid_fraction') = :minimum
ORDER BY valid_fraction;
