# Lab 06 investigation

Name and package version: (add your name here), eo_processing version 1.0.0 (Processing Version 1, check-core says identical to the class release).

## Common exercise

Expected requests, first-run attempts, second-run attempts: 6 expected requests, the first run created 6 attempts (all succeeded), the second run created 0. I predicted 0 new attempts because every request already had a verified output, and the JSON output of the second run showed an empty launched_attempts list. The catalogue showed 6 attempts for the 6 requests.

Why six requests are not six acquisition dates: the six requests are 3 dates (4, 5 and 10 June 2025) times 2 AOIs (river and east). Two AOIs from the same scene share the same satellite pass, so they are not independent in time.

Module trace (MNDWI): products.py declares MNDWI with input bands green and swir16, parameters epsilon and threshold (default 0.0), outputs index and water, and calculates (green - swir16) / (green + swir16) with normalized_difference. runner.py calls product.calculate with the prepared bands, the valid mask, the parameters and the pixel area, then writes the arrays. planning.py decides the scene, inputs and settings, preparation.py handles raw values, clouds and grids, runner.py creates attempts and verifies and reuses outputs, database.py records history and locations, and qc.py decides if coverage is sufficient.

How a third input band enters the processing interface: I would add the third role to required_bands in the product declaration (for example swir22 or red), list the same band in the acquisition config so it is downloaded and registered, and use bands["role"] inside calculate. The runner already loads, calibrates, masks and aligns every declared band, writes the outputs and runs QC, and the request identity already contains the declared bands, so I would not change the runner.

Cloudy/clear river comparison: raw coverage, usable coverage, candidate water area: 4 June (cloudy) raw coverage 1.000, usable coverage 0.476, candidate water area 130000 m2 (325 pixels) over 2.27 km2 observed. 5 June (clear) raw coverage 1.000, usable coverage 0.994, candidate water area 231200 m2 (578 pixels) over 4.74 km2 observed. The difference in area is not evidence of a real change because on 4 June about half of the AOI was removed by the cloud mask (about 49 percent thin cirrus, class 10), so the observed area is only half as big. To compare fairly I would use only the pixels that are valid on both dates, and also compare the water fraction of the common area, and ideally use a validated threshold and the same time of year and water level.

What disabling cloud screening changed, and what this means scientifically: with nodata_only the 4 June river request has usable coverage 1.000 and candidate water area 233600 m2 (584 pixels) instead of 130000 m2, so the area nearly doubled and became close to the clear date. This looks better but it is wrong to trust it, because finite values only mean that the sensor returned numbers. Cirrus and cloud pixels also have finite MNDWI and some are counted as water. The QC outcome for this request was review, not accepted. A high fraction of finite values does not mean the pixels are scientifically useful.

Effect of changing the MNDWI threshold; request identity evidence: with threshold 0.15 the 5 June river area dropped from 231200 m2 (578 pixels) to 181600 m2 (454 pixels), about 21 percent less. The new configuration produced a new request (ending c3c93e for threshold 0.0, 33f72d for 0.15) and a new attempt because threshold is a scientific parameter in the request fingerprint. I would choose or validate a threshold by comparing the classification with an independent reference such as a manually digitized water mask or high resolution image, and pick the value with the best agreement (for example by F1 score) for the season and water type I care about. A new manifest was written, the old one was not edited.

QC policy change: assessment IDs before/after, and processing-attempt count: with minimum valid fraction 0.5 the assessments were 1 to 6 (2 rejected for 4 June, 4 accepted for the clear dates), assessment 7 was the nodata_only request (review). With 0.995 the new assessments were 8 to 13 and all six original attempts were rejected, because even the clear dates have 0.9905 to 0.994 usable coverage. The number of processing attempts stayed at 8 before and after, so assess appended only assessments. The old attempts stay succeeded because they describe what happened during execution, while the QC outcome is a later scientific judgment about use. Changing a minimum QC threshold can use the existing measured results, but a different cloud mask policy changes which pixels are measured, so it needs a different scientific request and a new calculation.

One useful SQL query and what its actual output tells me: the query for attempts that succeeded but were rejected by the latest QC returned 6 rows at 0.995 (valid fractions 0.476, 0.485, 0.994, 0.9916, 0.9920, 0.9905). It tells me that 0.995 is too strict for these small AOIs and that execution success and scientific acceptance are separate. The query for named outputs returned 24 rows for 8 attempts, each attempt having index, valid_mask and water. The query for assessments of one attempt (scientific_qc_assessments ordered by attempt_id) showed for attempt 11e571 two assessments, 1 rejected at minimum 0.5 and 8 rejected at 0.995, and for attempt 3e70a2 assessment 5 accepted at 0.5 and assessment 12 rejected at 0.995, so the earlier conclusion is not overwritten.

## My scientific product

Question and link to the science plan: how much of the Nowa Huta AOI looks like built or bare land on two clear dates and how stable it is when the threshold changes, see submission/science_plan.md.

Exact commands for acquisition/registration, planning, processing, assessment and report:

- python -m eo_processing search --bbox 20.06 50.06 20.10 50.09 --interval 2025-03-01T00:00:00Z/2025-07-15T23:59:59Z --max-items 40 --out work/search_nh.json
- python -m eo_processing acquire --config config/personal_acquisition.json --destination work/personal/inputs
- python -m eo_processing init --database work/personal/catalogue.sqlite
- python -m eo_processing register --database work/personal/catalogue.sqlite --bundle work/personal/inputs
- python -m eo_processing plan --config config/personal_batch.json --out work/personal/batch.json
- python -m eo_processing run --manifest work/personal/batch.json
- python -m eo_processing assess --manifest work/personal/batch.json --minimum-valid-fraction 0.5
- python -m eo_processing report --manifest work/personal/batch.json --out work/personal/report
- python -m eo_processing plan --config config/ndbi_threshold005.json --out work/personal/threshold005_batch.json
- python -m eo_processing run --manifest work/personal/threshold005_batch.json
- python -m eo_processing report --manifest work/personal/threshold005_batch.json --out work/personal/threshold005_report

Input bundle: manifest path, source item IDs, band list, checksums and where the retained subset files can be accessed: work/personal/inputs/manifest.json, complete is true, about 12.8 MB of range responses. Items S2C_T34UDA_20250615T095047_L2A and S2C_T34UDA_20250702T094650_L2A from collection sentinel-2-c1-l2a (Earth Search v1), bands nir (B08), swir16 (B11) and scl, AOI nowa_huta. For example the 15 June nir subset has sha256 e0e18472b4e41b3c368f2dbc1554412c44bc5aac1fdbbfa4d446936c53c9e063 (158999 bytes). All checksums are in the manifest. The small subset files are kept in work/personal/inputs and nothing was replaced by another scene.

Extension path/version, configuration paths and frozen manifests: extensions/ndbi_product.py (product ndbi, version 1.0.0), config/personal_acquisition.json, config/personal_batch.json, config/ndbi_threshold005.json, frozen manifests work/personal/batch.json, work/personal/batch_repro.json (same configuration planned again) and work/personal/threshold005_batch.json.

Repeat/reuse evidence and changed-request evidence: running the same manifest again launched 0 attempts (launched_attempts empty). Planning the same configuration again into batch_repro.json gave identical request IDs for both members, so a fresh terminal reproduces the request. Changing the threshold from 0.0 to 0.05 gave a new request (ending 2f2acdde) and one new attempt, so the catalogue has 3 requests and 3 attempts, and SQL shows 2 requests for the 15 June scene.

Independent check, expected result, measured result and interpretation: extensions/check_ndbi.py. Tiny arrays check sign (0.30 and 0.10 give +0.5 and -0.5), equal bands give 0 which is not above threshold 0.0, NaN and masked pixels stay NaN, zero denominator gives NaN, input arrays are not modified. For 12 random valid pixels of the 15 June output it recomputes NDBI from the raw acquired bands with rasterio and numpy (average of the native pixels inside each 20 m cell, scale 0.0001 and offset -0.1). The largest absolute difference to the saved index.tif was 3.9e-08. A wrong band order or a missing offset would give differences of order 0.1, so the check could have failed. It does not prove the threshold or the method are scientifically right.

Scientific finding, usable coverage and a suspected false detection or limitation: usable coverage was 0.972 on 15 June and 0.975 on 2 July. Candidate built or bare fraction at threshold 0.0 was 0.162 (1.50 km2) on 15 June and 0.232 (2.16 km2) on 2 July, mean NDBI -0.187 and -0.142. Real built area cannot grow by 7 percentage points in 17 days, so the rise is probably harvested or drying fields and bare soil in the field part of the AOI, which are false detections of built land (this is suspected from the SCL classes and season, I did not check it against a reference image). At threshold 0.05 on 15 June the candidate fraction halves to 0.080 (0.75 km2), so the result depends strongly on the threshold because many pixels have NDBI close to zero.

Core verification result: python -m eo_processing check-core says identical_to_class_release true with no changed files. The 13 supplied tests pass with pytest.

Assistance used and how I verified it: I used an AI assistant to draft the NDBI extension, the check script, the configurations and the first version of these notes. I checked the equation and sources myself against the NDBI paper, ran the tiny array tests, compared the output with independent arithmetic on real pixels, ran the supplied tests and check-core, and checked every number in this report against the catalogue and receipts. One correction: my first SQL used a wrong JSON path for the threshold and returned NULL, I found it from the output and changed it to read the threshold from the receipt metrics.

## Optional debugging clinic

Why the file existed even though the real attempt failed: the runner had already written, closed and validated the temporary GeoTIFF, and only the final flush before publication failed with OSError Errno 9. So a .tif on disk only shows that bytes were written, the attempt was still failed and the product was not published or recorded. Changing the MNDWI equation would not help.

My file mode correction, and why it preserves existing bytes: I changed "rb" to "rb+" in publication.py. r means open an existing file, b means binary, + adds write access. Windows needs a writable handle for fsync. The mode r+b does not truncate and does not create the file, so the bytes stay. A mode starting with w would truncate the file to zero bytes, so the flush might stop raising an error but the product would be destroyed.

Verification result, and why the main core still matches the release: reproduce.py first failed with Bad file descriptor, after the change it completed with all 77910 bytes preserved, and check_fix.py printed PASS for two flushes. check-core still reports identical_to_class_release true because only exercises/file_flush/publication.py was edited.

Why the original runner correction needed new manifests while this exercise does not: the runner is part of the processing code hash that is inside every request fingerprint, so a changed runner means a different scientific request and the old manifest and failed attempts must stay as history. This exercise file is not part of that hash and not part of the shared core, so no new manifest is needed. Linux testing missed the bug because Linux allows fsync on a read only handle, and the supplied check now enforces the Windows rule everywhere.
