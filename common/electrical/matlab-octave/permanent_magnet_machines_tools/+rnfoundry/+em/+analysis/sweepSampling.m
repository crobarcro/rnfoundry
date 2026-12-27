function s=sweepSampling(machine,positions)
%SWEEPSAMPLING Actual one-pole observations, including both endpoints.
validateattributes(positions,{'numeric'},{'finite','real','vector'});
x=double(positions(:));
if numel(x)<2 || any(diff(x)<=0) || abs(x(1))>100*eps || abs(x(end)-1)>100*eps
    error('rnfoundry:em:InvalidSampling','Expected increasing positions spanning [0,1].');
end
n=round(machine.PoleSpan/machine.CoggingPeriodicity.Pitch);
step=max(diff(x));
s=struct('NPositions',numel(x),'MeasuredPoleSpans',[x(1) x(end)], ...
    'LookupPeriodPoleSpans',2,'CoggingCyclesPerPole',n, ...
    'IntervalsPerCoggingCycle',(numel(x)-1)/n,'MaxStepRadians',step*machine.PoleSpan, ...
    'MaxPoleOrder',rnfoundry.em.analysis.orderLimit(step));
s.MaxCoggingOrder=floor(s.MaxPoleOrder/n);
s.MaxElectricalOrder=rnfoundry.em.analysis.orderLimit(step/2);
end
