function o=resolveSimulationScenario(prepared,scenario)
%RESOLVESIMULATIONSCENARIO Set up the external circuit and shaft problem.
% All angles and speeds are mechanical radians and radians per second.
id='rnfoundry:em:InvalidSimulationScenario';
if ~isa(prepared,'rnfoundry.em.PreparedMachineModel') || ~isscalar(prepared) || ...
        ~isa(prepared.Machine,'rnfoundry.em.rotary.radial.SlottedPMMachine') || isempty(prepared.Circuit)
    error('rnfoundry:em:IncompletePreparation','Prepare a radial-slotted machine with its circuit first.');
end
if ~isstruct(scenario) || ~isscalar(scenario) || ~isfield(scenario,'Time')
    error(id,'Supply a scenario struct with Time in seconds.');
end
m=prepared.Machine; w=m.Armature.Winding; n=w.PhaseCount;
o=struct('Time',[],'InitialAngle',0,'InitialCurrent',zeros(n,1), ...
    'Speed',[],'AppliedTorque',[],'InitialSpeed',0,'AdditionalInertia',0,'Damping',0, ...
    'LoadResistance',[],'RlVRp',[],'LoadInductance',[],'LgVLc',[], ...
    'TerminalVoltage',[],'Rectifier',[],'InitialIntegral',[], ...
    'IncludeLosses',true,'FieldDirection',1,'NoOfMachines',1, ...
    'Temperature',20,'TemperatureBase',20,'AlphaResistivity',3.93e-3, ...
    'SkinEffect',false,'Solver',@ode45,'ODEOptions',struct());
names=fieldnames(scenario);
for k=1:numel(names)
    if ~isfield(o,names{k}), error(id,'Unknown simulation option %s.',names{k}); end
    o.(names{k})=scenario.(names{k});
end
if ~realVector(o.Time) || numel(o.Time)<2 || any(diff(o.Time)<=0)
    error(id,'Time must be a strictly increasing finite vector with at least two times.');
end
o.Time=double(o.Time(:));
if ~realVector(o.InitialCurrent) || numel(o.InitialCurrent)~=n
    error(id,'Supply one initial current per phase.');
end
o.InitialCurrent=double(o.InitialCurrent(:));
for name={'InitialAngle','InitialSpeed','AdditionalInertia','Damping','NoOfMachines', ...
        'FieldDirection','Temperature','TemperatureBase','AlphaResistivity'}
    value=o.(name{1});
    if ~realVector(value) || ~isscalar(value), error(id,'%s must be a finite scalar.',name{1}); end
    o.(name{1})=double(value);
end
if abs(o.FieldDirection)~=1 || o.NoOfMachines<1 || fix(o.NoOfMachines)~=o.NoOfMachines ...
        || o.AdditionalInertia<0 || o.Damping<0 || o.AlphaResistivity<0 ...
        || ~islogical(o.SkinEffect) || ~isscalar(o.SkinEffect) ...
        || ~islogical(o.IncludeLosses) || ~isscalar(o.IncludeLosses)
    error(id,'Invalid shaft, resistance or loss settings.');
end
if o.IncludeLosses && isempty(prepared.Losses)
    error('rnfoundry:em:MissingPreparedLosses','Prepare losses or set IncludeLosses to false.');
end
if ~isa(o.Solver,'function_handle') || ~isstruct(o.ODEOptions) || ~isscalar(o.ODEOptions)
    error(id,'Use a MATLAB/Octave ODE solver handle and odeset options.');
end
if isfield(o.ODEOptions,'Vectorized') && strcmpi(o.ODEOptions.Vectorized,'on')
    error(id,'Vectorised ODE evaluation is unsupported.');
end
o.ODEOptions=odeset(odeset('RelTol',1e-6,'AbsTol',1e-9),o.ODEOptions);
o.Coupled=~isempty(o.AppliedTorque);
if o.Coupled == (~isempty(o.Speed))
    error(id,'Choose one of Speed or AppliedTorque.');
end
o.Copies=m.NStages*o.NoOfMachines;
if o.Coupled
    if ~isa(o.AppliedTorque,'function_handle') && ~(realVector(o.AppliedTorque) && isscalar(o.AppliedTorque))
        error(id,'AppliedTorque must be a scalar or a function of time, angle and speed.');
    end
    if isnumeric(o.AppliedTorque), o.AppliedTorque=double(o.AppliedTorque); end
    if isempty(prepared.MassProperties)
        error('rnfoundry:em:MissingInertia','Coupled motion requires prepared mass properties.');
    end
    o.Inertia=o.AdditionalInertia+o.Copies*prepared.MassProperties.Field.PolarMomentOfInertia;
    if ~isfinite(o.Inertia) || o.Inertia<=0, error(id,'Positive shaft inertia is required.'); end
else
    if any(isfield(scenario,{'AdditionalInertia','Damping','InitialSpeed'}))
        error(id,'Inertia, damping and initial speed belong to applied-torque scenarios.');
    end
    if ~realVector(o.Speed) || ~(isscalar(o.Speed) || numel(o.Speed)==numel(o.Time))
        error(id,'Speed must be constant or sampled at each time.');
    end
    o.Speed=double(o.Speed(:));
    if ~isscalar(o.Speed)
        % simsetup_ROTARY integrates samples first and fits the two
        % histories independently, including during reversals.
        theta=o.InitialAngle+cumtrapz(o.Time,o.Speed);
        o.AnglePP=pchip(o.Time,theta);
        o.SpeedPP=pchip(o.Time,o.Speed);
    end
end
for name={'LoadResistance','LoadInductance','RlVRp','LgVLc'}
    value=o.(name{1});
    if ~isempty(value)
        if ~realVector(value) || ~isscalar(value) || value<0
            error(id,'%s must be finite and nonnegative.',name{1});
        end
        o.(name{1})=double(value);
    end
end
if (~isempty(o.RlVRp) && ~isempty(o.LoadResistance)) || ...
        (~isempty(o.LgVLc) && ~isempty(o.LoadInductance))
    error(id,'Choose a physical load value or its ratio for each element.');
end
c=prepared.Circuit; axis=c.DAxisInductance;
if ~isempty(o.RlVRp), o.LoadResistance=o.RlVRp*c.ReferenceDCPhaseResistance; end
if ~isempty(o.LgVLc), o.LoadInductance=o.LgVLc*axis.PhaseSelf; end
if ~isempty(o.Rectifier)
    if ~isa(o.Rectifier,'rnfoundry.em.rotary.ActiveRectifier') || ~isscalar(o.Rectifier) || ...
            n~=3 || o.FieldDirection~=1 || ~isempty(o.LoadResistance) || ...
            ~isempty(o.LoadInductance) || ~isempty(o.TerminalVoltage)
        error(id,'Use an ActiveRectifier alone on three phases with FieldDirection=1.');
    end
    if isempty(o.InitialIntegral), o.InitialIntegral=zeros(2,1); end
    if ~realVector(o.InitialIntegral) || numel(o.InitialIntegral)~=2
        error(id,'Supply the two initial d/q error integrals in ampere seconds.');
    end
    o.InitialIntegral=double(o.InitialIntegral(:));
elseif ~isempty(o.InitialIntegral)
    error(id,'InitialIntegral requires a rectifier.');
end
o.OpenCircuit=isempty(o.LoadResistance) && isempty(o.LoadInductance) && ...
    isempty(o.TerminalVoltage) && isempty(o.Rectifier);
if o.OpenCircuit && any(o.InitialCurrent~=0)
    error(id,'Open-circuit currents must be zero. Supply a load to integrate currents.');
end
if ~isempty(o.TerminalVoltage)
    if ~isempty(o.LoadResistance) || ~isempty(o.LoadInductance)
        error(id,'Choose a voltage source or a series RL load.');
    end
    if ~isa(o.TerminalVoltage,'function_handle')
        if ~realVector(o.TerminalVoltage) || numel(o.TerminalVoltage)~=n
            error(id,'Supply a voltage per phase or a voltage function.');
        end
        o.TerminalVoltage=double(o.TerminalVoltage(:));
    end
end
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

function valid=realVector(x)
valid=isnumeric(x) && isreal(x) && isvector(x) && ~isempty(x) && all(isfinite(x(:)));
end
