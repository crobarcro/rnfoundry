function result=score(e,options)
%SCORE Minimise a transparent objective using saved evaluation data only.
% Supply Boundary ('AC' or 'DC'), Objective, optional Prices and Limits.
% Invalid or unavailable required measurements return Inf and a reason.
if ~isstruct(e) || ~isscalar(e) || ~isfield(e,'Valid')
    error('rnfoundry:em:InvalidScoreInput','Supply one evaluation or scoreInputs record.');
end
if isfield(e,'Schema') && strcmp(e.Schema,'rnfoundry.em.optim.scoreInputs.v1')
    x=e;
else
    x=rnfoundry.em.optim.scoreInputs(e);
end
o=resolve(options);
result=struct('Valid',false,'Feasible',false,'Total',Inf,'BaseScore',NaN, ...
    'Options',o,'Reason','','PenaltyTotal',0,'Penalties',struct([]),'Cost',[], ...
    'ExportPower',NaN,'Efficiency',NaN);
if ~x.Valid
    result.Reason=x.Failure.Message;
    return
end
p=x.Duty.MeanPower;
if strcmp(o.Boundary,'DC')
    if ~isfield(p,'DC')
        result.Reason='DC export requires a rectifier at every operating point.';
        return
    end
    power=p.DC;
else
    power=p.Terminal;
end
result.ExportPower=power;
if p.MechanicalInput>0 && power>=0
    result.Efficiency=power/p.MechanicalInput;
end
if ~isempty(o.Prices)
    if isempty(x.MassProperties)
        result.Reason='Missing prepared material masses.';
        return
    end
    result.Cost=rnfoundry.em.optim.designCost(x.MassProperties,x.Copies,o.Prices);
end
switch o.Objective
    case 'MaximiseExport'
        base=-power;
    case 'Cost'
        base=result.Cost.Total;
    otherwise
        if power<=0
            result.Reason='Cost per unit of export requires positive net export.';
            return
        end
        base=result.Cost.Total/power;
        if strcmp(o.Objective,'LevelisedCost')
            f=o.Finance;
            rate=f.DiscountRate;
            if rate==0
                recovery=1/f.ProjectYears;
            else
                recovery=rate/(-expm1(-f.ProjectYears*log1p(rate)));
            end
            result.Cost.Annualised=result.Cost.Total*recovery;
            result.Cost.AnnualKWh=power*8760*f.CapacityFactor/1000;
            base=result.Cost.Annualised/result.Cost.AnnualKWh;
        end
end
result.BaseScore=base*o.Scale;
if ~isfinite(result.BaseScore)
    result.Reason='Nonfinite base score.';
    return
end
metrics=measurements(x,power,result.Efficiency,o.RequiredCoggingOrder);
result.Metrics=metrics;
result.Penalties=rnfoundry.em.optim.penalties(metrics,o.Limits,result.BaseScore);
if ~isempty(result.Penalties)
    bad=find(~[result.Penalties.Available],1);
    if ~isempty(bad)
        result.Reason=['Missing or unresolved measurement: ' result.Penalties(bad).Metric];
        result.PenaltyTotal=Inf;
        return
    end
    result.PenaltyTotal=sum([result.Penalties.Contribution]);
end
result.Total=result.BaseScore+result.PenaltyTotal;
result.Valid=isfinite(result.Total);
if ~result.Valid, result.Reason='Nonfinite penalised score.'; return; end
result.Feasible=isempty(result.Penalties) || ~any([result.Penalties.Violation]>0);
end

function m=measurements(x,power,efficiency,required)
% Scalar duty quantities and worst-case operating envelopes are separate.
p=x.Duty.MeanPower;
m.ExportPower=power;
m.Efficiency=efficiency;
m.PowerLoadMean=NaN;
if isfield(p,'LoadResistive'), m.PowerLoadMean=p.LoadResistive; end
keys=fieldnames(x.Points);
for k=1:numel(keys)
    key=keys{k};
    m.(key)=[x.Points.(key)];
end
if any(x.Order~=x.Order(1))
    m.VoltagePercentTHD=NaN;
    m.CurrentPercentTHD=NaN;
end
m.RotorMass=NaN; m.StatorMass=NaN; m.TotalMass=NaN;
if ~isempty(x.MassProperties)
    m.RotorMass=x.Copies*x.MassProperties.Field.Total;
    m.StatorMass=x.Copies*x.MassProperties.Armature.Total;
    m.TotalMass=x.Copies*x.MassProperties.Total;
end
m.CoggingTorquePeak=NaN;
if ~isempty(x.Sampling) && x.Sampling.MaxCoggingOrder>=required
    m.CoggingTorquePeak=x.CoggingTorquePeak;
end
m.ArmatureToothFluxDensityPeak=NaN;
if ~isempty(x.Diagnostics)
    m.ArmatureToothFluxDensityPeak=x.Diagnostics.PeakArmatureToothFluxDensity;
end
end

function o=resolve(s)
id='rnfoundry:em:InvalidScoreOptions';
o=struct('Boundary','','Objective','','Prices',[],'Finance',[], ...
    'Limits',struct(),'Scale',1,'RequiredCoggingOrder',5);
if ~isstruct(s) || ~isscalar(s) || ~isempty(setdiff(fieldnames(s),fieldnames(o)))
    error(id,'Supply a scalar scoring options struct with known fields.');
end
names=fieldnames(s);
for j=1:numel(names), o.(names{j})=s.(names{j}); end
if ~ischar(o.Boundary) || ~any(strcmp(o.Boundary,{'AC','DC'})) || ...
        ~ischar(o.Objective) || ~any(strcmp(o.Objective,{'MaximiseExport','Cost','CostPerWatt','LevelisedCost'}))
    error(id,'Specify AC or DC and a supported objective.');
end
validateattributes(o.Scale,{'numeric'},{'real','scalar','finite','positive'});
o.Scale=double(o.Scale);
validateattributes(o.RequiredCoggingOrder,{'numeric'},{'real','scalar','finite','integer','positive'});
if ~strcmp(o.Objective,'MaximiseExport') && isempty(o.Prices)
    error(id,'Cost objectives require material prices.');
end
if strcmp(o.Objective,'LevelisedCost')
    keys={'DiscountRate','ProjectYears','CapacityFactor'};
    f=o.Finance;
    if ~isstruct(f) || ~isscalar(f) || ~isempty(setxor(fieldnames(f),keys))
        error(id,'Supply DiscountRate, ProjectYears and CapacityFactor.');
    end
    for j=1:numel(keys)
        v=f.(keys{j});
        validateattributes(v,{'numeric'},{'real','scalar','finite','nonnegative'});
        f.(keys{j})=double(v);
    end
    if f.ProjectYears==0 || f.CapacityFactor==0 || f.CapacityFactor>1
        error(id,'Use positive project years and capacity factor in (0,1].');
    end
    o.Finance=f;
elseif ~isempty(o.Finance)
    error(id,'Finance is only used for LevelisedCost.');
end
end
