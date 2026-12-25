function test_suite = test_tiled_closed_ring()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_broken_repeat_meshes_a_closed_ring()
% Break one winding sign at the far end of the proposed sixth copy.
s = makeTiledSweepMachine('external').toStruct();
s.Armature.Winding.Layout.Phases(end,2) = -s.Armature.Winding.Layout.Phases(end,2);
machine = rnfoundry.em.rotary.radial.SlottedPMMachine.fromStruct(s);
[d,o] = rnfoundry.em.rotary.radial.prepareMagneticSweep(machine,struct('MeshStrategy','tiled'));
[input,drawing] = rnfoundry.em.rotary.radial.buildMagneticSweepMesh(machine,d,o);
assertEqual([drawing.NDrawnPoles drawing.NDrawnSlots],[12 36]);
for k=1:2
    assertEqual(input.tiles{k}.repeat.closure,'closed');
end
analysis = rnfoundry.em.fea.XFemmSessionAnalysis(input);
cleanup = onCleanup(@() delete(analysis));
filename = analysis.FemFileName;
analysis.Session.setNativeInstanced(true);
assertTrue(analysis.Session.mesh()>0);
info = analysis.Session.instancedInfo();
assertEqual(info.instanceCount,42);
clear cleanup
assertFalse(exist(filename,'file')==2);
end
