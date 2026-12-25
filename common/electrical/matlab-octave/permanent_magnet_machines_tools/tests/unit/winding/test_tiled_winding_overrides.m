function test_suite = test_tiled_winding_overrides()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_standalone_tiled_winding_regression()
% Run the original sign, naming, reconstruction and invalid phase checks.
Test_tiledwindingoverrides_RADIAL_SLOTTED();
end

function test_one_record_per_layer_covers_the_entire_winding()
design.Phases = 3;
design.Qs = 36;
design.CoilLayers = 1;
design.WindingLayout.Phases = repmat([-1;2;-3;1;-2;3],6,1);
out = tiledwindingoverrides_RADIAL_SLOTTED(design,'slots',{'side'},{'A';'B';'C'});
assertEqual(numel(out),1);
assertEqual(out{1}.tile,'slots');
assertEqual(out{1}.label,'side');
assertEqual(out{1}.circuit,repmat({'A','B','C'},1,12));
assertEqual(out{1}.turnScale,repmat([1 -1],1,18));
end

function test_unpopulated_slot_layers_are_rejected()
design.Phases = 3;
design.Qs = 6;
design.CoilLayers = 1;
for slot = [1 6]
    design.WindingLayout.Phases = [1;-2;3;-1;2;-3];
    design.WindingLayout.Phases(slot) = NaN;
    % validateattributes uses different identifiers in MATLAB and Octave.
    assertExceptionThrown(@() tiledwindingoverrides_RADIAL_SLOTTED(design));
end
end
