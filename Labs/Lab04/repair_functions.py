"""Three plausible implementations to investigate and repair. No syntax puzzles."""
import hashlib
import json
import math
import numpy as np
import processing_store as store

def normalize_value(val):
    """Normalize numeric parameters and containers for canonical JSON representation."""
    if isinstance(val, bool):
        return val
    if isinstance(val, (int, float)):
        return float(val)
    if isinstance(val, dict):
        return {k: normalize_value(v) for k, v in sorted(val.items())}
    if isinstance(val, (list, tuple)):
        return [normalize_value(v) for v in val]
    return val

def make_request_spec(science, inputs, environment, runtime):
    """Return (normalized_spec, fingerprint). Read the contract before editing."""
    norm_inputs = {}
    for role in sorted(inputs.keys()):
        inp = inputs[role]
        norm_inputs[role] = {
            'artifact_id': inp.get('artifact_id'),
            'sha256': inp.get('sha256'),
            'raster': normalize_value(inp.get('raster')),
            'lineage': normalize_value(inp.get('lineage')),
        }
    
    norm_science = normalize_value(science)
    norm_science.pop('inputs', None)
    
    spec = {
        'equivalence_policy': environment.get('policy', 'exact_environment_v1'),
        'stage': science['stage'],
        'settings': norm_science,
        'science': norm_science,
        'inputs': norm_inputs,
        'environment': normalize_value(environment),
    }
    fingerprint = store.digest(spec)
    return spec, fingerprint

def validate_pair(red, nir):
    """Raise ValueError if metadata cannot justify a red/NIR calculation."""
    if red['raster']['shape'] != nir['raster']['shape']:
        raise ValueError('Input shapes differ')
    if red['raster']['transform'] != nir['raster']['transform']:
        raise ValueError('Input transforms differ')
    if red['raster']['crs'] != nir['raster']['crs']:
        raise ValueError('Input CRS differ')
    if red['lineage']['item_id'] != nir['lineage']['item_id']:
        raise ValueError('Inputs come from different scenes (item_id mismatch)')
    if red['lineage']['aoi_key'] != nir['lineage']['aoi_key']:
        raise ValueError('Inputs come from different AOIs (aoi_key mismatch)')
    if red['lineage'].get('asset_key') != 'red' or nir['lineage'].get('asset_key') != 'nir':
        raise ValueError('Expected red and nir asset roles in that order')
    for role, entry in (('red', red), ('nir', nir)):
        s = entry['raster'].get('scale')
        o = entry['raster'].get('offset')
        if s is None or o is None or not math.isfinite(s) or not math.isfinite(o) or s <= 0:
            raise ValueError(f'{role} raster must have positive finite scale and finite offset')

def calculate_ndvi(red, nir, red_meta, nir_meta, epsilon):
    """Return float32 NDVI; invalid pixels must be NaN. Inputs are stored DN."""
    r = red.astype('float64') * red_meta['scale'] + red_meta['offset']
    n = nir.astype('float64') * nir_meta['scale'] + nir_meta['offset']
    denom = n + r
    valid = (red != red_meta['nodata']) & (nir != nir_meta['nodata']) & (np.abs(denom) > epsilon)
    result = np.full(red.shape, np.nan, dtype='float32')
    result[valid] = ((n[valid] - r[valid]) / denom[valid]).astype('float32')
    return result
