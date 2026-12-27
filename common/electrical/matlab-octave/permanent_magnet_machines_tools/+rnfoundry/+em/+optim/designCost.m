function c=designCost(mass,copies,prices)
%DESIGNCOST Active material costs for all machine stages, from one-stack kg.
% Prices are per kg. FixedCost covers the entire installation once.
id='rnfoundry:em:InvalidCostOptions';
names={'Copper','Magnet','FieldIron','ArmatureIron'};
if ~isstruct(prices) || ~isscalar(prices) || ~all(isfield(prices,names)) || ...
        ~isempty(setdiff(fieldnames(prices),[names {'FixedCost'}]))
    error(id,'Provide Copper, Magnet, FieldIron and ArmatureIron unit prices and optional FixedCost.');
end
validateattributes(copies,{'numeric'},{'real','finite','integer','positive','scalar'});
if ~isfield(prices,'FixedCost'), prices.FixedCost=0; end
validateattributes(prices.FixedCost,{'numeric'},{'real','finite','nonnegative','scalar'});
parts={mass.Armature.Winding,mass.Field.Magnet,mass.Field.BackIron,mass.Armature.Iron};
c.FixedCost=double(prices.FixedCost);
c.UnitPrices=rmfield(prices,'FixedCost');
c.Total=c.FixedCost;
c.Excluded={'Supports','Epoxy'};
for k=1:numel(names)
    name=names{k};
    validateattributes(prices.(name),{'numeric'},{'real','finite','nonnegative','scalar'});
    validateattributes(parts{k}.Mass,{'numeric'},{'real','finite','nonnegative','scalar'});
    c.Mass.(name)=double(copies)*parts{k}.Mass;
    c.DensitySource.(name)=parts{k}.DensitySource;
    c.Components.(name)=c.Mass.(name)*double(prices.(name));
    c.Total=c.Total+c.Components.(name);
end
if ~isfinite(c.Total), error(id,'Nonfinite cost.'); end
end
