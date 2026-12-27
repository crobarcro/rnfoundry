function terms=penalties(metrics,limits,base)
%PENALTIES Ordered legacy-style upper/lower penalties with explicit units.
% Keep the jump at a violated bound. Count each target band only once.
id='rnfoundry:em:InvalidLimits';
if ~isstruct(limits) || ~isscalar(limits), error(id,'Limits must be a scalar struct.'); end
limits=aliases(limits);
% Within a group preserve the established electrical/rotary/slotted order.
catalogue={
    'JCoilRms','A/m^2'
    'JCoilPeak','A/m^2'
    'IPhaseRms','A'
    'IPhasePeak','A'
    'EMFPhasePeak','V'
    'EMFPhaseRms','V'
    'VoltageGenTerminalPhaseRms','V'
    'VoltageGenTerminalPhasePeak','V'
    'PowerLoadMean','W'
    'ExportPower','W'
    'PowerFactor','1'
    'ApparentPower','VA'
    'NonactivePower','VA'
    'FundamentalReactivePower','var'
    'VoltagePercentTHD','%'
    'CurrentPercentTHD','%'
    'RotorMass','kg'
    'StatorMass','kg'
    'TotalMass','kg'
    'Efficiency','1'
    'TorqueRippleFactor','1'
    'TorquePeak','N m'
    'CoggingTorquePeak','N m'
    'ArmatureToothFluxDensityPeak','T'};
terms=struct([]);
for k=1:size(catalogue,1)
    key=catalogue{k,1};
    hi=['max_' key]; lo=['min_' key]; target=['target_' key];
    if isfield(limits,target)
        if isfield(limits,lo) || isfield(limits,hi)
            error(id,'Use a target or explicit bounds for %s.',key);
        end
        [band,factors,limits]=take(limits,target);
        if numel(band)==1, band(2)=.1; end
        if band(1)==0 || band(2)<=0
            error(id,'Use a nonzero target and positive fractional width.');
        end
        width=abs(band(1))*band(2)/2;
        limits.(hi)=band(1)+width;
        limits.(lo)=band(1)-width;
        limits.([hi '_penfactor'])=factors;
        limits.([lo '_penfactor'])=factors;
    end
    scale=abs(base);
    if scale==0 || any(strcmp(key,{'PowerFactor','VoltagePercentTHD','CurrentPercentTHD'}))
        scale=1;
    end
    bounds={hi,lo};
    if any(strcmp(key,{'PowerLoadMean','ExportPower'})), bounds={lo,hi}; end
    lower=-Inf; upper=Inf;
    for j=1:2
        name=bounds{j};
        if ~isfield(limits,name), continue; end
        [limit,factors,limits]=take(limits,name);
        if ~isscalar(limit), error(id,'A bound must be scalar.'); end
        isUpper=strncmp(name,'max_',4);
        if isUpper, upper=limit; else, lower=limit; end
        if lower>upper, error(id,'Inverted limits on %s.',key); end
        values=metrics.(key);
        available=~isempty(values) && all(isfinite(values(:)));
        v=NaN; violation=NaN; contribution=Inf;
        if available
            if isUpper
                v=max(values(:));
                violation=max(0,v-limit);
            else
                v=min(values(:));
                violation=max(0,limit-v);
            end
            contribution=0;
            if violation>0
                denominator=abs(limit);
                if denominator==0, denominator=1; end
                ratio=1+violation/denominator;
                contribution=scale*(factors(1)*ratio+(factors(2)*ratio)^2);
            end
        end
        t=struct('Name',name,'Metric',key,'Unit',catalogue{k,2},'Available',available, ...
            'Value',v,'Limit',limit,'Violation',violation,'Factors',factors, ...
            'Base',scale,'Contribution',contribution);
        if isempty(terms), terms=t; else, terms(end+1)=t; end %#ok<AGROW>
    end
end
unknown=fieldnames(limits);
if ~isempty(unknown), error(id,'Unsupported or unmatched limit %s.',unknown{1}); end
end

function [v,f,s]=take(s,name)
v=s.(name);
s=rmfield(s,name);
key=[name '_penfactor'];
f=[1 0];
if isfield(s,key), f=s.(key); s=rmfield(s,key); end
validateattributes(v,{'numeric'},{'vector','nonempty','finite','real'});
validateattributes(f,{'numeric'},{'vector','nonempty','finite','real','nonnegative'});
if numel(v)>2 || numel(f)>2
    error('rnfoundry:em:InvalidLimits','Expected one or two values for %s.',name);
end
v=double(v(:).');
f=double(f(:).');
if isscalar(f), f(2)=0; end
end

function s=aliases(s)
% Normalise before applying any limit. Never silently replace a setting.
map={'maxAllowedJrms','max_JCoilRms'
    'maxAllowedJpeak','max_JCoilPeak'
    'maxAllowedEMFpeak','max_EMFPhasePeak'
    'maxAllowedRMSEMF','max_EMFPhaseRms'
    'minAllowedRMSEMF','min_EMFPhaseRms'
    'minPowerLoadMean','min_PowerLoadMean'
    'maxPowerLoadMean','max_PowerLoadMean'
    'minAllowedPowerFactor','min_PowerFactor'
    'maxAllowedRotorMass','max_RotorMass'
    'maxAllowedStatorMass','max_StatorMass'};
for k=1:size(map,1)
    old=map{k,1}; name=map{k,2};
    if isfield(s,old) && any(strcmp(old,{'maxAllowedRotorMass','maxAllowedStatorMass'})) ...
            && ~isfield(s,[old 'PenFactor']) && ~isfield(s,[name '_penfactor'])
        s.([name '_penfactor'])=[10 10];
    end
    s=move(s,old,name);
    s=move(s,[old 'PenFactor'],[name '_penfactor']);
end
end

function s=move(s,old,name)
if ~isfield(s,old), return; end
if isfield(s,name) && ~isequal(s.(name),s.(old))
    error('rnfoundry:em:ConflictingLimits','Conflicting settings for %s.',name);
end
s.(name)=s.(old);
s=rmfield(s,old);
end
