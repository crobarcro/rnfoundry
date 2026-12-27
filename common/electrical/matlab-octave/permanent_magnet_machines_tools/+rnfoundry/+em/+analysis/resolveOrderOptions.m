function o=resolveOrderOptions(options)
%RESOLVEORDEROPTIONS Check tracking options before sampling or simulation.
o=struct('MaximumOrder',5,'SamplesPerCycle',128,'MinimumRate',0,'MaxSpeedVariation',.05);
id='rnfoundry:em:InvalidAnalysisOptions';
if ~isstruct(options) || ~isscalar(options) || ~isempty(setdiff(fieldnames(options),fieldnames(o)))
    error(id,'Unknown order tracking option.');
end
keys=fieldnames(options);
for j=1:numel(keys)
    k=keys{j}; v=options.(k);
    if ~isnumeric(v) || ~isscalar(v) || ~isreal(v) || ~isfinite(v) || v<0
        error(id,'Expected finite nonnegative scalar for %s.',k);
    end
    o.(k)=double(v);
end
if o.MaximumOrder<1 || fix(o.MaximumOrder)~=o.MaximumOrder || ...
        o.SamplesPerCycle<=2*o.MaximumOrder || fix(o.SamplesPerCycle)~=o.SamplesPerCycle
    error(id,'Positive integer orders require more than two samples per highest order.');
end
end
