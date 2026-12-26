function result=simulate(prepared,scenario)
%SIMULATE Solve a radial-slotted machine scenario without further FEA.
% Supply Time (s) and either Speed (rad/s) or AppliedTorque (N m).
% No electrical load means open circuit. LoadResistance=0 shorts the phases.
% See RADIAL_SLOTTED_DYNAMICS.md for controls, state order and sign conventions.
problem=rnfoundry.em.rotary.radial.RadialSlottedSimulation(prepared,scenario);
result=problem.run();
end
