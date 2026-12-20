"""NDBI built-up candidate product for the Lab 06 processing package.

Method: Zha, Y., Gao, J. and Ni, S. (2003). Use of normalized difference
built-up index in automatically mapping urban areas from TM imagery.
International Journal of Remote Sensing, 24(3), 583-594.
https://doi.org/10.1080/01431160304987

NDBI = (SWIR1 - NIR) / (SWIR1 + NIR). For Sentinel-2 SWIR1 is B11 (swir16)
and NIR is B08 (nir). Built surfaces and bare soil reflect more in SWIR1 than in
NIR, vegetation does the opposite, so a positive value is only a candidate for
built or bare land, not a confirmed urban class.
"""
import numpy as np
from eo_processing.products import ProductResult, normalized_difference


class NDBI:
    name = "ndbi"
    version = "1.0.0"
    required_bands = ("swir16", "nir")
    output_roles = ("index", "builtup")
    primary_role = "index"
    nominal_range = (-1.0, 1.0)
    default_parameters = {"epsilon": 0.000001, "threshold": 0.0}

    def calculate(self, bands, valid, parameters, pixel_area_m2):
        # Inputs are calibrated reflectance on the common grid. No extra scaling here.
        index = normalized_difference(bands["swir16"], bands["nir"], parameters["epsilon"])
        index[~valid] = np.nan  # cloud, nodata and domain exclusions stay unknown
        observed = np.isfinite(index)
        # 1 = candidate built or bare, 0 = observed but below threshold, NaN = unknown.
        builtup = np.full(index.shape, np.nan, dtype="float32")
        builtup[observed] = (index[observed] > parameters["threshold"]).astype("float32")
        n_obs = int(observed.sum())
        n_built = int(np.count_nonzero(builtup == 1))
        return ProductResult({"index": index, "builtup": builtup}, {
            "candidate_builtup_pixels": n_built,
            "candidate_builtup_area_m2": float(n_built * pixel_area_m2),
            "candidate_builtup_fraction": float(n_built / n_obs) if n_obs else None,
            "observed_area_m2": float(n_obs * pixel_area_m2),
            "mean_ndbi": float(np.nanmean(index)) if n_obs else None,
            "threshold": parameters["threshold"],
        })


PRODUCT = NDBI()
