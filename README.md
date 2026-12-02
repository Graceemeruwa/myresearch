# myresearch

Earth Engine and analysis code for the thesis *Web-Based Integration of
Artificial Intelligence and Remote Sensing for Monitoring Carbon Sequestration
and Forest Cover Change in Western Nigeria*.

Cloud project: `myphdresearch`. Earth Engine Contributor Tier.

## Layout

```
gee/     Earth Engine Code Editor scripts, run in numbered order
```

## Scripts

| Script | What it does | Status |
|---|---|---|
| `gee/00_gedi_setup.js` | Reserve boundaries from WDPA, GEDI L4A availability, algorithm setting group comparison, footprint table export | run, results recorded |
| `gee/01_composites.js` | Six epoch composites 2000 to 2026 from Landsat and Sentinel-2, with per-pixel observation counts | written, not yet run |

## Mirroring to the Earth Engine Code Editor

Earth Engine repositories are git repositories on `earthengine.googlesource.com`.
Set the remote up once, after generating a password at
<https://earthengine.googlesource.com/new-password>:

```bash
git remote add gee https://earthengine.googlesource.com/users/<GEE_USER>/<GEE_REPO>
```

Then after each change here:

```bash
git pull origin main
git push gee main
```

The scripts appear in the Code Editor under that repository in the Scripts
panel.

## Settled parameters

These are fixed and the scripts assume them. The reasoning is in the project
decisions register.

| Parameter | Value |
|---|---|
| Study period | 2000 to 2026 |
| Epochs | 2000, 2005, 2010, 2015, 2020, 2026, three-year windows |
| Scene cloud threshold | 50 per cent |
| Modelling domain | 2.7 to 6.5 E, 5.8 to 8.5 N, about 12.5 Mha |
| Area CRS | EPSG:32631 |
| GEDI filter | `l4_quality_flag = 1`, `degrade_flag = 0`, sensitivity >= 0.98, slope < 20 deg |
| Boundaries asset | `projects/myphdresearch/assets/study_sites` |

## Sites

| Site | WDPA | Area, EPSG:32631 | Role |
|---|---|---|---|
| Omo | 36820 | 131,875 ha | calibration and GEDI co-location |
| Akure-Ofosu | 36842 | 39,273 ha | calibration and GEDI co-location |
| Gambari | 36817 | 17,164 ha | calibration and GEDI co-location |
| UI teak plantation | not gazetted | 87 ha | field validation only |
