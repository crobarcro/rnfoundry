# Spatial sampling and operating results

## 2H. Position conventions

`p = rnfoundry.em.analysis.periodicities(machine)` returns named
SpatialPeriodicity values. Each exposes Pitch, Reference, phase(position)
(unwrapped radians), rate(speed) (signed rad/s) and frequency(speed)
(nonnegative Hz). Inputs are mechanical radians or metres and their rates.
The default reference is zero. To change it construct a SpatialPeriodicity
with the same pitch and a second argument in position units.

| Cycle | Pitch |
| --- | --- |
| Mechanical (rotary) | one revolution |
| Pole | PoleSpan |
| Electrical | two pole spans |
| Slot (slotted rotary) | 2π / slots |
| Cogging (slotted rotary) | 2π / lcm(poles, slots) |

Cogging depends on **relative magnet and tooth position**. For a 10-pole
24-slot machine the nominal 120 cogging cycles per revolution give 12
cycles per pole and 24 per electrical cycle. This assumes identical poles
and slots in a concentric machine. Eccentricity, slot differences, skew
and other asymmetries can change the observed content. Sector selection
still uses the complete model and excitation symmetry.

The raw sweep advances the field relative to the first slot centre.
Slot-A abscissa = sweep position − slot centre, all in pole spans.
Linkage lookup zero is shifted to a sampled absolute linkage maximum.
Use `prepared.Magnetic.sweepPosition(lookupPosition,slotCentre)` to add
both the stored peak offset and slot centre (default 0) back. This is an
unwrapped coordinate conversion. The legacy simulation samples linkage at
coilpos − FieldDirection × shaft angle / PoleSpan. It samples raw cogging
at shaft angle / PoleSpan. Do not apply a peak shift to the torque data
or assume phase A coincides with a specific physical slot without checking
the winding origin and direction.

## 2I. Choosing and checking a sweep

```matlab
o = struct('MeshStrategy','tiled','CoggingIntervalsPerCycle',8);
a = rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep(machine,o);
o.CoggingIntervalsPerCycle = 16;
b = rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep(machine,o);
delta = rnfoundry.em.analysis.compareSweeps(machine,a,b);
p = rnfoundry.em.rotary.radial.prepareRadialSlottedMagneticModel(machine,b);
spatial = rnfoundry.em.analysis.intrinsic(p);
```

Use the same sweep options inside prepare. NPositions defaults to 10 and
includes both endpoints of one pole. Specifying CoggingIntervalsPerCycle
(integer ≥ 3) raises this to at least 1 + intervals × cycles per pole.
For 12 poles and 36 slots, 8 intervals gives 25 observations. For 10 poles
and 24 slots it gives 97. A larger manual NPositions wins. These controls
affect the magnetic sweep only.

Provenance.Sampling uses the **largest actual angular step**. MaxCoggingOrder,
MaxPoleOrder and MaxElectricalOrder exclude the Nyquist bin. Zero means
even the fundamental lacks sampling support. These are upper bounds.
No interpolation, additional ODE samples or mesh setting recovers missing
angular information. Check angle refinement and then repeat with finer
region sizes at fixed angle, including the air-gap interface. Keep the
machine and origin identical. compareSweeps interpolates the candidate
onto the reference grid, reports changes in peak-to-peak and work, and
normalises maximum absolute errors by the reference peak (NaN at zero).
A single comparison cannot establish convergence.

Prepared Magnetic.RawCogging retains one-pole, **pre-skew** statistics
with spatial trapezoidal weighting. Work is in joules. EndMismatch is
signed. RepetitionRMS compares points one nominal pitch apart over their
overlap using linear interpolation (NaN with only one cycle). Spectrum
keeps DC and fractional cogging orders. No nominal folding is performed.
The intrinsic service also evaluates coil linkage, its derivative per
mechanical radian and fitted cogging over the complete two-pole lookup
after skew. Their means, RMS and extrema are uniform-angle estimates.
Fitted work covers two poles. Coefficients use the negative-exponent DFT,
amplitudes are signed DC then single-sided peaks. Linkage and cogging
have different origins as described above. The two-pole fit still assumes
periodic closure and inherits the legacy slot-A and linkage smoothing.
