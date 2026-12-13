function Test_tiledwindingoverrides_RADIAL_SLOTTED ()
% Validate a two-layer winding, including a reversed prototype layer.
    design.Phases = 3;
    design.Qs = 6;
    design.CoilLayers = 2;
    design.WindingLayout.Phases = [1 -3; -2 1; 3 -2; -1 3; 2 -1; -3 2];
    result = tiledwindingoverrides_RADIAL_SLOTTED (design);
    assert (isequal (result{1}.circuit, {'1','2','3','1','2','3'}));
    assert (isequal (result{2}.turnScale, [1 -1 1 -1 1 -1]));
    custom = tiledwindingoverrides_RADIAL_SLOTTED (design, 'slots', ...
        {'top', 'bottom'}, {'a', 'b', 'c'});
    assert (strcmp (custom{2}.label, 'bottom'));
    assert (isequal (custom{2}.circuit, {'c','a','b','c','a','b'}));

    design.Qs = 36;
    design.WindingLayout.Phases = repmat (design.WindingLayout.Phases, 6, 1);
    start = tic ();
    for k = 1:100
        result = tiledwindingoverrides_RADIAL_SLOTTED (design);
    end
    fprintf ('100 winding maps for 36 slots took %.4g s\n', toc (start));
    for layer = 1:2
        assigned = str2double (result{layer}.circuit) .* result{layer}.turnScale ...
                   .* sign (design.WindingLayout.Phases(1, layer));
        assert (isequal (assigned, design.WindingLayout.Phases(:, layer).'));
    end
    for bad = [0 4 -4]
        design.WindingLayout.Phases(2, 1) = bad;
        try
            tiledwindingoverrides_RADIAL_SLOTTED (design);
            error ('Invalid phase accepted');
        catch err
            assert (strcmp (err.identifier, 'RNFoundry:InvalidPhase'));
        end
    end
end
