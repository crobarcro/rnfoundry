function d=compareSweeps(machine,candidate,reference)
%COMPARESWEEPS Compare two characterisations of the same machine and origin.
% Interpolate the candidate onto the reference grid to expose missed peaks.
a=rnfoundry.em.analysis.cogging(machine,candidate.Positions,candidate.CoggingTorque);
b=rnfoundry.em.analysis.cogging(machine,reference.Positions,reference.CoggingTorque);
d.Candidate=a;
d.Reference=b;
d.PeakToPeakChange=a.PeakToPeak-b.PeakToPeak;
d.WorkChange=a.Work-b.Work;
for name={'CoggingTorque','DirectFluxLinkage','ToothFluxDensity'}
    key=name{1};
    u=candidate.(key); v=reference.(key);
    if isvector(u), u=u(:); end
    if isvector(v), v=v(:); end
    if size(u,2)~=size(v,2)
        error('rnfoundry:em:IncompatibleMagneticSweep','Different observation dimensions.');
    end
    err=interp1(candidate.Positions(:),u,reference.Positions(:))-v;
    peak=max(abs(v(:)));
    absolute=max(abs(err(:)));
    relative=NaN;
    if peak>0, relative=absolute/peak; end
    d.(key)=struct('MaxAbsolute',absolute,'ReferencePeak',peak,'RelativeToPeak',relative);
end
end
