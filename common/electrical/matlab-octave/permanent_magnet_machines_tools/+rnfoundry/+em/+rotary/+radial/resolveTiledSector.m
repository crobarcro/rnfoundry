function [sector, overrides, turns] = resolveTiledSector(machine)
%RESOLVETILEDSECTOR Smallest periodic sector of whole pole pairs and slots.
%   A pole pair preserves magnet polarity. In addition, the signed phase
%   sequence must repeat in every layer, including the last copy. Otherwise
%   use fewer copies, down to one closed ring. No antiperiodic assumption.
[overrides,turns] = rnfoundry.em.rotary.radial.tiledWindingOverrides(machine,'armature');
w = machine.Armature.Winding;
pairs = double(w.PoleCount)/2;
slots = double(w.SlotCount);
if pairs ~= fix(pairs) || pairs < 2 || slots < 2
    error('rnfoundry:em:UnsupportedTilePitch', ...
        'A field tile requires an even pole count of at least four and at least two slots.');
end
phases = w.Layout.Phases;
common = gcd(pairs,slots);
copies = common;
while copies > 1
    if mod(common,copies) == 0
        n = slots/copies;
        if isequal(phases,repmat(phases(1:n,:),copies,1)), break; end
    end
    copies = copies-1;
end
count = slots/copies;
closure = 'periodic';
if copies == 1, closure = 'closed'; end
sector = struct('PolePairs',pairs/copies,'Slots',count,'Copies',copies, ...
    'Angle',2*pi/copies,'Closure',closure);
for k = 1:numel(overrides)
    overrides{k}.circuit = overrides{k}.circuit(1:count);
    overrides{k}.turnScale = overrides{k}.turnScale(1:count);
end
end
