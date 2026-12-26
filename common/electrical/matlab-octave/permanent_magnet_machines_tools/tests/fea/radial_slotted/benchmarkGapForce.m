function report=benchmarkGapForce(machine,options)
%BENCHMARKGAPFORCE Compare fresh full-ring draws with one stationary strip.
% Requires the XFEMM #189 bindings. The fit uses the four application
% positions only. The fifth solve checks an absolute return to the origin.
if nargin<2, options=struct(); end
x=machine.g*[0 .45 .90 .95 0];
options.Displacements=x;
options.MeshStrategy='tiled';
report.Remesh=run(machine,struct('Displacements',x));
report.Annular=run(machine,options);
a=report.Annular; b=report.Remesh;
report.ForceDifference=[a.Raw.ForceX-b.Raw.ForceX,a.Raw.ForceY-b.Raw.ForceY];
report.FitGrid=linspace(0,.95*machine.g,101);
report.FitDifference=a.Fit.evaluate(report.FitGrid)-b.Fit.evaluate(report.FitGrid);
fprintf('Fraction    Remesh Fx         Fy      Strip Fx         Fy  (N)\n');
for k=1:numel(x)
    fprintf('%8.2f %12.5f %10.5f %12.5f %10.5f\n',x(k)/machine.g, ...
        b.Raw.ForceX(k),b.Raw.ForceY(k),a.Raw.ForceX(k),a.Raw.ForceY(k));
end
fprintf('Remesh %.3f s, strip %.3f s. Maximum fitted difference %.6g N.\n', ...
    b.Timing.Total,a.Timing.Total,max(abs(report.FitDifference)));
end

function entry=run(m,o)
[raw,timing]=rnfoundry.em.rotary.radial.runRadialSlottedGapForceSweep(m,o);
entry.Raw=raw;
entry.Timing=timing;
samples=rnfoundry.em.fea.RadialGapForceSweepResult( ...
    raw.Displacements(1:4),raw.ClosingForce(1:4),struct('Source','benchmarkGapForce'));
entry.Fit=rnfoundry.em.rotary.radial.prepareRadialSlottedGapForceModel(m,samples);
end
