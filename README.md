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

## How code gets to the Code Editor

Nothing to run. A GitHub Action, `.github/workflows/mirror-to-earth-engine.yml`,
mirrors every push to `main` into
`users/forestwatchng/myresearch` on Earth Engine. Refresh the Code Editor and
the change is there.

The Action authenticates with the repository secret `EE_GITCOOKIE`, a single
`.gitcookies` line generated once at
<https://earthengine.googlesource.com/new-password>. It is never printed and
never echoed.

It also merges any edits made in the Code Editor back into `main` before
pushing, so editing in the browser does not get overwritten. Where the browser
and a commit here have changed the same lines, the run fails rather than
guessing, and the conflict is resolved in the repository.

Watch a run in the Actions tab, or with `gh run list`.

## Script naming

Earth Engine scripts carry no file extension. `gee/01_composites`, not
`gee/01_composites.js`. A `require` path then reads:

```javascript
var config = require('users/forestwatchng/myresearch:gee/lib/config');
```

A file committed with `.js` still opens in the Code Editor, but the `require`
path has to carry the extension too, which reads badly and is easy to get
wrong. Keep them bare.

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
