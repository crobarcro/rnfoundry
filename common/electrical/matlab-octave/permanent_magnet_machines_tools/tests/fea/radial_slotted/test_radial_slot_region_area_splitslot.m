function test_suite=test_radial_slot_region_area_splitslot()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end
function test_external_splitslot_all_faces_match_femm()
machine=makeFEASlottedMachine('external',true);
r=runBoundedRadialSlotAreaOracle(machine,false);
d=machine.toLegacyStruct();
assertEqual(d.CoilLayers,2); assertEqual(d.yd,1);
roffset=d.Rmo+d.g+d.tc(1)+d.tsb+d.ty/2;
g=radialslotregions(d.thetac,d.thetasg,d.ty,d.tc(1),d.tsb,d.tsg, ...
    roffset,'i','NWindingLayers',2,'SplitSlot',true, ...
    'CoilBaseFraction',d.tc(2)/d.tc(1), ...
    'ShoeCurveControlFrac',d.ShoeCurveControlFrac);
assertEqual(r.PhysicalGeometry.PartitionDiagnostics.PartitionMode,'split-slot');
assertElementsAlmostEqual(r.PhysicalGeometry.CoilLabelLocations,g.CoilLabelLocations,'absolute',2e-15);
assertTrue(prod(r.PhysicalGeometry.CoilLabelLocations(:,2))<0);
assertEqual(numel(r.CoilAreas),2); assertEqual(numel(g.LayerPackAreas),2);
for k=1:2
    relativeError=abs(r.CoilAreas(k)-g.LayerPackAreas(k))/g.LayerPackAreas(k);
    fprintf('area parity external SplitSlot layer=%d analytic=%.16g FEMM=%.16g relative_error=%.6g\n', ...
        k,g.LayerPackAreas(k),r.CoilAreas(k),relativeError);
    assertTrue(relativeError<=1e-3);
end
end

function test_single_layer_both_orientations_and_internal_split()
for orientation={'external','internal'}
    m=makeFEASlottedMachine(orientation{1});
    s=m.toStruct(); w=s.Armature.Winding;
    w.LayerCount=1; w.CoilCount=18; w.BasicCoilCount=3;
    w.BasicPoleCount=2; w.BasicWindingRepetitions=6; w.BasicSlotCount=6;
    w.qcn=1; w.qcd=2;
    w.Layout.Coils=reshape(1:36,6,6);
    w.Layout.Phases=repmat([1;-1;2;-2;3;-3],6,1);
    s.Armature.Winding=w;
    single=rnfoundry.em.rotary.radial.SlottedPMMachine.fromStruct(s);
    for insulated=[false true]
        checkAreas(single,insulated);
    end
end
checkAreas(makeFEASlottedMachine('internal',true),false);
end

function checkAreas(machine,insulated)
r=runBoundedRadialSlotAreaOracle(machine,insulated);
a=rnfoundry.em.rotary.radial.coilRegionAreas(machine,insulated);
assertEqual(numel(r.CoilAreas),numel(a));
assertTrue(all(abs(r.CoilAreas-a)./a<=1e-3));
end

function test_divider_on_curved_base_matches_bounded_femm()
ref=makeTiledSweepMachine('external');
for side={'internal','external'}
    for fraction=[.51 .60]
        d=rnfoundry.em.test.baseInput(side{1},2);
        d.tc(2)=d.tc(1)*fraction;
        d.WindingLayout=ref.Armature.Winding.Layout;
        m=rnfoundry.em.rotary.radial.SlottedPMMachine.fromThicknesses(d);
        checkAreas(m,false);
        checkAreas(m,true);
    end
end
end
