Lab 08 Automated InSAR in Katowice submission

Route and pair:
- Backend: SNAP (config/insar/december_snap.json)
- Reference date: 2019-12-08
- Secondary date: 2019-12-20
- Track and bursts: ascending track 175, IW2, VV, SNAP bursts 6 and 7 (175_374034_IW2 and 175_374035_IW2)
- Units: line of sight (LOS) displacement in mm, positive means motion toward the radar
- Maps and transect figures: work/katowice/report_december/index.html (maps.png, transect.png, transect.csv) for minimum coherence 0.35, and work/katowice/report_december_qc055/index.html (maps.png, transect.png, transect.csv) for minimum coherence 0.55

SQLite query results (work/katowice/catalogue.sqlite):

Query 1 (thresholds and processing attempts):
- attempt_id: attempt-5c3a3480d9c14d95bc1a087bb5249ed2, backend: snap, reference_day: 2019-12-08, secondary_day: 2019-12-20, assessment_id: 1, minimum_coherence: 0.35, usable_pixels: 198608, outcome: rejected
- attempt_id: attempt-5c3a3480d9c14d95bc1a087bb5249ed2, backend: snap, reference_day: 2019-12-08, secondary_day: 2019-12-20, assessment_id: 2, minimum_coherence: 0.55, usable_pixels: 130781, outcome: rejected

Query 2 (stage timings for attempt-5c3a3480d9c14d95bc1a087bb5249ed2):
- split_orbit (2019-12-08): ran, 30.067 s
- split_orbit (2019-12-20): ran, 22.071 s
- wrapped: ran, 2306.959 s
- filter_subset: ran, 39.729 s
- snaphu: ran, 409.003 s
- import_and_terrain_correction: ran, 61.225 s

Query 4 (operations audit):
- run: 2026-12-20T15:29:57Z, state complete, attempt-5c3a3480d9c14d95bc1a087bb5249ed2
- assess: 2026-12-20T16:18:36Z, minimum_coherence 0.35, attempt-5c3a3480d9c14d95bc1a087bb5249ed2
- assess: 2026-12-20T16:18:44Z, minimum_coherence 0.55, attempt-5c3a3480d9c14d95bc1a087bb5249ed2

Explanation:

Raising the QC minimum coherence threshold from 0.35 to 0.55 reduced the number of usable pixels inside the AOI and reference unwrapping component from 198608 (valid fraction 0.0448, with 29183 reference pixels) to 130781 (valid fraction 0.0295, with 17962 reference pixels), which is about 34 percent fewer usable pixels. In SQLite Query 1 and Query 4, both assessments point to the exact same processing attempt ID (attempt-5c3a3480d9c14d95bc1a087bb5249ed2) and started zero new processing attempts, because changing the QC threshold only re-evaluates the already computed rasters. Both assessments were marked rejected because the valid fraction remained below the 0.15 policy minimum after filtering to pixels that both exceed the coherence threshold and belong to the same SNAPHU unwrapping component (component 13) as the reference box. This also explains the gaps in the transect profile: low-coherence vegetated areas around Katowice break the unwrapped phase into separate components, so pixels along the transect that do not connect back to component 13 are masked out rather than assigned an unreliable offset. Cropping the subset and AOI to the area of a single subsidence anomaly with a nearby coherent reference patch would fix this, because it removes the surrounding low-coherence barriers so the anomaly and transect stay inside one connected unwrapping component and the valid fraction rises above the QC threshold. If I instead changed snap.coh_range in the configuration and prepared a new batch, the interferometric product itself would change, so the runner would generate a new request fingerprint and run a new processing attempt instead of reusing attempt-5c3a3480d9c14d95bc1a087bb5249ed2. If I ran the second pair (2019-12-20 to 2020-01-01) in the same workspace, the SNAP runner could reuse the cached split_orbit intermediate for 2019-12-20 (shown in Query 2), while the new 2020-01-01 split_orbit and all pair-dependent stages from wrapped through terrain correction would have to run fresh.
