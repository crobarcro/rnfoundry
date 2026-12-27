function d=cogging(machine,positions,torque)
%COGGING Spatial statistics of one raw pole without folding nominal cycles.
s=rnfoundry.em.analysis.sweepSampling(machine,positions);
validateattributes(torque,{'numeric'},{'real','finite','vector','numel',s.NPositions});
x=double(positions(:)); y=double(torque(:));
d.Sampling=s;
d.Mean=trapz(x,y);
d.RMS=sqrt(trapz(x,y.^2));
d.Minimum=min(y);
d.Maximum=max(y);
d.PeakToPeak=d.Maximum-d.Minimum;
d.Work=d.Mean*machine.PoleSpan;
d.EndMismatch=y(end)-y(1);
% Compare only observed overlap. With one cycle only closure is testable.
pitch=1/s.CoggingCyclesPerPole;
d.RepetitionRMS=NaN;
if pitch<1
    a=unique([x(x<1-pitch);1-pitch]);
    delta=interp1(x,y,min(a+pitch,x(end)))-interp1(x,y,a);
    d.RepetitionRMS=sqrt(trapz(a,delta.^2)/(1-pitch));
end
% Positive-order amplitudes are peak, DC is signed. Use actual angular
% weights even for a nonuniform sweep or a discrepancy across the seam.
k=(0:s.MaxPoleOrder).';
c=zeros(size(k));
for j=1:numel(k)
    c(j)=trapz(x,y.*exp(-2i*pi*k(j)*x));
end
d.Spectrum=struct('PoleOrder',k,'CoggingOrder',k/s.CoggingCyclesPerPole, ...
    'MechanicalOrder',k*machine.Armature.Winding.PoleCount, ...
    'Coefficient',c,'Amplitude',[d.Mean;2*abs(c(2:end))]);
end
