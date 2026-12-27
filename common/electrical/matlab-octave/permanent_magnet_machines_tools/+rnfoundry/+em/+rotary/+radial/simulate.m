function [result,report]=simulate(prepared,scenario,options)
%SIMULATE Solve a radial-slotted machine scenario without further FEA.
% Supply Time (s) and either Speed (rad/s) or AppliedTorque (N m).
% No electrical load means open circuit. LoadResistance=0 shorts the phases.
% Request a second output for a saved-history report. Optional third input
% sets its window and order controls (see SPATIAL_ANALYSIS.md).
% See RADIAL_SLOTTED_DYNAMICS.md for controls, state order and sign conventions.
problem=rnfoundry.em.rotary.radial.RadialSlottedSimulation(prepared,scenario);
result=problem.run();
if nargout>1
    if nargin<3, options=struct(); end
    report=rnfoundry.em.analysis.summarise(prepared,scenario,result,options);
end
end
