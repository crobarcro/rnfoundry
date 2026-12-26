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
