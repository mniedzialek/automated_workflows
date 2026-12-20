# My scientific product

Name: (add your name here)

Scientific question: How much of a small area in Nowa Huta (Krakow) looks like built or bare land in Sentinel-2, and how stable is that estimate between two clear dates and when the threshold changes?

Product name, method/equation and authoritative source: ndbi, Normalized Difference Built-up Index, NDBI = (SWIR1 - NIR) / (SWIR1 + NIR). Source: Zha, Gao and Ni (2003), International Journal of Remote Sensing 24(3), 583-594, https://doi.org/10.1080/01431160304987. For Sentinel-2 SWIR1 is B11 (swir16) and NIR is B08 (nir). A pixel with NDBI above a threshold (default 0.0) is only a candidate built or bare pixel.

Required bands and why they measure the relevant property: swir16 and nir. Built surfaces and bare soil reflect relatively more in SWIR1 than in NIR, while healthy vegetation reflects much more in NIR, so the sign of the normalized difference separates the two groups. SCL is added by the common preparation for masking.

AOI name(s), exact bbox(es), and reason for selecting them: nowa_huta, [20.06, 50.06, 20.10, 50.09] (west, south, east, north), about 2.9 km by 3.3 km. It is inside tile T34UDA. It mixes dense housing estates, the steelworks area, roads, green areas and fields, so it has both strongly built and strongly vegetated surfaces. It does not overlap the supplied river and east AOIs.

Acquisition IDs and dates; why these dates are appropriate: S2C_T34UDA_20250615T095047_L2A (15 June 2025, tile cloud cover 0.0 percent) and S2C_T34UDA_20250702T094650_L2A (2 July 2025, tile cloud cover 0.0 percent). Both are nearly cloud free, one sensor (S2C), similar sun and viewing geometry, and both are in the growing season. Two dates 17 days apart should show almost no real change in built area, so a large difference would point to a problem or to a confounder.

Preparation choices: calibration is read from the Collection 1 STAC metadata (scale 0.0001, offset -0.1) and applied only in processing. Target grid is 20 m (native SWIR1 grid), nir is area averaged from 10 m. SCL exclusions are the default 0, 1, 2, 3, 7, 8, 9, 10, 11, so clouds, cirrus, shadows and defects are removed but vegetation, not vegetated and water are kept. Snow class 11 is excluded because there is no snow in June and July. No extra domain restriction (water class 6 is kept and normally gives negative NDBI).

Output layers, metric(s), and their units: index (NDBI, unitless, nominal range -1 to 1) and builtup (1 candidate built or bare, 0 observed below threshold, NaN unknown). Metrics: candidate_builtup_pixels, candidate_builtup_area_m2 (400 m2 per pixel), candidate_builtup_fraction of observed pixels, observed_area_m2 and mean_ndbi.

One scientifically meaningful parameter to vary: the builtup threshold, 0.0 against 0.05. It changes the classification but not the measured index or the cloud mask.

What observation or reference could reveal a wrong implementation?: recomputing real pixels from the raw acquired bands with separate code (done in extensions/check_ndbi.py, 12 random valid pixels), tiny arrays with known answers for sign, equal bands and invalid pixels, and the expected spatial behaviour that the park and fields have clearly negative values while housing and steelworks roofs are higher.

Main limitation or confounding factor: NDBI does not separate built land from bare soil, harvested or dry fields and sparse vegetation, so the candidate area is an upper bound for built surfaces. Mixed 20 m pixels, roof materials and seasonal vegetation also change the result. The count of candidate pixels at threshold 0.0 is also sensitive because many pixels sit close to zero.
