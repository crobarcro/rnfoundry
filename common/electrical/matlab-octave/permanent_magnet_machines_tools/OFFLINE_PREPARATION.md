# Radial-slotted offline preparation

## Inductance and reference resistance (2D)

`runRadialSlottedInductance(machine,regionSettings)` uses two conventional
stationary drawings in separate sessions. It replaces magnets with air,
excites phase one at 100 kA/m² over the first analytic uninsulated region
and records both linkage signs. The positions in pole spans are the half
coil pitch minus 0.5 and 0.25. This reproduces the legacy position convention.
The legacy inductance drawing uses ordinary radial partitions even at pitch
one. Main magnetic sweeps retain their own SplitSlot convention.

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
