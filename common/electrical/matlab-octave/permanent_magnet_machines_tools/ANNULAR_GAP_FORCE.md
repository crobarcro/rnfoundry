# Stationary eccentric air-gap forces

Use the conventional full-ring redraw for the baseline. For repeated
translations, XFEMM [#189](https://github.com/crobarcro/xfemm/pull/189)
adds a conforming air strip and a checked initial field. Rebuild the
MATLAB or Octave session MEX after upgrading. No field periodicity is
imposed around the ring. Each repeated tile has its own field unknowns.

```matlab
o = struct('MeshStrategy','tiled','MotionStrategy','AnnularDisplacement', ...
    'Displacements',machine.g*[0 .45 .90 .95]);
[raw,timing] = rnfoundry.em.rotary.radial.runRadialSlottedGapForceSweep(machine,o);
disp([raw.Displacements,raw.ForceX,raw.ForceY,raw.ClosingForce])
curve = rnfoundry.em.rotary.radial.prepareRadialSlottedGapForceModel(machine,raw);
pull = curve.evaluate(.5*machine.g);
```

Use `options.GapForce=o` in [offline preparation](OFFLINE_PREPARATION.md).
Its magnetic sweep has independent settings. Omit `GapForce` to skip
eccentricity entirely. Supply only `Displacements` to use conventional
remeshing. Both services use metres, newtons and seconds.

## What changes with displacement

- The field moves towards negative global x at zero current. An external
  armature has a moving inner field, an internal armature a moving outer
  field. Displacements are absolute. The default grid is 0, 45, 90 and
  95 percent of the nominal gap.
- Tiled meshing and annular motion select each other. Both require
  `FullMachine` and the [tiled winding restrictions](TILED_WINDING_OVERRIDES.md).
  Two-pole machines require conventional remeshing. Angular sliding motion
  is unavailable after installing the strip.
- The default `TracePitchDegrees` is 0.08°. Trace counts round up to a
  common multiple of slots and pole pairs, with at least 100 intervals
  per pair. The same pitch caps arc lengths on adjacent faces.
  `GapLayers` defaults to 7 triangular air layers. These choices are
  inspired by the upstream study. The production bindings use their own
  automatic mesh sizing, and this toolbox uses the machine's materials.
- The deformable collar leaves 0.1% of the nominal gap at each face for
  geometric tolerances. Its clearance is smaller than the physical gap.
  XFEMM rejects any placement that stretches solids or violates the
  `QualityLimits` vector of minimum area ratio, minimum angle in degrees
  and minimum collar clearance in metres (defaults 1e-6, 1e-4, 0).
  A rejection stops the sweep. Refine the traces or rerun with remeshing.
- `WarmStart` defaults to true. Check `raw.Provenance.WarmStartUsed` and
  `ColdRetry` for actual use. Ordering, iteration, assembly, mesh size,
  minimum angle, area ratio and clearance observations are per sample.
  `timing.Total` covers drawing and solving. `timing.Sample` includes
  force extraction and any work deferred to the first solve.

The raw signed weighted-stress forces use global axes. The legacy
`ClosingForce` remains the absolute X component for the complete ring.
The legacy fit prepends an extra zero sample, even when the centred
position was solved. A return-to-zero diagnostic changes the fit weights,
so omit that repeat when comparing four-point fits. Check small transverse
forces in absolute units. Force agreement alone cannot qualify stiffness,
torque, rotation under offset or material behaviour beyond the steel table.

## Reference and checks

The original `closingforce_RADIAL_SLOTTED` file path can leave the bore
unmarked and put the central air label inside the moving outer field.
The redraw now marks the bore and moves the gap label through half the
field displacement. The reverse triangle inequality guarantees at least
half the remaining physical clearance at both faces.

The standalone file-solver references use the global full-machine
drawing and translation and correct only the invalid markers. With the
full XFEMM build run `gapForceFileReference(makeTiledSweepMachine('internal'))`
and repeat for `'external'`. These are zero-current 12-pole, 36-slot
machines with nonlinear 1117 Steel and a 2 mm gap. They differ from the
upstream linear, current-driven experiment. Use the [native test
runner](tests/README.md) with `test_annular_displacement.m` for the
ordering, return and rejection checks. The longer
`test_gap_force_femmsession_parity.m` compares both strategies in both
orientations. To inspect the measurements directly, run

```matlab
m = makeTiledSweepMachine('external');
report = benchmarkGapForce(m);
coarser = benchmarkGapForce(m,struct('TracePitchDegrees',.16));
```
