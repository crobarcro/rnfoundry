# Shared classdef unit tests

These deterministic MOxUnit tests are the compiler- and solver-free test tier.
They do not run FEMM, build `mexmPhaseWL`, or invoke the legacy winding-layout
generator. The same test files run under MATLAB and GNU Octave.

CI checks out MOxUnit commit
`39de87844cccf33c79283c881e221a97207a9b83`. To run locally, check out that
revision and either pass its path explicitly:

```matlab
addpath(fullfile(pwd, 'common', 'electrical', 'matlab-octave', ...
    'permanent_magnet_machines_tools', 'ci'));
run_unit_tests('/path/to/MOxUnit');
```

or set `MOXUNIT_PATH` to the checkout and call `run_unit_tests()`.
JUnit XML is written to `test-results/moxunit.xml` unless another output path
is supplied.

Test discovery is deliberately tiered: `run_unit_tests` discovers only
`tests/unit`, while fixtures and helpers are path dependencies rather than test
roots. Real solver tests live under `tests/fea` and are run separately with
`run_fea_tests` after setting `RNFOUNDRY_RUN_FEA_TESTS=1`; integration/native
code tests may use `tests/integration` in future without entering Tier 1.

The [tiled winding tests](unit/winding/test_tiled_winding_overrides.m) run
the standalone `Test_tiledwindingoverrides_RADIAL_SLOTTED` regression in
both shared jobs. They also cover the [layout and sector limitations](../TILED_WINDING_OVERRIDES.md)
without requiring an XFEMM installation.

[Automatic sector tests](unit/fea_infrastructure/test_tiled_sector.m) check
signed layer periodicity and the closed-ring fallback in the shared suite.
[Sweep option tests](unit/fea_infrastructure/test_magnetic_sweep_options.m)
check the `sliding` alias for `conventional` meshing, the shared
`SlidingMesh` motion strategy and the domain reduction policy.
[Gap-force tests](unit/gap_force/test_gap_force_models.m) check the
full-ring motion constraints. The [sweep guide](../TILED_MAGNETIC_SWEEP.md)
covers opt-in domain tests, conventional and tiled comparisons and timing.

## Radial-slotted offline preparation

The [preparation tests](unit/preparation) exercise the raw-to-prepared
transformations, value copies, units, validation and scaling in Tier 1.
Run `run_construction_tests()` separately for construction and repair
parity. This runner needs a C++ compiler if the legacy winding MEX is absent.

Internal-armature drawings use the input-checking submodule. From the
repository root run `git submodule update --init -- common/matlab-octave/matlab-octave-input-checking`.

After setting up RNFoundry (including the legacy paths for the reference
calculations), XFEMM and the [loss fitting dependencies](../OFFLINE_PREPARATION.md),
run the opt-in comparisons from the toolbox directory with MOXUNIT_PATH set.
In Octave load the optim package for lsqlin.

```matlab
addpath('ci');
setenv('RNFOUNDRY_RUN_FEA_TESTS','1');
for name = {'inductance_parity','loss_parity','offline_preparation'}
    file = fullfile(pwd,'tests','fea','radial_slotted',['test_' name{1} '.m']);
    ok = run_fea_tests([],fullfile(tempdir,[name{1} '.xml']),file);
    assert(isequal(ok,true));
end
```

The MATLAB native job runs both the area checks and `inductance_parity`.
This includes a short conventional sweep with core observations and loss
fits disabled. The separate loss and full preparation tests require the
constrained solver and remain opt-in.

The inductance fixture uses an independent file-solver baseline. The
integrated comparisons pass identical samples to legacy preparation to isolate
fitting and scaling differences. They cover conventional internal and tiled
external armatures, including a single layer without loss fits and a
fractional-slot double-layer tooth winding.

## Gap-force and dynamic checks

The shared suite includes [dynamics](unit/dynamics) with synthetic raw
samples, analytical RL and shaft responses, and independent legacy torque
and circuit equations. The native MATLAB job adds a loaded simulation to
`inductance_parity` and runs `annular_displacement` with XFEMM #189 or newer.

Use the same opt-in loop above with `gap_force_femmsession_parity` for the
long [nonlinear full-ring comparison](../ANNULAR_GAP_FORCE.md). With the
loss fitting dependencies, `offline_preparation` compares time histories
using the legacy circuit and torque paths. `prepared_annular_dynamics`
exercises a single [prepared machine](../RADIAL_SLOTTED_DYNAMICS.md) with
tiled rotation, eccentric force, losses and a coupled loaded shaft.

## Spatial and variable-motion analysis

The shared [analysis suite](unit/analysis) checks spatial registration,
angular resolution, asymmetric cogging, three-phase and distorted signals,
irregular time weights, speed ramps, direction and missing cycles.
The [simulation suite](unit/dynamics/test_radial_slotted_simulation.m)
compares identical histories with odeelectricalresults and tests energy
balances and reporting after a terminal event. The native inductance
fixture checks the report on a prepared machine. Run the opt-in
`tiled_magnetic_sweep` and `prepared_annular_dynamics` tests above for
angular refinement and loss-inclusive shaft reporting respectively.

## Design evaluation and scoring

The shared [optimisation tests](unit/optimisation) exercise prepared duty
profiles, failure reporting, MAT-file rescoring, legacy penalty thresholds,
economics and ranking. [Design evaluation](../DESIGN_EVALUATION.md) covers
the API and policy choices. The native MATLAB job runs
`test_design_evaluation.m` with the winding MEX and XFEMM. Use
`design_evaluation` in the native loop above with common/matlab-octave
on the path. The opt-in `prepared_annular_dynamics` fixture checks
loss-enabled reporting and evaluation on a coupled shaft.
