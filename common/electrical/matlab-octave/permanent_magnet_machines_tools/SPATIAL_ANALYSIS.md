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

## 3A. Reporting a variable-speed run

```matlab
% p includes a prepared circuit. Speed may also be a vector on Time.
s = struct('Time',linspace(0,.2,2001),'Speed',30,'LoadResistance',.4, ...
           'LoadInductance',.004,'IncludeLosses',false);
r = rnfoundry.em.rotary.radial.simulate(p,s);
opts = struct('TimeWindow',[.02 .2],'MaximumOrder',5,'SamplesPerCycle',128);
a = rnfoundry.em.analysis.summarise(p,s,r,opts);
netWatts = a.Terminal.ActivePower;
netJoules = a.Energy.Terminal.Net;
cycles = a.ElectricalCycles.Cycles;
```

Alternatively request `[r,a] = rnfoundry.em.rotary.radial.simulate(p,s,opts)`.
Use the same prepared model and original scenario with saved observations.
Reporting evaluates no load or controller callbacks and runs no new solves.
It needs at least two distinct recorded times. By default it uses the whole
record, including startup, stops and incomplete cycles. ReachedEnd flags
early termination. An explicit window must fit within the actual record.
Its boundary samples are linearly interpolated. Order limits retain the
original sampling gaps across those boundaries. Use more output points
and tighter ODE tolerances to check sensitivity, especially at switching
edges, current peaks, reversals and event boundaries.

### Power and energy

* Current is positive out of the machine. Terminal.ActivePower (W) is
  net exported energy divided by duration. This is the generator objective
  at the AC terminals. For a DC export objective use MeanPower.DC.
  MeanPower.LoadResistive measures heating in the external resistor.
* Time means and RMS use trapezoidal integration on recorded timestamps.
  EMF, TerminalVoltage, PhaseCurrent, CoilCurrent and CurrentDensity retain
  per-phase columns (V, A or A/m²). Phase quantities refer to one stage.
  Power, energies and shaft torque include Copies = NStages × NoOfMachines
  as applicable to the simulation. The raw cogging diagnostic is unscaled.
* For each power history, Energy gives Net and the magnitudes Exported
  and Imported (J). The latter split sign changes by linear interpolation
  of power. Positive direction depends on the named boundary. For losses
  positive means dissipation. MechanicalInput = −Total × shaft speed.
  Applied is drive power and Damping is signed, normally negative.
* Voltage.Residual checks EMF − R i − L di/dt − terminal voltage using
  the full machine matrix including mutual terms. For a passive series
  load the terminal voltage is Rload i + Lload di/dt. StoredEnergy uses
  ½ iᵀ L i and ½ J ω². StorageChange is end minus start.
* Residual fields are in joules. Machine checks converted energy less
  copper loss, terminal output and machine storage change. Load checks
  terminal output less resistor loss and load storage change. Rectifier
  checks terminal less conduction and DC. Conversion checks shaft input
  less converted energy and both magnetic loss channels. Shaft checks
  applied plus damping less shaft input and kinetic storage change.
  Inapplicable boundaries are absent. Residuals include quadrature error.
* GeneratorEfficiency is net terminal energy divided by positive net
  shaft input, NaN outside generating operation. Transient release of
  stored energy can raise this ratio above one. Inspect StorageChange
  before comparing efficiencies over different windows.

`analysis.terminalPower(t,v,i,copies)` also works on standalone records.
The collective apparent power S (VA) is Copies × norm(Vrms) × norm(Irms).
PowerFactor is signed P/S (NaN at zero S). NonactivePower is
√max(0,S² − P²) and includes distortion and imbalance. For three phases
the power-invariant Clarke transform gives AlphaBetaPower plus
ZeroSequencePower equal to instantaneous terminal power, and
InstantaneousImaginaryPower = Copies × (vβ iα − vα iβ). This q is positive
for balanced lagging abc current and reverses with phase sequence.
Neither nonactive power nor instantaneous q defines a unique reactive
power for an arbitrary transient.

### Phase, cycles and orders

Motion stores each pitch's unwrapped Phase, signed Rate, Frequency in Hz
and Direction. FluxLookupPoleSpans is the position before adding each
coil offset. ReferenceSlotSweepPoleSpans converts that position using
the virtual first slot. CoggingLookupPoleSpans reproduces the simulation's
separate shaft reference. Choose the physical origin explicitly when
comparing measured and simulated teeth.

`analysis.trackOrders(t,phase,rate,y,opts)` takes unwrapped radians, signed
rad/s and signal columns. Segments start at the first available sample
of each monotone run. They retain complete cycle count and fractional
remainder. Rest, changes of direction, and intervals inconsistent with
the reported direction interrupt a run. Gaps of a whole cycle or more
are excluded. Each cycle carries its time bounds, start phase, direction
and frequency magnitude. Negative travel uses increasing elapsed travel,
so the phasors retain the time ordering of lead and lag.

| Option | Default | Meaning |
| --- | --- | --- |
| MaximumOrder | 5 | Highest order requested in each named phase |
| SamplesPerCycle | 128 | Uniform angular samples, strictly more than twice MaximumOrder |
| MinimumRate | 0 | Absolute phase rate threshold in rad/s for each analysis |
| MaxSpeedVariation | 0.05 | Maximum within-cycle speed range divided by mean travel rate for quasi-steady interpretation |

A cycle touching the low-rate threshold or failing the original grid's
strict angular Nyquist limit returns NaN spectral estimates. No complete
cycle gives an empty Cycles array. Inspect Valid, Status, ExcludedIntervals
and per-cycle flags. An interpolated angular grid cannot repair aliasing.
For order H choose output intervals well below pitch / (2 H × peak speed)
for the smallest pitch of interest. Refine the solver step and recorded
grid independently. Time metrics remain available during standstill.

ElectricalCycles contains local time-weighted active power, apparent power
and true PF. Its angle-domain phasors use uniform travel, linear interpolation
and a DFT without the repeated endpoint. Rows are positive orders, columns
are voltages then currents. FundamentalActivePower and
FundamentalReactivePower are the real and imaginary parts of
Copies × sum(V₁ conj(I₁)) using RMS phasors. DisplacementFactor is the cosine
of this aggregate angle. THD is the RMS ratio of orders 2 through MaximumOrder
to order 1 per phase. Undefined ratios are NaN. With varying speed and
amplitude these quantities describe local spatial orders. QuasiSteady
only screens speed variation and sampling. Always use the time integral
for energy, including in a speed ramp.

Torque reports time statistics, peak-to-peak, RMS deviation, ripple factor
(peak-to-peak / absolute mean) and signed work ∫ T dθ per component.
Cogging work is diagnostic and never added to Total or a balance.
Orders.Mechanical, Electrical and Cogging track electromagnetic, total and
cogging torque separately. Cogging.Valid requires both operating samples
and raw sweep resolution. OperatingResolved and SweepResolved distinguish
the two limitations. A cycle's own Valid concerns its operating grid only.

### Legacy comparison

Legacy retains the phase with greatest peak current, the old EMF − iR
estimate (including the linear resistance indexing in odeelectricalresults),
resistive load energy and the speed-normalised electromagnetic torque
ripple with zero at standstill. Use TerminalVoltage.RMS for physical
terminal voltage. In the regression fixture at 30 rad/s, over the first
4 ms with 0.4 Ω and 4 mH, one machine exports about 7.52 mJ. The resistor
absorbs 1.83 mJ and the inductor stores 5.70 mJ (rounded independently).
The peak-current phase's legacy voltage is 3.00 V RMS and its terminal
voltage is 1.59 V RMS on those same samples. The global legacy routines
remain available for regression comparisons.
