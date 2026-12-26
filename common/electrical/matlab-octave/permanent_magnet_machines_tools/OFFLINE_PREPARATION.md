# Radial-slotted offline preparation

## Prepare one machine (2G)

Start with a resolved `rnfoundry.em.rotary.radial.SlottedPMMachine` and
a working XFEMM session installation. This example selects a tiled angular
sweep. Omit the second argument for conventional meshing.

```matlab
options.Magnetic = struct('MeshStrategy','tiled','NPositions',10);
[prepared,raw] = rnfoundry.em.rotary.radial.prepare(machine,options);
x = linspace(0,2,201);  % pole spans
flux = prepared.Magnetic.FluxLinkageModel.evaluate(x);
torque = prepared.Magnetic.CoggingTorqueModel.evaluate(x);
coreWatts = prepared.Losses.Core.evaluate(x,100);  % mechanical rad/s
phaseR = prepared.Circuit.ReferenceDCPhaseResistance;
```

`raw.Magnetic` retains observations and provenance for the one angular
sweep. Its magnetic fits, losses, mass and diagnostics share those samples.
`raw.Inductance` contains the two additional stationary solves. The returned
values retain no solver sessions. The machine remains unchanged.
Reuse the prepared value for [dynamic simulations](RADIAL_SLOTTED_DYNAMICS.md).

| Option | Default | Effect |
|---|---|---|
| `Magnetic` | `struct()` | [Angular sweep settings](TILED_MAGNETIC_SWEEP.md), including region sizes shared with the stationary solves |
| `NSkewPositions` | `10` | Positive integer number of axial sections in the magnetic fits |
| `IncludeLosses` | `true` | Collect core fields and fit both losses. Set to `false` to omit the fits and their constrained solver dependency |
| `GapForce` | `[]` | Leave both gap-force sections empty. A scalar options struct enables the [full-ring force sweep](ANNULAR_GAP_FORCE.md) with its own mesh and motion settings |

For raw core fields without loss fitting, set `IncludeLosses=false` and
`Magnetic.CollectCoreField=true`. To run just an open-circuit study on
a winding without a valid phase excitation sector, use
`runRadialSlottedMagneticSweep` directly.

## Coil areas and linkage (Issue #5)

`CoilGeometry.PackArea` is the smallest usable layer area for winding
packing. The field solver ordinarily models the whole uninsulated slot.
`coilRegionAreas(machine,drawInsulation)` gives physical areas in drawing
label order. Each side's integrated vector potential is normalised by
its own analytic area before linkage fitting. The raw `CoilArea` (first
layer) and `SlotVectorPotential.MeasuredLayerAreas` are retained for
diagnostics. Changing them leaves the fitted linkage unchanged.

The bounded XFEMM area tests also cover two curved slot bases with
`tcb/tc` equal to 0.51 and 0.60, with and without insulation for both
armature orientations. The largest observed relative difference for those
eight drawings was 0.058% in Octave 9.4, within the existing 0.1% bound.

## Inductance and reference resistance (2D)

`runRadialSlottedInductance(machine,regionSettings)` uses two conventional
stationary drawings in separate sessions. It replaces magnets with air,
excites phase one at 100 kA/m² over the first analytic uninsulated region
and records both linkage signs. The positions in pole spans are the half
coil pitch minus 0.5 and 0.25. This reproduces the legacy position convention.
The legacy inductance drawing uses ordinary radial partitions even at pitch
one. Main magnetic sweeps retain their own SplitSlot convention.

When the basic excitation domain fills the machine, the stationary
drawing marks the bore as a hole and meshes the entire air gap. Two-pole
tests check successful d/q solves for both orientations. The numerical
file-solver comparison below covers the 12-pole sector cases.

The signed layout must repeat exactly on the basic winding domain with
complete, equally populated phases. No symmetry is inferred from open-circuit
data. Keep this excitation separate from the zero-current angular sweep.
Pass the raw result to `prepared.withInductance(raw)` or use
`prepareRadialSlottedCircuit(machine,raw)` independently.

Raw self and mutual inductances (H) are the legacy modelled circuit
linkage/current and absolute adjacent linkage/current. Legacy calls these
coil values even when the drawn circuit represents multiple series coils.
The prepared axis fields Self and Mutual retain those values. PhaseSelf
and PhaseMutual apply the **legacy** coils-per-branch / parallel-branches
multiplier to them. MeanCoilSelf and MeanCoilMutual divide the raw values
by the modelled coils per phase for comparison. These means include coupling
and do not measure an isolated single coil. Resistances (Ω) come from wire
resistivity, copper area, mean turn length and branch topology.

The inductance regression uses both makeTiledSweepMachine geometries and
default mesh settings. Its reference was generated with Octave 9.4, XFEMM
#188, slottedLfemmprob_radial with the same excitation and region sizes,
analyse_mfemm, circuitRL('1') and getcircuitprops('2'). The independent
file solver and the session remesh differently. The largest observed relative
change in the eight values was 0.155% (internal d self). The 0.2% limit is
specific to these fixtures. It does not establish accuracy for the small
d/q difference. Analytic excitation area holds the specified current fixed
across mesh refinements. Legacy using a measured area may excite at a
slightly different current.

## Loss preparation (2E)

For a standalone sweep set `CollectCoreField=true`. This adds smoothed
armature element-centroid fields and element volumes without another solve.
Rows are elements and columns are positions. The legacy Bx and By names
denote global y and x respectively. The planar out-of-plane component is
zero. Storage grows with elements times samples, so the standalone default
is off. Use `prepared.withLosses(sweep)` after magnetic fitting.

Core and WindingExternalFieldEddyCurrentLossModel each expose
`evaluate(position,speed)` in W for one machine including stages. Supply
pole spans and mechanical rad/s as scalars or matching vectors. Core also
returns hysteresis, classical eddy and excess terms. The total takes the
absolute value of the sum, with the 0.01 rad/s smoothing threshold of
lossforces_AM. The historical phase offsets and CoilsPerPhase multiplier
are preserved. Core volumes are normalised by the actual pole count of the
drawn domain, generalising the legacy two-pole divisor for larger domains.
Verify larger domains separately before using them for design decisions.

Supply Armature.IronMaterial.CoreLoss with kh, kc, ke, beta or use the
legacy M-36 26-gauge as-sheared fit. Check that assumption for your steel.
The winding model uses half the combined active length for each side and
the corresponding drawn area. It excludes DC, skin and proximity effects.
The constrained SLM fit needs lsqlin (MATLAB Optimization Toolbox or Octave
optim) or RNFoundry mlsei and its MEX. The native loss comparison runs
finfun_RADIAL_SLOTTED and lossforces_AM on the same field samples with
matched analytic area. The separate raw comparisons use independent
conventional sessions for both armature orientations.

## Mass and diagnostics (2F)

`prepared.withProperties(sweep)` adds single-stack volumes (m³), masses
(kg), hollow-cylinder field inertia (kg m²) and open-circuit diagnostics.
Set Density (kg/m³) on the component material. A struct containing Name
and physical metadata can refer to a magnetic library material. Without
explicit density the legacy defaults apply (magnets 7500, iron 7800,
copper 8960). Each part reports DensitySource. Supports and epoxy retain
the legacy zero contributions. Armature iron uses the already scaled
whole-machine block area.

Peak B values are maxima over the sweep. Nominal force (N) and stress (Pa)
use the first-position projection in the modelled domain. A full ring can
cancel this resultant. It is neither a local tooth load nor the eccentric
force curve. The stored domain identifies this limitation.
