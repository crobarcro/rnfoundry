function o=resolveSimulationScenario(prepared,scenario)
%RESOLVESIMULATIONSCENARIO Set up the external circuit and shaft problem.
% All angles and speeds are mechanical radians and radians per second.
id='rnfoundry:em:InvalidSimulationScenario';
if ~isa(prepared,'rnfoundry.em.PreparedMachineModel') || ~isscalar(prepared) || ...
        ~isa(prepared.Machine,'rnfoundry.em.rotary.radial.SlottedPMMachine') || isempty(prepared.Circuit)
    error('rnfoundry:em:IncompletePreparation','Prepare a radial-slotted machine with its circuit first.');
end
m=prepared.Machine; w=m.Armature.Winding; n=w.PhaseCount;
o=rnfoundry.em.rotary.radial.resolveSimulationInputs(m,scenario,~isempty(prepared.Losses));
if o.Coupled
    if isempty(prepared.MassProperties)
        error('rnfoundry:em:MissingInertia','Coupled motion requires prepared mass properties.');
    end
    o.Inertia=o.AdditionalInertia+o.Copies*prepared.MassProperties.Field.PolarMomentOfInertia;
    if ~isfinite(o.Inertia) || o.Inertia<=0, error(id,'Positive shaft inertia is required.'); end
end
c=prepared.Circuit; axis=c.DAxisInductance;
if ~isempty(o.RlVRp), o.LoadResistance=o.RlVRp*c.ReferenceDCPhaseResistance; end
if ~isempty(o.LgVLc), o.LoadInductance=o.LgVLc*axis.PhaseSelf; end
if isempty(o.LoadResistance), o.LoadResistance=0; end
if isempty(o.LoadInductance), o.LoadInductance=0; end
% Preserve the legacy d-axis self/mutual matrix, including its positive
% mutual sign. The q-axis measurement remains available for other models.
o.MachineL=(axis.PhaseSelf-axis.PhaseMutual)*eye(n)+axis.PhaseMutual*ones(n);
o.TotalL=o.MachineL+o.LoadInductance*eye(n);
if ~isfinite(o.LoadResistance) || any(~isfinite(o.TotalL(:)))
    error(id,'Load values exceed the circuit range.');
end
[~,flag]=chol(o.TotalL);
if ~o.OpenCircuit && flag~=0
    error('rnfoundry:em:InvalidDynamicInductance','The loaded phase inductance matrix must be positive definite.');
end
ratio=1+o.AlphaResistivity*(o.Temperature-o.TemperatureBase);
o.Resistivity=ratio*w.Conductor.resistivity();
o.PhaseR=ratio*c.ReferenceDCPhaseResistance;
if ~isfinite(o.PhaseR) || o.PhaseR<=0 || ~isfinite(o.Resistivity) || o.Resistivity<=0
    error(id,'The operating temperature must give positive finite resistance.');
end
end
