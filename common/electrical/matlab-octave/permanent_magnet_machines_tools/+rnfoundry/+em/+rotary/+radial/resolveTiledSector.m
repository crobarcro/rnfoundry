function [sector, overrides, turns] = resolveTiledSector(machine,domainReduction)
%RESOLVETILEDSECTOR Select the magnetic domain and limit overrides to its slots.
%   An omitted domain defaults to Auto. FullMachine keeps every slot.
if nargin < 2, domainReduction = 'Auto'; end
[overrides,turns] = rnfoundry.em.rotary.radial.tiledWindingOverrides(machine,'armature');
w = machine.Armature.Winding;
pairs = double(w.PoleCount)/2;
slots = double(w.SlotCount);
if pairs ~= fix(pairs) || pairs < 2 || slots < 2
    error('rnfoundry:em:UnsupportedTilePitch', ...
        'A field tile requires an even pole count of at least four and at least two slots.');
end
sector = rnfoundry.em.rotary.radial.resolveMagneticSweepDomain(machine,domainReduction);
count = sector.Slots;
for k = 1:numel(overrides)
    overrides{k}.circuit = overrides{k}.circuit(1:count);
    overrides{k}.turnScale = overrides{k}.turnScale(1:count);
end
end
