function overrides = tiledwindingoverrides_RADIAL_SLOTTED (design, tileName, labelNames, circuitNames)
%TILEDWINDINGOVERRIDES_RADIAL_SLOTTED Map slot windings to xfemm tile overrides.
%
%   overrides = tiledwindingoverrides_RADIAL_SLOTTED (design)
%   overrides = tiledwindingoverrides_RADIAL_SLOTTED (design, tileName, ...
%                                                   labelNames, circuitNames)
%
%   Use a completed slotted machine design. WindingLayout.Phases has one
%   row per slot and one column per layer. Entries are signed, one-based
%   phase indices. The prototype slot carries the signed turns of row 1.
%   By default the tile is 'stator', the labels are 'coil1', 'coil2', ...
%   and phase circuits are '1', '2', ... . Supply cell arrays of character
%   vectors to use different label or circuit names.
%
%   Every slot layer must be populated. NaN (unoccupied) and zero are
%   invalid. Each circuit and turnScale vector covers all Qs slots, even
%   when the winding repeats. For a reduced sector, verify the signed
%   winding symmetry and boundary conditions before selecting one entry
%   per modelled slot in tile order. See TILED_WINDING_OVERRIDES.md.
%
%   model.overrides = tiledwindingoverrides_RADIAL_SLOTTED (design);
%   text = jsonencode (model);
%
%   The result is a cell array for the tiled-magnetic v1 overrides field.
%   This helper needs neither xfemm nor an installed MEX solver.

    narginchk (1, 4);
    phases = design.WindingLayout.Phases;
    validateattributes (design.Phases, {'numeric'}, {'scalar', 'integer', 'positive'});
    validateattributes (design.Qs, {'numeric'}, {'scalar', 'integer', 'positive'});
    validateattributes (design.CoilLayers, {'numeric'}, {'scalar', 'integer', 'positive'});
    validateattributes (phases, {'numeric'}, {'real', 'finite', 'integer', ...
                       'size', [design.Qs, design.CoilLayers]});
    if any (phases(:) == 0 | abs (phases(:)) > design.Phases)
        error ('RNFoundry:InvalidPhase', 'Each slot layer must specify a signed phase index.');
    end
    if nargin < 2
        tileName = 'stator';
    end
    if nargin < 3
        labelNames = arrayfun (@(k) sprintf ('coil%d', k), 1:design.CoilLayers, ...
                               'UniformOutput', false);
    end
    if nargin < 4
        circuitNames = arrayfun (@(k) sprintf ('%d', k), 1:design.Phases, ...
                                 'UniformOutput', false);
    end
    if ~ischar (tileName) || ~isrow (tileName) || isempty (tileName)
        error ('RNFoundry:InvalidTile', 'Specify one nonempty tile name.');
    end
    check_names (labelNames, design.CoilLayers);
    check_names (circuitNames, design.Phases);

    overrides = cell (1, design.CoilLayers);
    for layer = 1:design.CoilLayers
        ids = double (phases(:, layer)).';
        circuits = reshape (circuitNames(abs (ids)), 1, []);
        signs = sign (ids) .* sign (ids(1));
        overrides{layer} = struct ('tile', tileName, 'label', labelNames{layer}, ...
                                   'circuit', {circuits}, 'turnScale', signs);
    end
end

function check_names (names, count)
    if ~iscellstr (names) || numel (names) ~= count || ...
       ~all (cellfun (@(name) isrow (name) && ~isempty (name), names(:))) || ...
       numel (unique (names)) ~= count
        error ('RNFoundry:InvalidNames', 'Expected %d unique, nonempty names.', count);
    end
end
