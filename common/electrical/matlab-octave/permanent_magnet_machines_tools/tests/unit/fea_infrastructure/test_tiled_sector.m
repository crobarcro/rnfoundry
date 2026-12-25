function test_suite = test_tiled_sector()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_whole_pairs_and_signed_slots()
s = makeExternalSlottedMachine().toStruct();
phases = repmat([1 -2; -3 1; 2 -3; -1 2; 3 -1; -2 3],6,1);
s.Armature.Winding.Layout.Phases = phases;
m = rnfoundry.em.rotary.radial.SlottedPMMachine.fromStruct(s);
[sector,overrides,turns] = rnfoundry.em.rotary.radial.resolveTiledSector(m);
assertEqual([sector.PolePairs sector.Slots sector.Copies],[1 6 6]);
assertEqual(sector.Closure,'periodic');
assertElementsAlmostEqual(sector.Angle,pi/3,'absolute',1e-14);
for k=1:2
    o = overrides{k};
    assertEqual(o.tile,'armature');
    signed = str2double(o.circuit) .* o.turnScale .* sign(turns(k));
    assertEqual(repmat(signed,1,sector.Copies),phases(:,k).');
end
end

function test_sign_change_in_second_layer_doubles_sector()
s = makeInternalSlottedMachine().toStruct();
s.Armature.Winding.Layout.Phases(7:12:end,2) = 1;
m = rnfoundry.em.rotary.radial.SlottedPMMachine.fromStruct(s);
[sector,overrides] = rnfoundry.em.rotary.radial.resolveTiledSector(m);
assertEqual([sector.PolePairs sector.Slots sector.Copies],[2 12 3]);
assertEqual(overrides{2}.turnScale,[ones(1,6) -1 ones(1,5)]);
end

function test_last_slot_breaks_symmetry()
s = makeExternalSlottedMachine().toStruct();
s.Armature.Winding.Layout.Phases(end,1) = 2;
m = rnfoundry.em.rotary.radial.SlottedPMMachine.fromStruct(s);
[sector,overrides] = rnfoundry.em.rotary.radial.resolveTiledSector(m);
assertEqual([sector.PolePairs sector.Slots sector.Copies],[6 36 1]);
assertEqual(sector.Closure,'closed');
assertEqual(overrides{1}.circuit{end},'2');
assertEqual(numel(overrides{2}.turnScale),36);
for mesh={'conventional','tiled'}
    opts=struct('MeshStrategy',mesh{1},'DomainReduction','PeriodicSector');
    assertExceptionThrown(@() rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep( ...
        m,opts),'rnfoundry:em:NoPeriodicSector');
end
end

function test_force_full_machine_without_changing_the_winding()
m = makeExternalSlottedMachine();
before = m.toStruct();
[sector,overrides,turns] = rnfoundry.em.rotary.radial.resolveTiledSector(m,'FullMachine');
assertEqual([sector.PolePairs sector.Slots sector.Copies],[6 36 1]);
assertEqual(sector.Closure,'closed');
assertEqual(sector.Angle,2*pi);
[whole,fullTurns] = rnfoundry.em.rotary.radial.tiledWindingOverrides(m,'armature');
assertEqual(overrides,whole);
assertEqual(turns,fullTurns);
periodic = rnfoundry.em.rotary.radial.resolveTiledSector(m,'PeriodicSector');
assertEqual(periodic,rnfoundry.em.rotary.radial.resolveMagneticSweepDomain(m,'PeriodicSector'));
assertEqual(periodic.Copies,6);
assertEqual(m.toStruct(),before);
end

function test_a_single_layer_keeps_all_slot_sides()
s = makeExternalSlottedMachine().toStruct();
w = s.Armature.Winding;
w.LayerCount = 1;
w.CoilCount = 18;
w.BasicCoilCount = 3;
w.BasicPoleCount = 2;
w.BasicWindingRepetitions = 6;
w.BasicSlotCount = 6;
w.qcd = 2;
w.Layout.Phases = repmat([-1;3;-2;1;-3;2],6,1);
w.Layout.Coils = reshape(1:36,6,6);
s.Armature.Winding = w;
m = rnfoundry.em.rotary.radial.SlottedPMMachine.fromStruct(s);
[sector,overrides,turns] = rnfoundry.em.rotary.radial.resolveTiledSector(m);
assertEqual(sector.Slots,6);
assertEqual(numel(overrides),1);
assertEqual(turns,-20);
assertEqual(overrides{1}.circuit,{'1','3','2','1','3','2'});
assertEqual(overrides{1}.turnScale,[1 -1 1 -1 1 -1]);
end

function test_unpopulated_last_slot_is_rejected_before_meshing()
s = makeExternalSlottedMachine().toStruct();
s.Armature.Winding.Layout.Phases(end,2) = NaN;
m = rnfoundry.em.rotary.radial.SlottedPMMachine.fromStruct(s);
assertExceptionThrown(@() rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep( ...
    m,struct('MeshStrategy','tiled')),'rnfoundry:em:UnpopulatedSlotLayer');
end
