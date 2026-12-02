/**
 * ============================================================================
 * 01 — EPOCH COMPOSITES
 * ----------------------------------------------------------------------------
 * Project: myphdresearch
 *
 * Builds the surface reflectance composites that both the land cover
 * classification and the biomass predictor table read from. One source of
 * truth: nothing downstream rebuilds a composite of its own.
 *
 * Six multi-year epochs centred on 2000, 2005, 2010, 2015, 2020 and 2026, per
 * Section 3.10, plus the annual Sentinel-2 series from 2019 where density
 * allows year-by-year mapping. Scene cloud threshold 50 per cent, per the
 * archive audit.
 *
 * ----------------------------------------------------------------------------
 * RUN ORDER
 *
 *   STAGE = 'diagnose'   per-epoch, per-reserve observation counts. Cheap.
 *                        Run this first and read the table.
 *   STAGE = 'preview'    draws one epoch on the map.
 *   STAGE = 'export'     queues one asset per epoch.
 *
 * Diagnose first. Landsat 5 returned 13 scenes over its entire life across
 * this domain, so the 2000, 2005 and 2010 epochs rest on Landsat 7, which is
 * SLC-off after 31 May 2003 and carries data gaps. The diagnostic reports how
 * many cloud-free observations each pixel actually receives, which decides
 * whether an epoch is classifiable or has to be reported as such.
 * ============================================================================
 */

var STAGE = 'diagnose';

// ================================================================== CONFIG
var PROJECT = 'myphdresearch';
var SITES   = ee.FeatureCollection('projects/' + PROJECT + '/assets/study_sites');
var DOMAIN  = ee.Geometry.Rectangle([2.7, 5.8, 6.5, 8.5]);

var MAX_SCENE_CLOUD = 50;     // per cent, scene level
var EXPORT_SCALE    = 30;     // metres, Landsat native
var PREVIEW_EPOCH   = 2020;

// Epoch windows. Three years either side of centre except 2026, which is
// bounded by the present.
var EPOCHS = [
  {year: 2000, from: '1999-01-01', to: '2001-12-31'},
  {year: 2005, from: '2004-01-01', to: '2006-12-31'},
  {year: 2010, from: '2009-01-01', to: '2011-12-31'},
  {year: 2015, from: '2014-01-01', to: '2016-12-31'},
  {year: 2020, from: '2019-01-01', to: '2021-12-31'},
  {year: 2026, from: '2025-01-01', to: '2026-12-31'}
];

Map.setCenter(4.2, 7.1, 8);

/* ===========================================================================
 * LANDSAT
 *
 * Collection 2 Level 2 surface reflectance. Band designations differ between
 * the TM/ETM+ and OLI instruments, so each is renamed to a common set before
 * anything else touches it.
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
 * QA_PIXEL bit flags, Collection 2.
 *   bit 1 dilated cloud, bit 2 cirrus, bit 3 cloud, bit 4 cloud shadow,
 *   bit 5 snow. Any set means discard.
 *
 * Cirrus is only populated for OLI but reading the bit is harmless on TM.
 */
function landsatMask(im) {
  var qa = im.select('QA_PIXEL');
  var bad = qa.bitwiseAnd(1 << 1).neq(0)
      .or(qa.bitwiseAnd(1 << 2).neq(0))
      .or(qa.bitwiseAnd(1 << 3).neq(0))
      .or(qa.bitwiseAnd(1 << 4).neq(0))
      .or(qa.bitwiseAnd(1 << 5).neq(0));

  // Saturated in any reflective band.
  var sat = im.select('QA_RADSAT').neq(0);

  return im.updateMask(bad.not()).updateMask(sat.not());
}

/** Scale factors for Collection 2 Level 2 surface reflectance. */
function landsatScale(im, bands) {
  return im.select(bands, COMMON)
           .multiply(0.0000275).add(-0.2)
           .clamp(0, 1)
           .copyProperties(im, ['system:time_start', 'SPACECRAFT_ID']);
}

function landsatFor(from, to, geom) {
  var out = ee.ImageCollection([]);
  LANDSAT.forEach(function (src) {
    var ic = ee.ImageCollection(src.id)
      .filterDate(from, to)
      .filterBounds(geom)
      .filter(ee.Filter.lt('CLOUD_COVER', MAX_SCENE_CLOUD))
      .map(function (im) { return landsatScale(landsatMask(im), src.bands); });
    out = out.merge(ic);
  });
  return out;
}

/* ===========================================================================
 * SENTINEL-2
 *
 * Harmonised surface reflectance, joined to the cloud probability collection
 * so masking does not rely on QA60 alone, which performs poorly over bright
 * soils and smoke.
 * ======================================================================== */
var S2_BANDS = ['B2','B3','B4','B8','B11','B12'];
var CLOUD_PROB_MAX = 40;      // per cent, per pixel
var NIR_DARK       = 0.15;    // shadow test threshold
var SHADOW_PROJECT = 1500;    // metres to project cloud shadow
var BUFFER_M       = 50;

function s2WithCloudProb(from, to, geom) {
  var sr = ee.ImageCollection('COPERNICUS/S2_SR_HARMONIZED')
    .filterDate(from, to).filterBounds(geom)
    .filter(ee.Filter.lt('CLOUDY_PIXEL_PERCENTAGE', MAX_SCENE_CLOUD));
  var prob = ee.ImageCollection('COPERNICUS/S2_CLOUD_PROBABILITY')
    .filterDate(from, to).filterBounds(geom);

  return ee.ImageCollection(ee.Join.saveFirst('cloudmask').apply({
    primary: sr, secondary: prob,
    condition: ee.Filter.equals({leftField: 'system:index',
                                 rightField: 'system:index'})
  }));
}

/**
 * Cloud and cloud shadow for one Sentinel-2 scene. Shadows are found by
 * projecting cloud along the solar azimuth and intersecting with dark NIR,
 * which is the standard approach in the Earth Engine s2cloudless example.
 */
function s2Mask(im) {
  var prob = ee.Image(im.get('cloudmask')).select('probability');
  var cloud = prob.gt(CLOUD_PROB_MAX).rename('cloud');

  var notWater = im.select('SCL').neq(6);
  var dark = im.select('B8').lt(NIR_DARK * 1e4).multiply(notWater).rename('dark');

  var azimuth = ee.Number(im.get('MEAN_SOLAR_AZIMUTH_ANGLE'))
                  .multiply(-1).add(90);
  var proj = cloud.directionalDistanceTransform(
                azimuth, SHADOW_PROJECT / 10)
              .reproject({crs: im.select(0).projection(), scale: 100})
              .select('distance').mask().rename('proj');

  var shadow = proj.multiply(dark).rename('shadow');
  var all = cloud.add(shadow).gt(0)
              .focalMin(2).focalMax(BUFFER_M * 2 / 20)
              .rename('cloudmask');

  return im.updateMask(all.not());
}

function s2For(from, to, geom) {
  return s2WithCloudProb(from, to, geom).map(s2Mask).map(function (im) {
    return im.select(S2_BANDS, COMMON).divide(1e4).clamp(0, 1)
             .copyProperties(im, ['system:time_start']);
  });
}

/* ===========================================================================
 * COMPOSITE AND INDICES
 * ======================================================================== */

/**
 * Observations per pixel, which is the figure that decides whether an epoch
 * is usable. Computed on the red band, present in every sensor.
 */
function observationCount(ic) {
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

/**
 * One epoch composite for one geometry.
 *
 * Landsat alone before 2019 and Landsat with Sentinel-2 from 2019, which is
 * where Section 3.10 places the density threshold. The median is taken per
 * band across all retained observations, which suppresses residual cloud that
 * the per-pixel masks miss.
 */
function compositeFor(epoch, geom) {
  var ls = landsatFor(epoch.from, epoch.to, geom);
  var ic = ls;
  if (epoch.year >= 2020) {
    ic = ls.merge(s2For(epoch.from, epoch.to, geom));
  }
  var med = ic.median().clip(geom);
  return indices(med)
    .addBands(observationCount(ic).clip(geom))
    .set({epoch: epoch.year, from: epoch.from, to: epoch.to,
          scene_cloud_max: MAX_SCENE_CLOUD});
}

/* ===========================================================================
 * TERRAIN, which is epoch-invariant and carried once
 * ======================================================================== */
var dem = ee.Image('NASA/NASADEM_HGT/001').select('elevation');
var terrain = ee.Image.cat([
  dem.rename('elevation'),
  ee.Terrain.slope(dem).rename('slope'),
  ee.Terrain.aspect(dem).rename('aspect')
]).toFloat();

/* ===========================================================================
 * STAGE: diagnose
 *
 * Reports, per epoch and per reserve, how many cloud-free observations the
 * median pixel receives and what share of the reserve has fewer than three.
 * Three is the floor below which a median is not meaningfully a median.
 * ======================================================================== */
if (STAGE === 'diagnose') {
  print('===== OBSERVATIONS PER PIXEL, BY EPOCH AND RESERVE =====');
  print('scene cloud threshold: ' + MAX_SCENE_CLOUD + '%');

  var SITE_NAMES = ['Omo', 'Akure_Ofosu', 'Gambari'];

  EPOCHS.forEach(function (ep) {
    var rows = ee.FeatureCollection(SITE_NAMES.map(function (name) {
      var geom = SITES.filter(ee.Filter.eq('site', name)).first().geometry();
      var ls = landsatFor(ep.from, ep.to, geom);
      var ic = ep.year >= 2020
             ? ls.merge(s2For(ep.from, ep.to, geom))
             : ls;
      var n = observationCount(ic).clip(geom);

      var stats = n.reduceRegion({
        reducer: ee.Reducer.mean()
                   .combine(ee.Reducer.percentile([5, 50, 95]), '', true)
                   .combine(ee.Reducer.min(), '', true),
        geometry: geom, scale: 90, maxPixels: 1e9, tileScale: 16, bestEffort: true
      });

      var thin = n.lt(3).rename('thin').reduceRegion({
        reducer: ee.Reducer.mean(), geometry: geom,
        scale: 90, maxPixels: 1e9, tileScale: 16, bestEffort: true
      });

      return ee.Feature(null, {
        site: name,
        scenes_landsat: ls.size(),
        obs_mean: stats.get('n_obs_mean'),
        obs_p5: stats.get('n_obs_p5'),
        obs_median: stats.get('n_obs_p50'),
        share_under_3: thin.get('thin')
      });
    }));

    print('--- ' + ep.year + '  (' + ep.from + ' to ' + ep.to + ') ---');
    print('  site           :', rows.aggregate_array('site'));
    print('  Landsat scenes :', rows.aggregate_array('scenes_landsat'));
    print('  obs/pixel mean :', rows.aggregate_array('obs_mean'));
    print('  obs/pixel p5   :', rows.aggregate_array('obs_p5'));
    print('  obs/pixel med  :', rows.aggregate_array('obs_median'));
    print('  share under 3  :', rows.aggregate_array('share_under_3'));
  });

  print('===== SENSOR AVAILABILITY ACROSS THE DOMAIN =====');
  EPOCHS.forEach(function (ep) {
    var counts = LANDSAT.map(function (src) {
      return ee.ImageCollection(src.id).filterDate(ep.from, ep.to)
        .filterBounds(DOMAIN)
        .filter(ee.Filter.lt('CLOUD_COVER', MAX_SCENE_CLOUD)).size();
    });
    print(ep.year + ':', {L5: counts[0], L7: counts[1],
                          L8: counts[2], L9: counts[3]});
  });
}

/* ===========================================================================
 * STAGE: preview
 * ======================================================================== */
if (STAGE === 'preview') {
  var ep = EPOCHS.filter(function (e) { return e.year === PREVIEW_EPOCH; })[0];
  var img = compositeFor(ep, DOMAIN);

  Map.addLayer(img, {bands: ['swir1', 'nir', 'red'], min: 0.02, max: 0.35},
               PREVIEW_EPOCH + ' SWIR composite');
  Map.addLayer(img.select('ndvi'),
               {min: 0.1, max: 0.9,
                palette: ['f7fcf5', 'c7e9c0', '97BC62', '2C5F2D', '0b2e0c']},
               PREVIEW_EPOCH + ' NDVI', false);
  Map.addLayer(img.select('n_obs'), {min: 0, max: 40,
               palette: ['67001f', 'f7f7f7', '053061']},
               PREVIEW_EPOCH + ' observations per pixel', false);
  Map.addLayer(SITES.style({color: 'red', fillColor: '00000000', width: 2}),
               {}, 'Reserves');

  print('band names:', img.bandNames());
  print('properties:', img.toDictionary());
}

/* ===========================================================================
 * STAGE: export
 *
 * One asset per epoch across the domain, at 30 m. Terrain goes once, as its
 * own asset, since it does not vary by epoch.
 *
 * Start these from the Tasks tab. Each is a substantial job; run them one or
 * two at a time rather than all six at once.
 * ======================================================================== */
if (STAGE === 'export') {
  EPOCHS.forEach(function (ep) {
    Export.image.toAsset({
      image: compositeFor(ep, DOMAIN).toFloat(),
      description: 'composite_' + ep.year,
      assetId: 'projects/' + PROJECT + '/assets/composites/epoch_' + ep.year,
      region: DOMAIN,
      scale: EXPORT_SCALE,
      crs: 'EPSG:32631',
      maxPixels: 1e13,
      pyramidingPolicy: {'.default': 'mean', n_obs: 'mean'}
    });
  });

  Export.image.toAsset({
    image: terrain.clip(DOMAIN),
    description: 'terrain',
    assetId: 'projects/' + PROJECT + '/assets/composites/terrain',
    region: DOMAIN, scale: EXPORT_SCALE, crs: 'EPSG:32631', maxPixels: 1e13
  });

  print('Seven tasks queued. Create the folder first:');
  print('  earthengine create folder projects/' + PROJECT + '/assets/composites');
  print('or make it in the Assets tab before starting them.');
}

/* ===========================================================================
 * WHAT TO RECORD FOR CHAPTER THREE
 *
 *   Per epoch: the window, the sensors contributing, the scene count, and the
 *   observations per pixel at the 5th percentile and the median. The share of
 *   each reserve receiving fewer than three observations is the figure that
 *   justifies reporting an epoch or setting it aside.
 *
 *   The scene cloud threshold and the per-pixel masking rules, since the
 *   composites cannot be reproduced without them.
 *
 * BANDS PRODUCED
 *   blue green red nir swir1 swir2    surface reflectance, 0 to 1
 *   ndvi ndmi nbr evi savi            indices
 *   n_obs                             cloud-free observations per pixel
 * ======================================================================== */
