"""Independent checks for extensions/ndbi_product.py.

1. Tiny arrays: sign, strict threshold boundary, invalid pixels stay NaN, zero denominator,
   input arrays are not modified, an empty selection returns None metrics.
2. Real pixels: recompute NDBI for random valid 20 m cells straight from the raw acquired
   bands with rasterio and plain numpy (separate code path, no eo_processing helpers) and
   compare with the saved index.tif.

Run from the Lab06 directory:
    python extensions/check_ndbi.py                      (tiny arrays only)
    python extensions/check_ndbi.py <attempt_dir> <item_id> <aoi_name>
"""
import sys
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from ndbi_product import PRODUCT  # noqa: E402


def tiny_checks():
    swir = np.array([[0.30, 0.10, 0.20, np.nan]])
    nir = np.array([[0.10, 0.30, 0.20, 0.20]])
    valid = np.array([[True, True, True, True]])
    swir_copy, nir_copy = swir.copy(), nir.copy()
    res = PRODUCT.calculate({"swir16": swir, "nir": nir}, valid, {"epsilon": 1e-6, "threshold": 0.0}, 400.0)
    index = res.layers["index"]
    # (0.30-0.10)/(0.30+0.10)=0.5 and the opposite sign for the swapped pair
    assert np.isclose(index[0, 0], 0.5) and np.isclose(index[0, 1], -0.5), index
    # equal bands give exactly 0, which is NOT above the threshold 0.0 (strict >)
    assert index[0, 2] == 0 and res.layers["builtup"][0, 2] == 0
    # NaN input stays unknown in both outputs
    assert np.isnan(index[0, 3]) and np.isnan(res.layers["builtup"][0, 3])
    assert res.metrics["candidate_builtup_pixels"] == 1 and res.metrics["candidate_builtup_area_m2"] == 400.0
    assert np.array_equal(swir, swir_copy, equal_nan=True) and np.array_equal(nir, nir_copy)
    # invalid mask forces NaN even for a finite index
    masked = PRODUCT.calculate({"swir16": swir, "nir": nir}, np.array([[False, True, True, True]]),
                               {"epsilon": 1e-6, "threshold": 0.0}, 400.0)
    assert np.isnan(masked.layers["index"][0, 0]) and np.isnan(masked.layers["builtup"][0, 0])
    # zero denominator gives unknown, not inf
    zero = PRODUCT.calculate({"swir16": np.zeros((1, 1)), "nir": np.zeros((1, 1))}, np.ones((1, 1), bool),
                             {"epsilon": 1e-6, "threshold": 0.0}, 400.0)
    assert np.isnan(zero.layers["index"][0, 0])
    assert zero.metrics["candidate_builtup_fraction"] is None and zero.metrics["mean_ndbi"] is None
    print("tiny array checks passed")


def real_pixel_check(attempt_dir, item_id, aoi, samples=12):
    import rasterio
    bundle = Path(__file__).resolve().parents[1] / "work/personal/inputs"
    with rasterio.open(Path(attempt_dir) / "index.tif") as out, \
            rasterio.open(Path(attempt_dir) / "valid_mask.tif") as vm, \
            rasterio.open(bundle / f"{item_id}-{aoi}-swir16.tif") as sw, \
            rasterio.open(bundle / f"{item_id}-{aoi}-nir.tif") as ni:
        index = out.read(1)
        mask = vm.read(1)
        rng = np.random.default_rng(6)
        rows, cols = np.where(np.isfinite(index) & (mask > 0))
        pick = rng.choice(len(rows), size=samples, replace=False)
        worst = 0.0
        for k in pick:
            r, c = int(rows[k]), int(cols[k])
            x0, y0 = out.transform * (c, r)          # upper left corner of the 20 m cell
            x1, y1 = out.transform * (c + 1, r + 1)  # lower right corner

            def mean_reflectance(src):
                # average every native pixel whose centre lies inside the output cell
                win = rasterio.windows.from_bounds(x0, y1, x1, y0, src.transform)
                win = win.round_offsets().round_lengths()
                dn = src.read(1, window=win).astype("float64")
                return float((dn * src.scales[0] + src.offsets[0]).mean())

            s, n = mean_reflectance(sw), mean_reflectance(ni)
            expected = (s - n) / (s + n)
            diff = abs(expected - float(index[r, c]))
            worst = max(worst, diff)
            print(f"row {r:3d} col {c:3d} swir {s:.4f} nir {n:.4f} expected {expected:+.5f} saved {index[r, c]:+.5f}")
        print("largest absolute difference:", worst)
        assert worst < 2e-3, "saved index disagrees with independent arithmetic"
        print("real pixel check passed")


if __name__ == "__main__":
    tiny_checks()
    if len(sys.argv) == 4:
        real_pixel_check(*sys.argv[1:4])
