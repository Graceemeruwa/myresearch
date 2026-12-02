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

From Command Prompt:

```
git clone https://github.com/Graceemeruwa/myresearch.git
cd myresearch
sync
```

Before the first `sync`, two things on the Earth Engine side.

Accept the repository by opening this once:
<https://code.earthengine.google.com/?accept_repo=users/forestwatchng/myresearch>

Generate a git password at
<https://earthengine.googlesource.com/new-password>. Sign in, copy the command
it shows, paste it into Command Prompt and run it. That writes
`%USERPROFILE%\.gitcookies`, which your machine reuses from then on, so you
never authenticate again. `sync` checks for that file and tells you if it is
missing.

## Every time after that

Double-click **`sync.cmd`** in the repository folder, or from a prompt:

```
sync
```

Both files hold the window open when double-clicked, so the result can be
read. Once `autosync.cmd` has been run, neither is needed again.

Nothing to edit, no arguments. It brings Code Editor edits down, brings GitHub
commits down, then pushes to both, prints what moved, and stops with an
explanation rather than guessing if the two sides changed the same lines.

## Or never run it at all

Double-click **`autosync.cmd`** in the repository folder. No terminal needed.
Or from a prompt:

```
autosync
```

Registers a scheduled task that checks every minute while you are logged in,
so a script pushed here reaches the Code Editor inside a minute.

Checking that often is cheap because `sync` has a fast path: two small network
calls decide whether anything has changed, and if nothing has it exits without
printing. So the log stays empty until something real moves through it.

```
autosync status     the task and the log
autosync now        force a check this second
autosync 5          change to every 5 minutes
autosync remove     stop it
```

An empty log is the normal state. It means every check found all three sides
in step.

Everything is a batch file, so it runs in Command Prompt. No PowerShell
needed. `scripts/sync.sh` is the bash equivalent if you ever want it.

After a sync, click the file in the Code Editor's Scripts panel rather than
reloading the page. The editor keeps the open tab's buffer, so a reload can
still show the previous version.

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
