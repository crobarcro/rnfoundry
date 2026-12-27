function a=summarise(prepared,scenario,result,options)
%SUMMARISE Operating report on saved radial-slotted histories (SI).
% No calls to the solver, load law, controller or FEA. See SPATIAL_ANALYSIS.md.
if nargin<4, options=struct(); end
o=rnfoundry.em.rotary.radial.resolveSimulationScenario(prepared,scenario);
m=prepared.Machine;
[r,orders,steps]=window(result,options);
t=r.Time; i=r.PhaseCurrent; v=r.TerminalVoltage; c=o.Copies;
a.Time=t;
a.Duration=t(end)-t(1);
a.ReachedEnd=result.ReachedEnd;
a.Copies=c;
a.Motion=rnfoundry.em.analysis.motion(m,r.Angle,r.Speed);
a.Motion.FluxLookupPoleSpans=-o.FieldDirection*r.Angle/m.PoleSpan;
a.Motion.ReferenceSlotSweepPoleSpans=prepared.Magnetic.sweepPosition(a.Motion.FluxLookupPoleSpans);
a.Motion.CoggingLookupPoleSpans=r.Angle/m.PoleSpan;
a.Terminal=rnfoundry.em.analysis.terminalPower(t,v,i,c);
a.EMF=stats(t,r.EMF);
a.TerminalVoltage=stats(t,v);
a.PhaseCurrent=stats(t,i);
a.CoilCurrent=stats(t,r.CoilCurrent);
a.CurrentDensity=stats(t,r.CoilCurrent/m.Armature.Winding.Conductor.CopperAreaPerTurn);
a.Speed=stats(t,r.Speed);
a.Voltage.ResistiveDrop=bsxfun(@times,r.PhaseResistance,i);
a.Voltage.InductiveDrop=r.CurrentDerivative*o.MachineL.';
a.Voltage.Residual=r.EMF-a.Voltage.ResistiveDrop-a.Voltage.InductiveDrop-v;
a.Voltage.PeakResidual=max(abs(a.Voltage.Residual),[],1);
a.Torque=struct();
names=fieldnames(r.Torque);
for k=1:numel(names)
    name=names{k};
    y=r.Torque.(name);
    z=stats(t,y);
    z.Work=trapz(r.Angle,y);
    z.RippleRMS=sqrt(trapz(t,(y-z.Mean).^2)/a.Duration);
    z.RippleFactor=ratio(z.PeakToPeak,abs(z.Mean));
    a.Torque.(name)=z;
end
% Rebuild products at interpolated window endpoints from simultaneous samples.
power=r.Power;
power.Terminal=a.Terminal.InstantaneousPower;
power.MechanicalInput=-r.Torque.Total.*r.Speed;
power.Converted=c*sum(r.EMF.*i,2);
power.Copper=c*sum(a.Voltage.ResistiveDrop.*i,2);
storage.MachineMagnetic=c/2*sum((i*o.MachineL).*i,2);
passive=~o.OpenCircuit && isempty(o.TerminalVoltage) && isempty(o.Rectifier);
if passive
    power.LoadResistive=c*o.LoadResistance*sum(i.^2,2);
    storage.LoadMagnetic=c/2*o.LoadInductance*sum(i.^2,2);
elseif ~isempty(o.Rectifier)
    power.Conduction=c*o.Rectifier.Rds*sum(i.^2,2);
    power.DC=power.Terminal-power.Conduction;
end
if o.Coupled
    storage.RotorKinetic=.5*o.Inertia*r.Speed.^2;
    power.Applied=r.Torque.Applied.*r.Speed;
    power.Damping=r.Torque.Damping.*r.Speed;
end
a.StoredEnergy=storage;
names=fieldnames(storage);
for k=1:numel(names)
    y=storage.(names{k});
    a.StorageChange.(names{k})=y(end)-y(1);
end
a.Power=power;
names=fieldnames(power);
for k=1:numel(names)
    name=names{k};
    a.Energy.(name)=rnfoundry.em.analysis.energy(t,power.(name));
    a.MeanPower.(name)=a.Energy.(name).Net/a.Duration;
end
e=a.Energy;
a.Residual.Machine=e.Converted.Net-e.Copper.Net-e.Terminal.Net-a.StorageChange.MachineMagnetic;
a.Residual.Conversion=e.MechanicalInput.Net-e.Converted.Net-e.CoreLoss.Net-e.WindingLoss.Net;
if passive
    a.Residual.Load=e.Terminal.Net-e.LoadResistive.Net-a.StorageChange.LoadMagnetic;
elseif ~isempty(o.Rectifier)
    a.Residual.Rectifier=e.Terminal.Net-e.Conduction.Net-e.DC.Net;
end
if o.Coupled
    a.Residual.Shaft=e.Applied.Net+e.Damping.Net-e.MechanicalInput.Net-a.StorageChange.RotorKinetic;
end
a.GeneratorEfficiency=NaN;
if e.MechanicalInput.Net>0 && e.Terminal.Net>=0
    a.GeneratorEfficiency=e.Terminal.Net/e.MechanicalInput.Net;
end
a.Legacy=legacy(r,a,passive);
el=a.Motion.Electrical;
a.ElectricalCycles=rnfoundry.em.analysis.electricalCycles(t,el.Phase,el.Rate,v,i,c,orders, ...
    steps*(2*pi/el.Pitch));
a.Orders.TorqueColumns={'Electromagnetic','Total','Cogging'};
torques=[r.Torque.Electromagnetic r.Torque.Total r.Torque.Cogging];
for key={'Mechanical','Electrical','Cogging'}
    name=key{1}; h=a.Motion.(name);
    a.Orders.(name)=rnfoundry.em.analysis.trackOrders(t,h.Phase,h.Rate,torques,orders, ...
        steps*(2*pi/h.Pitch));
end
a.RawCogging=prepared.Magnetic.RawCogging;
a.Orders.Cogging.SweepOrderLimit=NaN;
if ~isempty(a.RawCogging)
    a.Orders.Cogging.SweepOrderLimit=a.RawCogging.Sampling.MaxCoggingOrder;
end
a.Orders.Cogging.SweepResolved=a.Orders.Cogging.SweepOrderLimit>=a.Orders.Cogging.Options.MaximumOrder;
a.Orders.Cogging.OperatingResolved=a.Orders.Cogging.Valid;
if ~a.Orders.Cogging.SweepResolved
    a.Orders.Cogging.Valid=false;
    a.Orders.Cogging.Status='insufficient or unknown sweep resolution';
end
end

function z=stats(t,y)
z.Mean=trapz(t,y,1)/(t(end)-t(1));
z.RMS=sqrt(trapz(t,y.^2,1)/(t(end)-t(1)));
z.Peak=max(abs(y),[],1);
z.Minimum=min(y,[],1);
z.Maximum=max(y,[],1);
z.PeakToPeak=z.Maximum-z.Minimum;
end

function v=ratio(x,y)
v=NaN;
if y~=0, v=x/y; end
end

function l=legacy(r,a,passive)
% Mirror the old peak-current phase choice and resistive-only estimate.
[l.IPhasePeak,k]=max(a.PhaseCurrent.Peak);
l.PhaseIndex=k;
l.IPhaseRms=a.PhaseCurrent.RMS(k);
l.ICoilPeak=a.CoilCurrent.Peak(k);
l.ICoilRms=a.CoilCurrent.RMS(k);
l.JCoilRms=a.CurrentDensity.RMS(k);
l.EMFPhaseRms=a.EMF.RMS(k);
l.EMFPhasePeak=max(a.EMF.Peak);
% odeelectricalresults uses linear RPhase(k) even for time-varying R.
R=repmat(r.PhaseResistance,1,size(r.PhaseCurrent,2));
z=stats(r.Time,r.EMF(:,k)-R(k)*r.PhaseCurrent(:,k));
l.VoltageGenTerminalPhaseRms=z.RMS;
l.VoltageGenTerminalPhasePeak=z.Peak;
l.EnergyPhaseRTotal=a.Energy.Copper.Net;
l.PowerPhaseRMean=a.MeanPower.Copper;
l.EnergyInputTotal=a.Energy.MechanicalInput.Net;
l.PowerInputMean=a.MeanPower.MechanicalInput;
l.TorquePtoMean=a.Torque.Electromagnetic.Mean;
l.TorquePtoPeak=a.Torque.Electromagnetic.Peak;
moving=r.Speed~=0;
y=zeros(size(r.Speed));
y(moving)=r.Torque.Electromagnetic(moving)./r.Speed(moving);
z=stats(r.Time,y);
l.TorqueRippleFactor=ratio(z.PeakToPeak,abs(z.Mean));
if passive
    l.EnergyLoadTotal=a.Energy.LoadResistive.Net;
    l.PowerLoadMean=a.MeanPower.LoadResistive;
    l.PowerLoadPeak=max(a.Power.LoadResistive);
    l.PowerSystemMean=l.PowerPhaseRMean+l.PowerLoadMean;
    l.Efficiency=ratio(l.EnergyLoadTotal,l.EnergyInputTotal);
end
end

function [r,o,steps]=window(result,o)
steps=[];
if ~isstruct(o) || ~isscalar(o)
    error('rnfoundry:em:InvalidAnalysisOptions','Use a scalar options struct.');
end
t=result.Time(:);
if numel(t)<2 || any(~isfinite(t)) || any(diff(t)<=0)
    error('rnfoundry:em:InvalidHistory','Need at least two increasing times.');
end
r=rmfield(result,intersect(fieldnames(result),{'FinalState','ReachedEnd','Events','Rectifier'}));
if ~isfield(o,'TimeWindow'), return; end
b=o.TimeWindow;
o=rmfield(o,'TimeWindow');
if ~isnumeric(b) || ~isreal(b) || numel(b)~=2 || any(~isfinite(b)) || ...
        b(1)<t(1) || b(2)>t(end) || b(2)<=b(1)
    error('rnfoundry:em:InvalidTimeWindow','Use [start end] within the recorded times.');
end
ts=[b(1);t(t>b(1) & t<b(2));b(2)];
% An interpolated endpoint does not improve the source resolution.
first=find(t<=b(1),1,'last');
last=find(t>=b(2),1,'first');
steps=diff(result.Angle(first:last));
r=clip(r,t,ts);
r.Time=ts;
end

function r=clip(r,t,ts)
names=fieldnames(r);
for k=1:numel(names)
    name=names{k};
    y=r.(name);
    if isstruct(y)
        r.(name)=clip(y,t,ts);
    else
        r.(name)=interp1(t,y,ts);
    end
end
end
