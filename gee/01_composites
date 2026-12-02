/**
 * ============================================================================
 * 01 — EPOCH COMPOSITES
 * ----------------------------------------------------------------------------
 * Project: myphdresearch
 *
 * Builds the surface reflectance composites that both the land cover
 * classification and the biomass predictor table read from, so neither builds
 * its own and the two cannot diverge.
 *
 * ----------------------------------------------------------------------------
 * RUN ORDER
 *
 *   STAGE = 'diagnose'   observation counts by epoch, window width and
 *                        reserve, printed and exported as one CSV.
 *   STAGE = 'preview'    one epoch on the map, including where the holes are.
 *   STAGE = 'export'     one asset per epoch.
 *
 * ----------------------------------------------------------------------------
 * WHY THE DIAGNOSTIC IS NOT OPTIONAL
 *
 * Landsat 5 contributes 7 scenes to this domain in 1999 to 2001 and none
 * afterwards, so the 2000, 2005 and 2010 epochs rest on Landsat 7.
 *
 * Landsat 7's scan line corrector failed on 31 May 2003. Since then about a
 * quarter of each scene is missing in wedge-shaped gaps that widen toward the
 * scene edges. The scan geometry repeats, so those gaps recur in nearly the
 * same place on every pass of the same path and row: stacking scenes does not
 * fill them. The 2000 window is entirely pre-failure and therefore whole; the
 * 2005 and 2010 windows are entirely post-failure.
 *
 * The diagnostic therefore reports three things that decide whether an epoch
 * is classifiable: the share of each reserve with no observations at all,
 * which is a structural hole; the share with fewer than three, which is too
 * thin for a median; and whether widening the window from three years to five
 * helps, which distinguishes thin sampling from a structural hole.
 * ============================================================================
 */

var STAGE = 'diagnose';

// ================================================================== CONFIG
var PROJECT = 'myphdresearch';
var SITES   = ee.FeatureCollection('projects/' + PROJECT + '/assets/study_sites');
var DOMAIN  = ee.Geometry.Rectangle([2.7, 5.8, 6.5, 8.5]);

var MAX_SCENE_CLOUD = 50;     // per cent, scene level
var EXPORT_SCALE    = 30;     // metres
var DIAG_SCALE      = 120;    // diagnostic only, keeps requests inside quota
var MIN_OBS         = 3;      // floor for a meaningful median
var PREVIEW_EPOCH   = 2005;   // the epoch in question

// Landsat 7 lost the scan line corrector on this date.
var SLC_OFF_FROM = '2003-06-01';

// Window widths to compare, in years, for every epoch.
var WIDTHS = [3, 5];

// Epoch centres. The adopted window per epoch is set in ADOPTED below, after
// the diagnostic has been read.
var CENTRES = [2000, 2005, 2010, 2015, 2020, 2026];

// Window actually used by preview and export. Edit after reading the CSV.
var ADOPTED = {
  2000: 3, 2005: 3, 2010: 3, 2015: 3, 2020: 3, 2026: 3
};

// 2026 cannot extend past the present.
var HARD_END = '2026-12-31';

Map.setCenter(4.2, 7.1, 8);

/** Window for a centre year and a width in years, clipped at HARD_END. */
function windowFor(centre, years) {
  var half = Math.floor(years / 2);
  var from = (centre - half) + '-01-01';
  var to   = (centre + half) + '-12-31';
  if (to > HARD_END) { to = HARD_END; }
  return {from: from, to: to, centre: centre, years: years};
}

/* ===========================================================================
 * LANDSAT
 * ======================================================================== */
var COMMON = ['blue', 'green', 'red', 'nir', 'swir1', 'swir2'];

var LANDSAT = [
  {id: 'LANDSAT/LT05/C02/T1_L2', sensor: 'L5',
   bands: ['SR_B1','SR_B2','SR_B3','SR_B4','SR_B5','SR_B7']},
  {id: 'LANDSAT/LE07/C02/T1_L2', sensor: 'L7',
   bands: ['SR_B1','SR_B2','SR_B3','SR_B4','SR_B5','SR_B7']},
  {id: 'LANDSAT/LC08/C02/T1_L2', sensor: 'L8',
   bands: ['SR_B2','SR_B3','SR_B4','SR_B5','SR_B6','SR_B7']},
  {id: 'LANDSAT/LC09/C02/T1_L2', sensor: 'L9',
   bands: ['SR_B2','SR_B3','SR_B4','SR_B5','SR_B6','SR_B7']}
];

/**
 * QA_PIXEL, Collection 2 Level 2.
 *   bit 0 fill, bit 1 dilated cloud, bit 2 cirrus, bit 3 cloud,
 *   bit 4 cloud shadow, bit 5 snow.
 *
 * Bit 0 is the one that matters most here. Scan-line-corrector gaps are fill,
 * not cloud, and without this bit they pass as valid pixels, scale to zero
 * reflectance, and are counted as observations. Every count and every median
 * over Landsat 7 after May 2003 is wrong without it.
 */
function landsatMask(im) {
  var qa = im.select('QA_PIXEL');
  var bad = qa.bitwiseAnd(1 << 0).neq(0)      // fill, including SLC-off gaps
      .or(qa.bitwiseAnd(1 << 1).neq(0))
      .or(qa.bitwiseAnd(1 << 2).neq(0))
      .or(qa.bitwiseAnd(1 << 3).neq(0))
      .or(qa.bitwiseAnd(1 << 4).neq(0))
      .or(qa.bitwiseAnd(1 << 5).neq(0));
  var sat = im.select('QA_RADSAT').neq(0);
  return im.updateMask(bad.not()).updateMask(sat.not());
}

/**
 * Collection 2 Level 2 scaling. Masked first, so fill never reaches the
 * arithmetic: 0 would otherwise scale to -0.2 and clamp to 0.
 */
function landsatScale(im, bands) {
  return im.select(bands, COMMON)
           .multiply(0.0000275).add(-0.2)
           .clamp(0, 1)
           .copyProperties(im, ['system:time_start', 'SPACECRAFT_ID']);
}

function landsatFor(w, geom) {
  var out = ee.ImageCollection([]);
  LANDSAT.forEach(function (src) {
    var ic = ee.ImageCollection(src.id)
      .filterDate(w.from, w.to)
      .filterBounds(geom)
      .filter(ee.Filter.lt('CLOUD_COVER', MAX_SCENE_CLOUD))
      .map(function (im) { return landsatScale(landsatMask(im), src.bands); });
    out = out.merge(ic);
  });
  return out;
}

/* ===========================================================================
 * SENTINEL-2
 * ======================================================================== */
var S2_BANDS = ['B2','B3','B4','B8','B11','B12'];
var CLOUD_PROB_MAX = 40;
var NIR_DARK       = 0.15;
var SHADOW_PROJECT = 1500;
var BUFFER_M       = 50;
var S2_FROM        = '2019-01-01';   // Sentinel-2 enters the record here

function s2WithCloudProb(w, geom) {
  var sr = ee.ImageCollection('COPERNICUS/S2_SR_HARMONIZED')
    .filterDate(w.from, w.to).filterBounds(geom)
    .filter(ee.Filter.lt('CLOUDY_PIXEL_PERCENTAGE', MAX_SCENE_CLOUD));
  var prob = ee.ImageCollection('COPERNICUS/S2_CLOUD_PROBABILITY')
    .filterDate(w.from, w.to).filterBounds(geom);
  return ee.ImageCollection(ee.Join.saveFirst('cloudmask').apply({
    primary: sr, secondary: prob,
    condition: ee.Filter.equals({leftField: 'system:index',
                                 rightField: 'system:index'})
  }));
}

function s2Mask(im) {
  var prob = ee.Image(im.get('cloudmask')).select('probability');
  var cloud = prob.gt(CLOUD_PROB_MAX).rename('cloud');
  var notWater = im.select('SCL').neq(6);
  var dark = im.select('B8').lt(NIR_DARK * 1e4).multiply(notWater).rename('dark');
  var azimuth = ee.Number(im.get('MEAN_SOLAR_AZIMUTH_ANGLE')).multiply(-1).add(90);
  var proj = cloud.directionalDistanceTransform(azimuth, SHADOW_PROJECT / 10)
              .reproject({crs: im.select(0).projection(), scale: 100})
              .select('distance').mask().rename('proj');
  var shadow = proj.multiply(dark).rename('shadow');
  var all = cloud.add(shadow).gt(0)
              .focalMin(2).focalMax(BUFFER_M * 2 / 20).rename('cloudmask');
  return im.updateMask(all.not());
}

function s2For(w, geom) {
  if (w.to < S2_FROM) { return ee.ImageCollection([]); }
  var from = w.from < S2_FROM ? S2_FROM : w.from;
  return s2WithCloudProb({from: from, to: w.to}, geom)
    .map(s2Mask)
    .map(function (im) {
      return im.select(S2_BANDS, COMMON).divide(1e4).clamp(0, 1)
               .copyProperties(im, ['system:time_start']);
    });
}

/* ===========================================================================
 * COMPOSITE
 * ======================================================================== */
function stackFor(w, geom) {
  return landsatFor(w, geom).merge(s2For(w, geom));
}

/** Observations per pixel, on the red band, present in every sensor. */
function obsCount(ic) {
  return ic.select('red').count().rename('n_obs').unmask(0);
}

function indices(im) {
  var ndvi = im.normalizedDifference(['nir', 'red']).rename('ndvi');
  var ndmi = im.normalizedDifference(['nir', 'swir1']).rename('ndmi');
  var nbr  = im.normalizedDifference(['nir', 'swir2']).rename('nbr');
  var evi  = im.expression(
    '2.5 * (nir - red) / (nir + 6 * red - 7.5 * blue + 1)',
    {nir: im.select('nir'), red: im.select('red'), blue: im.select('blue')}
  ).rename('evi').clamp(-1, 2);
  var savi = im.expression(
    '1.5 * (nir - red) / (nir + red + 0.5)',
    {nir: im.select('nir'), red: im.select('red')}
  ).rename('savi').clamp(-1, 2);
  return im.addBands([ndvi, ndmi, nbr, evi, savi]);
}

function compositeFor(w, geom) {
  var ic = stackFor(w, geom);
  return indices(ic.median().clip(geom))
    .addBands(obsCount(ic).clip(geom))
    .set({epoch: w.centre, window_years: w.years, from: w.from, to: w.to,
          scene_cloud_max: MAX_SCENE_CLOUD});
}

var dem = ee.Image('NASA/NASADEM_HGT/001').select('elevation');
var terrain = ee.Image.cat([
  dem.rename('elevation'),
  ee.Terrain.slope(dem).rename('slope'),
  ee.Terrain.aspect(dem).rename('aspect')
]).toFloat();

/* ===========================================================================
 * STAGE: diagnose
 *
 * Output goes to a CSV rather than the console, because 36 rows of console
 * objects are unreadable and the console drops a row when a single reducer
 * exceeds capacity. The printed arrays are a quick look only.
 * ======================================================================== */
if (STAGE === 'diagnose') {
  var SITE_NAMES = ['Omo', 'Akure_Ofosu', 'Gambari'];

  // Scene counts by sensor, and Landsat 7 split either side of the SLC
  // failure, which is what separates a whole epoch from a gapped one.
  print('===== SCENES BY SENSOR ACROSS THE DOMAIN =====');
  CENTRES.forEach(function (c) {
    WIDTHS.forEach(function (yrs) {
      var w = windowFor(c, yrs);
      var l7 = ee.ImageCollection('LANDSAT/LE07/C02/T1_L2')
        .filterDate(w.from, w.to).filterBounds(DOMAIN)
        .filter(ee.Filter.lt('CLOUD_COVER', MAX_SCENE_CLOUD));
      print(c + ', ' + yrs + 'y (' + w.from + ' to ' + w.to + '):', {
        L5: ee.ImageCollection('LANDSAT/LT05/C02/T1_L2')
              .filterDate(w.from, w.to).filterBounds(DOMAIN)
              .filter(ee.Filter.lt('CLOUD_COVER', MAX_SCENE_CLOUD)).size(),
        L7_slc_on:  l7.filterDate(w.from, SLC_OFF_FROM).size(),
        L7_slc_off: l7.filterDate(SLC_OFF_FROM, w.to).size(),
        L8: ee.ImageCollection('LANDSAT/LC08/C02/T1_L2')
              .filterDate(w.from, w.to).filterBounds(DOMAIN)
              .filter(ee.Filter.lt('CLOUD_COVER', MAX_SCENE_CLOUD)).size(),
        L9: ee.ImageCollection('LANDSAT/LC09/C02/T1_L2')
              .filterDate(w.from, w.to).filterBounds(DOMAIN)
              .filter(ee.Filter.lt('CLOUD_COVER', MAX_SCENE_CLOUD)).size()
      });
    });
  });

  // One row per epoch, width and reserve.
  var rows = [];
  CENTRES.forEach(function (c) {
    WIDTHS.forEach(function (yrs) {
      var w = windowFor(c, yrs);
      SITE_NAMES.forEach(function (name) {
        var geom = SITES.filter(ee.Filter.eq('site', name)).first().geometry();
        var ic = stackFor(w, geom);
        var n  = obsCount(ic).clip(geom);

        var opts = {geometry: geom, scale: DIAG_SCALE, maxPixels: 1e9,
                    tileScale: 16, bestEffort: true};

        var central = n.reduceRegion({
          reducer: ee.Reducer.mean()
                     .combine(ee.Reducer.minMax(), '', true)
                     .combine(ee.Reducer.percentile([5, 50]), '', true),
          geometry: opts.geometry, scale: opts.scale,
          maxPixels: opts.maxPixels, tileScale: opts.tileScale,
          bestEffort: opts.bestEffort
        });

        // Shares, computed as the mean of a 0/1 mask.
        var shares = ee.Image.cat([
          n.eq(0).rename('share_zero'),
          n.lt(MIN_OBS).rename('share_under_min')
        ]).reduceRegion({
          reducer: ee.Reducer.mean(),
          geometry: opts.geometry, scale: opts.scale,
          maxPixels: opts.maxPixels, tileScale: opts.tileScale,
          bestEffort: opts.bestEffort
        });

        rows.push(ee.Feature(null, {
          epoch: c,
          window_years: yrs,
          from: w.from,
          to: w.to,
          site: name,
          scenes: ic.size(),
          obs_mean: central.get('n_obs_mean'),
          obs_p5: central.get('n_obs_p5'),
          obs_median: central.get('n_obs_p50'),
          obs_max: central.get('n_obs_max'),
          share_zero: shares.get('share_zero'),
          share_under_3: shares.get('share_under_min')
        }));
      });
    });
  });

  var table = ee.FeatureCollection(rows);

  print('===== QUICK LOOK: share of each reserve with NO observations =====');
  print('epoch:',  table.aggregate_array('epoch'));
  print('years:',  table.aggregate_array('window_years'));
  print('site:',   table.aggregate_array('site'));
  print('zero:',   table.aggregate_array('share_zero'));
  print('under3:', table.aggregate_array('share_under_3'));

  Export.table.toDrive({
    collection: table,
    description: 'composite_diagnostic',
    fileFormat: 'CSV',
    selectors: ['epoch','window_years','from','to','site','scenes',
                'obs_mean','obs_p5','obs_median','obs_max',
                'share_zero','share_under_3']
  });

  print('Start composite_diagnostic in the Tasks tab and send the CSV.');
  print('If the console drops a row to a capacity error, the CSV will not.');
}

/* ===========================================================================
 * STAGE: preview
 *
 * Draws where the holes are. On a gapped epoch the wedge pattern of the scan
 * line corrector failure is visible in the observation count layer, and that
 * is the difference between thin sampling and a structural hole.
 * ======================================================================== */
if (STAGE === 'preview') {
  var w = windowFor(PREVIEW_EPOCH, ADOPTED[PREVIEW_EPOCH]);
  var img = compositeFor(w, DOMAIN);

  Map.addLayer(img, {bands: ['swir1','nir','red'], min: 0.02, max: 0.35},
               PREVIEW_EPOCH + ' SWIR composite');
  Map.addLayer(img.select('n_obs'),
               {min: 0, max: 12, palette: ['67001f','d6604d','f7f7f7','4393c3','053061']},
               PREVIEW_EPOCH + ' observations per pixel');
  Map.addLayer(img.select('n_obs').eq(0).selfMask(),
               {palette: ['ff00ff']}, PREVIEW_EPOCH + ' NO observations');
  Map.addLayer(SITES.style({color: 'red', fillColor: '00000000', width: 2}),
               {}, 'Reserves');

  print('window:', w);
  print('bands:', img.bandNames());
}

/* ===========================================================================
 * STAGE: export
 * ======================================================================== */
if (STAGE === 'export') {
  CENTRES.forEach(function (c) {
    var w = windowFor(c, ADOPTED[c]);
    Export.image.toAsset({
      image: compositeFor(w, DOMAIN).toFloat(),
      description: 'composite_' + c,
      assetId: 'projects/' + PROJECT + '/assets/composites/epoch_' + c,
      region: DOMAIN, scale: EXPORT_SCALE, crs: 'EPSG:32631',
      maxPixels: 1e13,
      pyramidingPolicy: {'.default': 'mean'}
    });
  });

  Export.image.toAsset({
    image: terrain.clip(DOMAIN),
    description: 'terrain',
    assetId: 'projects/' + PROJECT + '/assets/composites/terrain',
    region: DOMAIN, scale: EXPORT_SCALE, crs: 'EPSG:32631', maxPixels: 1e13
  });

  print('Create the folder first, in the Assets tab:');
  print('  projects/' + PROJECT + '/assets/composites');
  print('Then start the tasks, one or two at a time.');
}

/* ===========================================================================
 * WHAT TO RECORD FOR CHAPTER THREE
 *
 *   Per epoch: the window adopted, the sensors contributing, the Landsat 7
 *   split either side of 31 May 2003, the scene count, observations per pixel
 *   at the mean and 5th percentile, and the share of each reserve with no
 *   observations at all. That last figure is what justifies reporting an
 *   epoch, reporting it with a stated caveat, or setting it aside.
 *
 *   The scene cloud threshold, the QA_PIXEL bits masked, and the Sentinel-2
 *   cloud probability threshold, since the composites cannot be reproduced
 *   without them.
 *
 * BANDS PRODUCED
 *   blue green red nir swir1 swir2    surface reflectance, 0 to 1
 *   ndvi ndmi nbr evi savi            indices
 *   n_obs                             cloud-free observations per pixel
 * ======================================================================== */
