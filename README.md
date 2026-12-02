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

## Setup, once

```powershell
cd $HOME\Documents
git clone https://github.com/Graceemeruwa/myresearch.git
cd myresearch
.\scripts\sync.ps1
```

Before the first run, two things on the Earth Engine side. Accept the
repository by opening
<https://code.earthengine.google.com/?accept_repo=users/forestwatchng/myresearch>
once. Then generate a git password at
<https://earthengine.googlesource.com/new-password>: sign in, copy the command
it shows, run it. That writes a cookie file your machine reuses, so you never
authenticate again.

## Every time after that

```powershell
.\scripts\sync.ps1
```

Nothing to edit, no arguments. It pulls Code Editor edits down, pulls GitHub
commits down, then pushes to both, and prints the last five commits. Refresh
the Code Editor and the scripts are under
`users/forestwatchng/myresearch` in the Scripts panel.

Run it when a new script has been pushed here, and again after editing in the
Code Editor so the change reaches GitHub. If both sides changed the same lines
it stops and says so rather than guessing.

## Or never run it at all

```powershell
.\scripts\install-autosync.ps1
```

Registers a scheduled task that runs the sync every ten minutes while you are
logged in, so a script pushed here reaches the Code Editor on its own. No
administrator rights needed. Output goes to `logs\autosync.log`.

```powershell
Get-Content logs\autosync.log -Tail 30     # what it has been doing
Start-ScheduledTask -TaskName 'myresearch GEE sync'   # force a sync now
.\scripts\install-autosync.ps1 -Remove     # stop it
```

With this on, a new script appears in the Code Editor within ten minutes of
being pushed. Click the file in the Scripts panel to load it; a page reload
alone can keep showing the previously opened version.

The Code Editor reads the `master` branch, so `main` here is pushed to
`master` there. `scripts/sync.sh` is the same thing for bash.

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
