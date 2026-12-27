# Radial-slotted magnetic sweep

Choose how to build the mesh, how to move the field and how much of the
machine to model independently. Both conventional and tiled angular sweeps
use sliding air-gap elements (AGE) and reuse one `xfemm.femmsession` over
one mechanical pole pitch. Use [offline preparation](OFFLINE_PREPARATION.md)
to combine this sweep with circuit, loss and mass calculations.

| Option | Magnetic sweep | Eccentric gap-force sweep |
|---|---|---|
| `MeshStrategy` | `'conventional'` (default), `'tiled'` | `'conventional'` (default), `'tiled'` |
| `MotionStrategy` | `'SlidingMesh'` | `'Remesh'` (default), `'AnnularDisplacement'` |
| `DomainReduction` | `'Auto'` (default), `'FullMachine'`, `'PeriodicSector'` | `'FullMachine'` |

Use character vectors. Values are case-insensitive. The tables and results
use the canonical spellings above. Old calls with `MeshStrategy='sliding'`
still select conventional meshing. Omit all three options to keep the
established behaviour of either sweep.

```matlab
options = struct('NPositions',10, 'MeshStrategy','tiled', ...
    'MotionStrategy','SlidingMesh', 'DomainReduction','PeriodicSector');
[raw, timing] = rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep(machine,options);
prepared = rnfoundry.em.rotary.radial.prepareRadialSlottedMagneticModel(machine,raw);
disp(raw.Provenance)

% Keep the same tiles and motion, but assemble all poles and slots.
options.DomainReduction = 'FullMachine';
whole = rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep(machine,options);
```

Conventional meshing triangulates the chosen domain in one drawing.
Tiled meshing triangulates prototypes and assembles rotated instances.
In both cases the sliding interface changes the relative angular position.
The moving field is on the inner ring for an external armature and the outer
ring for an internal armature.

The eccentric `runRadialSlottedGapForceSweep` translates the field assembly
towards negative global x, with the shaft held at fixed angle. By default
it rebuilds a full-machine mesh at every displacement. The [annular
displacement guide](ANNULAR_GAP_FORCE.md) describes how to use one tiled
conforming mesh and how to interpret its quality and force diagnostics.
Angular remeshing and antiperiodic sectors (`'AntiperiodicSector'`) are
unsupported. An incompatible choice raises an error before starting XFEMM.
Legacy solver switches such as `RotationMethod` remain outside this API.

## How the domain is chosen

* `'Auto'` preserves the original defaults. Conventional drawings use
  `max(1,ceil(BasicPoleCount/2))` pole pairs. Tiled drawings check signed
  winding symmetry and fall back to the full ring if necessary.
* `'PeriodicSector'` applies the **same signed winding check** to either
  mesh strategy. It requires a smaller repeating domain. If none exists,
  the sweep raises `rnfoundry:em:NoPeriodicSector`. Use this option for
  matched comparisons, especially with a custom winding.
* `'FullMachine'` draws every pole and slot, even for a periodic layout.
  The conventional model closes both AGE rings and marks the bore and the
  central AGE band as holes. Tiled assembly closes both sets of instances.

The magnetic result records the requested policy in
`Provenance.RequestedDomainReduction` and the actual `'PeriodicSector'` or
`'FullMachine'` in `Provenance.DomainReduction`. Read `MeshStrategy`,
`MotionStrategy`, `NPolePairs`, `NSlots` and `SectorCopies` from the same
structure. The existing `Rotation` field mirrors `MotionStrategy`.
`SectorCopies` counts how many copies of the modelled domain make up the
machine. A full 12-pole, 36-slot tiled model has one domain copy and 42
tile instances (six field tiles and 36 armature tiles).

The field prototype contains one complete north/south pole pair. The armature
prototype contains one slot. `resolveMagneticSweepDomain` tries divisors of the greatest
common divisor of pole pairs and slots, largest first. A candidate is valid
only if repeating its signed phase matrix reproduces **every slot and layer**
in the full machine. For example, 12 poles and 36 slots permit six copies
of a two-pole, six-slot sector. If the winding repeats every twelve slots
instead, the model uses three copies of a four-pole, twelve-slot sector.
In tiled `Auto` mode, XFEMM closes a full ring when there is no repeat.

The selection assumes concentric geometry, identical slots, alternating
identical pole pairs and zero phase currents. It uses periodic sectors
only. It does not infer half-pair antiperiodic symmetry. Tiling requires
an even pole count of at least four, at least two slots and a fully
populated [signed winding layout](TILED_WINDING_OVERRIDES.md). A two-pole
field would occupy an entire circle and have no distinct prototype seams.
Unsupported tiled inputs raise errors. The sweep never silently changes
mesh strategy after a failure.

## Geometry, solver and observations

The two paths share the same geometry routines, materials, mesh settings
and coil labels. As in the conventional sweep, insulation is not drawn
separately and the yoke label uses the back-iron mesh setting. Tiled seams
retain the intermediate material vertices. The two AGE arcs lie at one
third and two thirds of the gap. Tiled subdivision rounds the nominal
100 intervals per pole pair up to a common multiple of both instance
counts, so each prototype has an integral number of intervals.

Tiled mode needs JSON encoding, XFEMM's `tiledmodel_mfemm` and a matching
session MEX build supporting native instancing, template ordering, warm
starts, stiffness caching and volume batching. The session owner removes
its temporary input after the sweep, including on errors. Each position
uses the same mesh. Detailed slot and block integrals still require an
expanded post-processing view. No persistent mesh cache is created.

The sweep preserves the legacy weighted-stress torque (block integral 22)
scaled once by the sector copy count, per-coil circuit normalization and
slot-major layer ordering. The radial force remains the projection of the
modelled sector's resultant divided by its pole count. That quantity can
cancel for a closed ring and is not a local tooth load. Gap magnitudes use
`getgapb` in mechanical degrees because the AGE centre has no triangles
to query with `getb`. The output angle grid remains in radians.
The conventional internal-armature sector drawing also connects each radial cut to
the adjacent AGE ring to avoid crossing the band.

## Measured comparison

The measurements below predate [XFEMM #188](https://github.com/crobarcro/xfemm/pull/188).
That change gave tiled and conventional block sizes the same diameter units.
With newer builds, expect different tiled triangle counts, timings and errors.
The AGE arc limits are a separate control. Equal domain sizes alone do not
guarantee equal interface spacing.

These zero-current fixtures use 12 poles, 36 slots, a balanced three-phase
double-layer winding and ten positions over one pole pitch. Both strategies
solve the same 60° sector with identical slot sample positions. The tiled
sector contains one field and six armature instances. Two fresh sessions
per strategy ran in alternating order on Linux x86-64 (AMD EPYC 9V74),
Octave 9.4, XFEMM `eb58362e9b68a6350685dcdf63304ba11d133e7e`, with
`OMP_NUM_THREADS=1` and `OPENBLAS_NUM_THREADS=1`. The native solver
reported `ordinary`. Times are medians in seconds.

| Armature | Mesh | Triangles | Setup | First solve | Next 9 solves | Post-processing | Total | Speedup |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| External | Conventional | 41,046 | 7.04 | 4.27 | 39.97 | 0.56 | 51.87 | 1.00× |
| External | Tiled | 53,832 | 5.35 | 3.59 | 22.46 | 1.77 | 33.19 | 1.56× |
| Internal | Conventional | 40,850 | 6.60 | 4.41 | 39.51 | 0.61 | 51.13 | 1.00× |
| Internal | Tiled | 49,273 | 5.19 | 3.66 | 18.70 | 1.53 | 29.09 | 1.76× |

Most savings came after the first solve. Each tiled sweep built its ordering
once and used the previous solution at all nine later positions. Tiled
post-processing took longer. These times include the combined effects of
meshing and native solver optimizations. They do not measure the effect of
sector reduction alone.

The following percentages divide the maximum absolute difference across
matched samples by the largest absolute conventional value for each quantity.

| Quantity | External | Internal |
|---|---:|---:|
| Direct circuit linkage | 0.093% | 0.059% |
| Fitted coil linkage | 0.098% | 0.062% |
| Raw cogging torque | 5.08% (0.552 N·m) | 1.31% (0.478 N·m) |
| Fitted cogging torque | 5.24% | 1.22% |
| Air-gap flux density | 2.74% | 1.66% |
| Peak tooth flux density | 5.77% | 0.70% |
| Per-pole radial force | 0.353% | 0.052% |

The two meshes selected identical peak linkage positions in each fixture.
The triangulations differ, and the torque and local field samples are more
sensitive than linkage. Check convergence with mesh refinement and finer
angular sampling before using these values for a design decision. The
real-solver tests bound differences on these fixtures only. They impose
no timing threshold.

## Reproduce the comparison

Set up RNFoundry and the matching XFEMM MATLAB or Octave bindings. From
this toolbox directory, with `MOXUNIT_PATH` pointing at the [pinned test
dependency](tests/README.md), run

```matlab
addpath('ci')
setup_test_paths(getenv('MOXUNIT_PATH'));
external = benchmarkTiledMagneticSweep(makeTiledSweepMachine('external'),10,2);
internal = benchmarkTiledMagneticSweep(makeTiledSweepMachine('internal'),10,2);
disp(external.Speedup)
disp(external.Error)
```

Each repetition creates fresh sessions in alternating order. Columns of
`conventional.Times` and `tiled.Times` give setup, first solve, sum of subsequent
solves, post-processing and end-to-end seconds. The first solve includes
deferred meshing. The total includes session cleanup and excludes fitting.
Speedup divides median conventional time by median tiled time.
The benchmark retains `report.sliding` as an alias for `report.conventional`.
The last pair supplies the raw and fitted values, maximum absolute
differences and RMS differences. Fitted waveforms use 201 common samples
over two pole pitches without phase or sign adjustments. Check
`SameSlotPositions` before interpreting slot-wise errors for a different
winding. Different slot counts require a common physical comparison domain.

To check explicit domains, automatic closed-ring fallback and the two
real-solver comparisons after setup, use

```matlab
setenv('RNFOUNDRY_RUN_FEA_TESTS','1')
for name = {'sweep_domains','tiled_closed_ring','tiled_magnetic_sweep'}
    ok = run_fea_tests(getenv('MOXUNIT_PATH'), ...
        fullfile(pwd,'test-results',[name{1} '.xml']), ...
        fullfile(pwd,'tests','fea','radial_slotted',['test_' name{1} '.m']));
    assert(isequal(ok,true));
end
```

### Angular resolution

Both mesh strategies accept `CoggingIntervalsPerCycle`. See the
[spatial analysis guide](SPATIAL_ANALYSIS.md) for endpoint conventions,
order limits, raw diagnostics and independent angular and mesh refinement.
