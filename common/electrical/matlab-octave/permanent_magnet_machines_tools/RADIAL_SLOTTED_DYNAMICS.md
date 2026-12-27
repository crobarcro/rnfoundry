# Radial-slotted dynamic simulation

[Prepare the machine](OFFLINE_PREPARATION.md) once, then reuse the same
value for several shaft and circuit scenarios. There is no FEA in the
ODE or the output calculation. Time is in seconds. Angle and speed are
mechanical radians and radians per second.

```matlab
p = rnfoundry.em.rotary.radial.prepare(machine);
s = struct('Time',linspace(0,.05,501),'Speed',30,'RlVRp',2,'LgVLc',.25);
r = rnfoundry.em.rotary.radial.simulate(p,s);
plot(r.Time,r.PhaseCurrent)
xlabel('Time (s)')
ylabel('Phase current (A)')

shaft = rmfield(s,'Speed');
shaft.AppliedTorque = @(t,theta,omega) 5;
shaft.InitialSpeed = 30;
shaft.AdditionalInertia = .05;
shaft.Damping = .01;
run = rnfoundry.em.rotary.radial.RadialSlottedSimulation(p,shaft);
[derivative,initial] = run.evaluate(0,run.InitialState);
loaded = run.run();
```

## Shaft and electrical scenarios

- Supply a strictly increasing `Time` vector and exactly one motion input.
  `Speed` may be constant or sampled at each time. Sampled motion follows
  `simsetup_ROTARY` by integrating with the trapezoidal rule and fitting
  separate PCHIP histories to speed and angle. The two curves agree at
  the supplied samples but their derivatives can differ between samples.
  `InitialAngle` defaults to zero at the first time.
- `AppliedTorque` in N m may be constant or a function of time, angle and
  speed. `InitialSpeed`, `AdditionalInertia` in kg m² and viscous `Damping`
  in N m s/rad default to zero. The shaft equation uses the prepared
  field inertia of every stage and machine plus additional inertia.
  Acceleration equals (machine torque + applied torque − damping × speed)
  divided by that inertia. This is an angular model. The old
  `appliedtorqueode_ROTARY` routes the load through a linear force and
  rotor mass. Coupled validation uses a known angular transient and
  power balance.
- Omitting an electrical load gives open circuit. Set `LoadResistance=0`
  for a short circuit. The per-phase series passive load accepts resistance
  in Ω and inductance in H, or `RlVRp` and `LgVLc` as multiples of the
  reference phase resistance and d-axis phase self inductance respectively.
  The machine matrix retains the legacy positive off-diagonal mutual
  inductance. The q-axis observations remain available in `p.Circuit`.
- For a voltage-driven circuit, supply `TerminalVoltage` as a vector or
  a function of time, angle, speed and a column of phase currents. Return
  one voltage per phase. Positive current delivers power to the terminals.
  Functions should be deterministic since the solver can retry steps and
  the result pass evaluates the outputs again.
- `InitialCurrent` defaults to one zero per phase. `FieldDirection` is
  +1 by default, or −1 to reverse the relative motion in the electrical
  calculation. `NoOfMachines` defaults to one. The model assumes identical
  stages with the same per-stage electrical operating point on one shaft.
- `Temperature` and `TemperatureBase` default to 20 °C, `AlphaResistivity`
  to 0.00393/K. Supply values appropriate for the conductor.
  `SkinEffect=true` applies the legacy round-wire resistance correction
  at electrical frequency. Standstill uses DC resistance. These are
  fixed-temperature scenarios, without thermal feedback.
- `IncludeLosses` defaults to true. Set it to false if the preparation
  omitted the fits. This disables core and external-field winding losses.
  Resistive losses still follow the phase resistance. The rotary core
  model uses the 0.001 rad/s low-speed transition in `corelossfcn_AM`.
  The separate offline `Core.evaluate` follows `lossforces_AM` at 0.01 rad/s.

## Active rectifier

The averaged three-phase bridge is a third electrical choice, exclusive
with passive loads and voltage inputs. Use `FieldDirection=1`. The example
uses a 48 V bus, 20 mΩ on-state resistance, explicit d/q PI gains and
a constant current reference. Tune the gains and time step for your plant.

```matlab
bridge = rnfoundry.em.rotary.ActiveRectifier(48,.02,[2 3],[5 6],[0 1]);
s = struct('Time',linspace(0,.01,201),'Speed',3,'Rectifier',bridge);
s.ODEOptions = odeset('MaxStep',1e-5);
r = rnfoundry.em.rotary.radial.simulate(p,s);
plot(r.Time,r.Rectifier.CurrentDQ)
```

The fifth constructor argument also accepts a function of time, angle and
speed returning [Id Iq]. An optional sixth argument holds duty and error
integration at zero through the specified enable time. Without it control
starts immediately. The two current-error integrals are continuous ODE
states with optional `InitialIntegral` in A s. Trial evaluations leave
those states unchanged. The controller follows the phase-domain legacy
active rectifier's d-axis transformation at electrical angle + π,
cyclic inductance, feed-forward voltages, ±Vdc/2 PI clamps and final
phase-voltage rescaling to Vdc. Integrating the PI state with the ODE
changes the time discretisation relative to legacy mutable PID handles.
This implementation uses explicit gains with no automatic tuning,
derivative action, anti-windup, switching ripple or DC bus dynamics.

## Results and lifecycle

`Solver` defaults to `@ode45` for the portable reference runs. For stiff
circuits, select `@ode15s`, the legacy generic solver default.
Use `ODEOptions=odeset(...)` for tolerances,
step size, events or output functions. Defaults are relative tolerance
1e-6 and absolute tolerance 1e-9. Provide more than two times for sampled
output. A two-element interval uses the solver's own grid. Check
`ReachedEnd` after an early stop. With an Events function the solver must
also return event times, states and indices. These appear in `Events.Time`,
`Events.State` and `Events.Index`. For rapidly varying EMF or controls,
check step convergence separately from the requested output spacing.
The state order for `evaluate` and `FinalState` is phase currents, then
angle and speed for coupled motion, then the two integrals for a rectifier.

Each history has one row per output time. The main fields are

| Result | Units and meaning |
|---|---|
| `Time`, `Angle`, `Speed` | s, rad, rad/s |
| `PhaseCurrent`, `CoilCurrent`, `CurrentDerivative` | A per phase, A per parallel branch, phase A/s |
| `FluxGradient`, `EMF`, `TerminalVoltage` | Coil linkage derivative per mechanical radian of relative motion, V per phase, V per phase |
| `PhaseResistance` | Ω, common to all phases |
| `Torque.Electromagnetic`, `CoreLoss`, `WindingLoss`, `Total` | N m summed over stages and machines. Total is the sum of these first three terms |
| `Torque.Cogging` | Raw fitted cogging in N m. As in `torquefcn_RADIAL_SLOTTED`, this diagnostic is excluded from total torque and acceleration |
| `Torque.Applied`, `Damping`, `Net`, `Acceleration` | Coupled runs add the signed torque contributions, their sum with Total, and top-level acceleration in rad/s² |
| `Power.Converted`, `Copper`, `Terminal`, `CoreLoss`, `WindingLoss` | W over all copies. Converted equals −electromagnetic torque × speed. The electrical balance also includes the rate of change of stored magnetic energy |
| `Rectifier`, `Power.Conduction`, `Power.DC` | d/q current, reference, error, integral and voltage request, bridge voltages and duty, resistive bridge loss and signed DC power |

The linkage fit is open-circuit and the inductance matrix is constant.
Loaded saturation, eccentric rotor motion and radial mechanical dynamics
are outside this model. The optional [stationary gap-force curve](ANNULAR_GAP_FORCE.md)
can coexist with the simulation and has no effect on shaft torque.

## Operating reports

The optional second output of `simulate` is the operating report. Use
`rnfoundry.em.analysis.summarise(prepared,scenario,result,options)` to
reanalyse a saved run. The [analysis guide](SPATIAL_ANALYSIS.md) covers
time windows, energy balances, terminal voltage, phase references,
variable speed, reversals and the limits of fundamental P/Q estimates.
