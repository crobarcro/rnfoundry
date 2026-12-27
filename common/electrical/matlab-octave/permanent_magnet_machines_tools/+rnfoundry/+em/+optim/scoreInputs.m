function x=scoreInputs(e)
%SCOREINPUTS Extract portable numeric scoring data without model or solver handles.
% Keep all phases and duty points. A missing reading must survive reduction.
x=struct('Schema','rnfoundry.em.optim.scoreInputs.v1','Valid',e.Valid,'Failure',[]);
if ~e.Valid
    x.Failure=e.Failure;
    return
end
x.Copies=e.Copies;
x.Duty=e.Duty;
x.MassProperties=e.MassProperties;
x.Diagnostics=e.Diagnostics;
x.Sampling=[];
x.CoggingTorquePeak=NaN;
if ~isempty(e.Intrinsic)
    x.Sampling=e.Intrinsic.RawCogging.Sampling;
    cog=e.Intrinsic.Cogging;
    x.CoggingTorquePeak=max(abs([cog.Minimum cog.Maximum]));
end
for k=1:numel(e.Runs)
    a=e.Runs(k).Summary;
    r=struct();
    r.JCoilRms=a.CurrentDensity.RMS;
    r.JCoilPeak=a.CurrentDensity.Peak;
    r.IPhaseRms=a.PhaseCurrent.RMS;
    r.IPhasePeak=a.PhaseCurrent.Peak;
    r.EMFPhasePeak=a.EMF.Peak;
    r.EMFPhaseRms=a.EMF.RMS;
    r.VoltageGenTerminalPhaseRms=a.TerminalVoltage.RMS;
    r.VoltageGenTerminalPhasePeak=a.TerminalVoltage.Peak;
    r.PowerFactor=a.Terminal.PowerFactor;
    r.ApparentPower=a.Terminal.ApparentPower;
    r.NonactivePower=a.Terminal.NonactivePower;
    r.TorqueRippleFactor=a.Torque.Electromagnetic.RippleFactor;
    r.TorquePeak=a.Torque.Total.Peak;
    r.VoltagePercentTHD=NaN;
    r.CurrentPercentTHD=NaN;
    r.FundamentalReactivePower=NaN;
    cycles=a.ElectricalCycles.Cycles;
    h=a.ElectricalCycles.Options.MaximumOrder;
    if a.ElectricalCycles.Valid && all([cycles.QuasiSteady]) && ...
            ~isempty(x.Sampling) && h<=x.Sampling.MaxElectricalOrder
        r.VoltagePercentTHD=100*[cycles.VoltageTHD];
        r.CurrentPercentTHD=100*[cycles.CurrentTHD];
        r.FundamentalReactivePower=[cycles.FundamentalReactivePower];
    end
    x.Order(k)=h;
    x.Window(k,:)=a.Time([1 end]).';
    x.StorageChange(k)=a.StorageChange.MachineMagnetic;
    x.Residual{k}=a.Residual;
    x.Points(k)=r;
end
end
