function [overrides, prototypeTurns] = tiledWindingOverrides(machine, varargin)
%TILEDWINDINGOVERRIDES Prepare XFEMM tile labels for a SlottedPMMachine.
%   [OVERRIDES, PROTOTYPETURNS] = rnfoundry.em.rotary.radial.tiledWindingOverrides(MACHINE)
%   returns one override per layer and the signed turns for the first slot's
%   coil labels. Pass tileName, labelNames and circuitNames after MACHINE to
%   override the defaults of tiledwindingoverrides_RADIAL_SLOTTED.
%
%   All slot layers must be populated. The vectors cover the full machine.
%   See TILED_WINDING_OVERRIDES.md before using a reduced sector.

narginchk(1,4);
if ~isa(machine,'rnfoundry.em.rotary.radial.SlottedPMMachine') || ~isscalar(machine)
    error('rnfoundry:em:InvalidTiledMachine','Expected one SlottedPMMachine.');
end
w = machine.Armature.Winding;
phases = w.Layout.Phases;
[slot,layer] = find(isnan(phases),1);
if ~isempty(slot)
    error('rnfoundry:em:UnpopulatedSlotLayer', ...
        'Tiled winding export requires a phase at slot %d, layer %d.',slot,layer);
end

% Only winding topology is needed. Avoid exporting unrelated machine data.
design.Phases = w.PhaseCount;
design.Qs = w.SlotCount;
design.CoilLayers = w.LayerCount;
design.WindingLayout.Phases = phases;
overrides = tiledwindingoverrides_RADIAL_SLOTTED(design,varargin{:});
prototypeTurns = double(w.TurnsPerCoil) .* sign(double(phases(1,:)));
end
