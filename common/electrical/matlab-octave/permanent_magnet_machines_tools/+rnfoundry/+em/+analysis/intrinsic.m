function d=intrinsic(prepared)
%INTRINSIC Spatial spectra of fitted, skewed lookups on their full period.
m=prepared.Machine;
p=prepared.Magnetic;
d.RawCogging=p.RawCogging;
if isempty(p.RawCogging)
    error('rnfoundry:em:MissingSampling','Raw sweep sampling is unknown.');
end
h=p.RawCogging.Sampling.MaxElectricalOrder;
n=max(1024,8*(h+1));
x=(0:n-1)'*(2/n);
d.CoilLinkage=metrics(p.FluxLinkageModel.evaluate(x),h);
d.CoilGradient=metrics(p.FluxLinkageModel.derivative(x)/m.PoleSpan,h);
d.Cogging=metrics(p.CoggingTorqueModel.evaluate(x),h);
d.Cogging.Work=2*m.PoleSpan*d.Cogging.Mean;
d.Cogging.CoggingOrder=d.Cogging.ElectricalOrder/(2*p.RawCogging.Sampling.CoggingCyclesPerPole);
end

function a=metrics(y,h)
y=y(:);
a.Mean=mean(y);
a.RMS=sqrt(mean(y.^2));
a.Minimum=min(y);
a.Maximum=max(y);
a.PeakToPeak=a.Maximum-a.Minimum;
c=fft(y)/numel(y);
a.ElectricalOrder=(0:h).';
a.Coefficient=c(1:h+1);
a.Amplitude=[a.Mean;2*abs(c(2:h+1))];
end
