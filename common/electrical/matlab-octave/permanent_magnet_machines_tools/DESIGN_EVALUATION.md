# Radial-slotted design evaluation

## 4A. From a chromosome to operating results

The reference evaluator runs every requested operating point without
screening. It owns no XFEMM sessions and leaves the candidate, machine and
prepared values unchanged. This example uses the native test materials and
a small diagnostic sweep. Set up RNFoundry, the winding layout MEX and
XFEMM session interfaces as in [the test guide](tests/README.md).

```matlab
x = [.32;.8;.2;.1;.5;.002;.1;2;.8;.7;.6;.4;.05;5.2;.025;.7];
space = rnfoundry.em.optim.RadialSlottedDesignSpace(struct('ArmatureType','external'));
fixture = makeTiledSweepMachine('external');
data = fixture.toLegacyStruct();
opts.BuildData = struct('MagFEASimMaterials',data.MagFEASimMaterials);
opts.Preparation = struct('IncludeLosses',false, ...
    'Magnetic',struct('MeshStrategy','tiled','NPositions',10));
q(1).LoadSource = 'candidate';
q(1).Scenario = struct('Time',linspace(0,.3,1801),'Speed',30);
q(1).Analysis = struct('TimeWindow',[.1 .3]);
q(2) = q(1);
q(2).Scenario.Speed = -20;
q(1).Weight = 3;
q(2).Weight = 1;
ev = rnfoundry.em.optim.DesignEvaluator(q,opts);
e = ev.evaluate(space,x);
if ~e.Valid, error('%s at %s',e.Failure.Message,e.Stage); end
watts = e.Duty.MeanPower.Terminal;
```

The load policy is required on **each** point.

| LoadSource | Interpretation |
|---|---|
| candidate | Apply the design-space RlVRp or LoadResistance. Optional scenario LoadInductance or LgVLc is in series. Competing resistances, sources and rectifiers are rejected. |
| scenario | Supply an explicit circuit in Scenario. Zero resistance is a short. A voltage callback or averaged rectifier replaces the passive circuit. |
| open | Explicitly request open circuit. No load parameters are allowed. |

Use `ev.evaluatePrepared(p)` for an existing prepared model with scenario
or open loads. This skips construction and preparation. The model supplies
loss availability. For new candidates the default is loss-enabled preparation.
An omitted Scenario.IncludeLosses follows availability. Disabled loss fits
in the example exclude core and external-field winding losses. Copper
loss remains active. Use material-specific densities and core coefficients
for economic studies. Check the [preparation assumptions](OFFLINE_PREPARATION.md).

Each point starts from its own initial state. For continuous transients
use one sampled speed history or coupled shaft scenario. Without Weight,
the report combines net energies over the sum of the analysed durations.
Otherwise supply positive time weights on all points. They are normalised
to shares. Keep machine count constant within a profile. Only power
channels available at every point appear in Duty. A DC objective therefore
needs a rectifier at every point.

Analysis accepts [the reporting controls](SPATIAL_ANALYSIS.md). An omitted
window means the full requested interval. Evaluate checks every point
before FEA where possible, resolves ratios and checks the complete circuit
after preparation, then integrates each scenario. It never invokes a load
callback to validate an input. Material names must be nonempty. Library
lookup and native mesh feasibility still require XFEMM.

- Chromosome, Decoded, Candidate and Repair.Applied retain the before and
  after values for the primary adjusted variables in actual execution order.
  Derived radii and ratios remain available on the repaired candidate.
- Options and Points describe the inputs. Provenance retains the native
  observations' solver and domain metadata. Prepared and Intrinsic are
  shared. Runs(k) holds Resolved, Events, FinalState and Summary. KeepRaw
  retains the raw FEA observations and KeepHistories retains the full ODE
  outputs. Both default to false. Summaries themselves include time series.
- Check Valid before consuming results. Stage, PointIndex and Failure
  (Kind, Identifier, Message, Stack) distinguish construction, validation,
  missing dependencies, preparation, simulation, early termination and
  reporting problems. A solver event ending the run early invalidates the
  evaluation even if the chosen window has already elapsed. Successful
  earlier runs are retained for diagnosis. Constructor errors throw.
- Inspect Summary.StorageChange and Residual before interpreting efficiency.
  MaxEnergyResidual optionally limits each absolute balance residual in J
  per point. The default Inf still rejects nonfinite results. Refine output
  times and solver tolerances before setting a limit. Windows with net
  storage changes may describe transients even with small balance errors.

## 4B. Rescoring and interpreting the result

Scoring takes an evaluation or a compact, versioned record. The record
contains numeric measurements, units implied by the schema, duty shares,
source resolution, windows, residuals and one-stack mass properties. It
has no solver or controller handles. Use this form for portable MAT files.
Keep the full evaluation separately if you need to audit or repeat a solve.

```matlab
xscore = rnfoundry.em.optim.scoreInputs(e);
save('point.mat','xscore','-v7');
o = struct('Objective','MaximiseExport','Boundary','AC');
o.Limits = struct('max_JCoilRms',5e6,'min_Efficiency',.8);
export = rnfoundry.em.optim.score(xscore,o);
o.Objective = 'CostPerWatt';
o.Prices = struct('Copper',10,'Magnet',65,'FieldIron',2,'ArmatureIron',3);
economic = rnfoundry.em.optim.score(xscore,o);
disp(economic.Penalties)
```

Prices and limits here are illustrative. The example turns off some losses.
Use loss-enabled preparation for efficiency decisions. Simulation, material
selection, economic assumptions and mesh convergence all affect rankings.

### Objectives

Minimise Total. A valid result has a finite BaseScore and zero or more
Penalties. Valid says that every requested measurement was available.
Feasible says that no requested bound was violated. It cannot establish
mechanical feasibility. A violated constraint can have a finite score.
Missing data or failed evaluation gives Valid=false, Total=Inf and Reason.
Invalid settings such as unsupported objectives or conflicting limits
raise input errors.

Boundary is mandatory. AC uses the time-weighted net terminal power and
DC uses net bridge power after conduction loss. Import is negative.
Efficiency divides selected export by net mechanical input over the same
duty shares. It is unavailable outside generation. Storage release can
give a transient ratio above one. Inspect the energy balances.

| Objective | Base score before optional positive Scale (default 1) |
| --- | --- |
| MaximiseExport | Negative signed export in W |
| Cost | Active material plus fixed cost in one currency |
| CostPerWatt | Cost divided by net exported W |
| LevelisedCost | Annualised cost divided by estimated annual kWh |

Both ratios reject nonpositive net export. Cost objectives require
nonnegative unit prices per kg for Copper, Magnet, FieldIron and
ArmatureIron. Each component is priced afresh from one-stack mass ×
NStages × NoOfMachines. Optional Prices.FixedCost is added once for the
whole system. Support and epoxy costs are excluded and marked as such.
Cost reports density sources. No thermal or structural sizing is inferred.

LevelisedCost requires Finance.DiscountRate (nonnegative fraction),
ProjectYears (positive) and CapacityFactor in (0,1]. Annual capital
recovery is rate / (1 − (1 + rate)^−years), with the zero-rate limit
1 / years. Annual energy uses 8760 hours × capacity factor × mean export
in kW. If downtime already appears in duty shares, take care to avoid
counting it twice. Operating costs and farm sizing are outside this model.

### Limits and numerical support

Use Limits.max_NAME or Limits.min_NAME for a scalar bound, or
Limits.target_NAME = [centre fractionalWidth] for a single symmetric band.
A scalar target defaults to 10% full width (±5%). Use explicit bounds
around zero. A target and separate bounds on the same metric conflict.
Append _penfactor to any limit key to supply a scalar linear coefficient
or [linear quadratic]. All coefficients must be nonnegative.

| Metrics in scoring order | Units and reduction |
| --- | --- |
| JCoilRms, JCoilPeak | Per-branch copper current density in A/m² |
| IPhaseRms, IPhasePeak | Phase current in A |
| EMFPhasePeak, EMFPhaseRms, VoltageGenTerminalPhaseRms, VoltageGenTerminalPhasePeak | Phase V. Terminal values include the full inductive drop |
| PowerLoadMean, ExportPower | Duty mean W. The first is passive resistor heating only |
| PowerFactor, ApparentPower, NonactivePower | Signed true PF, VA and nonactive magnitude in VA at the AC terminals |
| FundamentalReactivePower | Local aggregate fundamental var per electrical cycle |
| VoltagePercentTHD, CurrentPercentTHD | Band-limited per-phase distortion in percent |
| RotorMass, StatorMass, TotalMass | Field, armature and combined active kg across all copies |
| Efficiency | Duty export / duty mechanical input |
| TorqueRippleFactor, TorquePeak | Electromagnetic peak-to-peak / absolute mean, and absolute peak total shaft torque (N m) |
| CoggingTorquePeak, ArmatureToothFluxDensityPeak | Absolute peak fitted skewed cogging in N m for one stack and observed no-load peak tooth field in T |

Unless identified as a duty or design quantity, upper and lower bounds
use the largest and smallest readings respectively across phases, cycles
and points. Missing values invalidate the requested constraint, including
undefined PF at open circuit. Fundamental Q and THD require complete,
resolved, quasi-steady electrical cycles and sweep support for the
requested electrical order. THD also needs a common order band, order
two or higher, and a nonzero fundamental. The speed test alone cannot
rule out amplitude modulation. Time-weighted export remains usable
independently of these spectral constraints.

CoggingTorquePeak uses the intrinsic skewed fit over both poles. It is
independent of operating speed and never added to shaft torque. The
RequiredCoggingOrder option defaults to five. An undersampled sweep makes
that metric unavailable. Change the requested order deliberately or
increase Preparation.Magnetic.CoggingIntervalsPerCycle. The example's
ten positions cannot resolve fifth-order cogging. Passing a sampling check
does not prove peak accuracy. Compare mesh and angle refinements for
both torque and tooth B before using tight limits.

### Legacy comparisons

The legacy upper and lower penalties are zero at the threshold. Outside
a bound the default contribution jumps to at least the penalty base.
With violation magnitude d and limit L, set r = 1 + d / abs(L) and add
base × (linear × r + (quadratic × r)²). At zero limit the normalising
denominator is one in the metric's units. The base is the absolute scaled
objective, falling back to one at zero. PF and THD use unit base. The
default factors are [1 0]. Each term reports the controlling value, limit,
unit, factors, violation and contribution. A target expands to two bounds
once. Structural and unsupported constraints are rejected.

The compatibility names maxAllowedJrms, maxAllowedJpeak, maxAllowedEMFpeak,
maxAllowedRMSEMF, minAllowedRMSEMF, minPowerLoadMean, maxPowerLoadMean,
minAllowedPowerFactor, maxAllowedRotorMass and maxAllowedStatorMass
are translated before scoring. Their PenFactor suffix is recognised.
The old rotor and stator mass names default to [10 10]. Use the canonical
limit names for new designs. Conflicting aliases are errors.

The regression suite holds measurement definitions fixed to compare
the legacy score and the ranking of a synthetic population. Other tests
isolate intentional changes. Material costs cannot accumulate on rescore.
Old current-density aliases apply on the first call. Physical terminal
voltage replaces the resistive-only estimate. Signed export, dissipation
and storage are distinct. The ripple constraint uses measured torque
without division by instantaneous speed. These changes can alter rankings.
No automatic pre-screening or optimiser driver is included.
