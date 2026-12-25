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

function test_machine_export_reconstructs_signed_turns_without_mutation()
s = makeExternalSlottedMachine().toStruct();
s.Armature.Winding.Layout.Phases = repmat([1 -3; -2 1; 3 -2; -1 3; 2 -1; -3 2],6,1);
machine = rnfoundry.em.rotary.radial.SlottedPMMachine.fromStruct(s);
[out,turns] = rnfoundry.em.rotary.radial.tiledWindingOverrides(machine);
assertEqual(out,tiledwindingoverrides_RADIAL_SLOTTED(machine.toLegacyStruct()));
assertEqual(turns,[20 -20]);
for layer = 1:2
    phases = s.Armature.Winding.Layout.Phases(:,layer).';
    assertEqual(str2double(out{layer}.circuit),abs(phases));
    assertEqual(turns(layer) .* out{layer}.turnScale,20 .* sign(phases));
end
assertEqual(machine.toStruct(),s);
end

function test_internal_armature_with_custom_names()
machine = makeInternalSlottedMachine();
names = {'slots',{'top','bottom'},{'A','B','C'}};
out = rnfoundry.em.rotary.radial.tiledWindingOverrides(machine,names{:});
assertEqual(out,tiledwindingoverrides_RADIAL_SLOTTED(machine.toLegacyStruct(),names{:}));
end

function test_export_rejects_unpopulated_slot_layers()
s = makeExternalSlottedMachine().toStruct();
for slot = [1 36]
    s.Armature.Winding.Layout.Phases(slot,2) = NaN;
    machine = rnfoundry.em.rotary.radial.SlottedPMMachine.fromStruct(s);
    assertExceptionThrown(@() rnfoundry.em.rotary.radial.tiledWindingOverrides(machine), ...
        'rnfoundry:em:UnpopulatedSlotLayer');
    s.Armature.Winding.Layout.Phases(slot,2) = -1;
end
end

function test_export_requires_a_canonical_machine()
assertExceptionThrown(@() rnfoundry.em.rotary.radial.tiledWindingOverrides(struct()), ...
    'rnfoundry:em:InvalidTiledMachine');
end
