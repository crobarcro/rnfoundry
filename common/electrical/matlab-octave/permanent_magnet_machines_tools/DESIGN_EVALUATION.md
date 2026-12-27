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
