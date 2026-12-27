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
