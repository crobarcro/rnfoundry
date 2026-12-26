function [pairs,copies,count]=inductanceDomain(d)
%INDUCTANCEDOMAIN Check signed phase balance on the legacy excitation sector.
pairs=d.pb;
if mod(pairs,2)==0, pairs=pairs/2; end
copies=d.Poles/(2*pairs);
n=d.Qs/copies;
layout=d.WindingLayout.Phases;
if d.Phases<2 || copies~=fix(copies) || n~=fix(n) || any(~isfinite(layout(:))) ...
        || any(layout(:)==0) || ~isequal(layout,repmat(layout(1:n,:),copies,1))
    error('rnfoundry:em:InvalidInductanceDomain', ...
        'The signed winding must repeat over the legacy inductance sector.');
end
sector=layout(1:n,:);
count=d.NCoilsPerPhase/copies;
for phase=1:d.Phases
    if nnz(sector==phase)~=count || nnz(sector==-phase)~=count
        error('rnfoundry:em:InvalidInductanceDomain','Incomplete phase in the excitation sector.');
    end
end
end
