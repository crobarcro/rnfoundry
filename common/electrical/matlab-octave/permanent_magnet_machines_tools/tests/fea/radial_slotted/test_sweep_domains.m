function test_suite = test_sweep_domains()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_conventional_full_ring()
% Both orientations need a bore and a separate unmeshed sliding band.
for arm={'external','internal'}
    m=makeTiledSweepMachine(arm{1});
    [d,o]=rnfoundry.em.rotary.radial.prepareMagneticSweep(m, ...
        struct('DomainReduction','FullMachine'));
    [input,drawing]=rnfoundry.em.rotary.radial.buildMagneticSweepMesh(m,d,o);
    assertEqual([drawing.NDrawnPoles drawing.NDrawnSlots],[12 36]);
    assertFalse(any(strcmp({input.BlockLabels.BlockType},'<No Mesh>')));
    assertEqual(numel(input.Holes),2);
    assertEqual(input.Holes(1).Coords,[d.Rgm 0]);
    assertEqual(input.Holes(2).Coords,[0 0]);
    analysis=rnfoundry.em.fea.XFemmSessionAnalysis(input);
    cleanup=onCleanup(@() delete(analysis));
    assertTrue(analysis.Session.mesh()>0);
    clear cleanup
end
end

function test_tiled_full_machine_still_uses_both_templates()
m=makeTiledSweepMachine('external');
o=struct('MeshStrategy','tiled','DomainReduction','FullMachine','NPositions',2);
raw=rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep(m,o);
p=raw.Provenance;
assertEqual(p.MeshStrategy,'tiled');
assertEqual(p.MotionStrategy,'SlidingMesh');
assertEqual(p.DomainReduction,'FullMachine');
assertEqual(p.RequestedDomainReduction,'FullMachine');
assertEqual([p.NPolePairs p.NSlots p.SectorCopies p.InstanceCount],[6 36 1 42]);
assertTrue(all(isfinite(raw.CoggingTorque)));
end

function test_explicit_periodic_sector_uses_both_winding_layers()
s=makeTiledSweepMachine('internal').toStruct();
s.Armature.Winding.Layout.Phases(7:12:end,2)=-s.Armature.Winding.Layout.Phases(7:12:end,2);
m=rnfoundry.em.rotary.radial.SlottedPMMachine.fromStruct(s);
for mesh={'conventional','tiled'}
    [d,o]=rnfoundry.em.rotary.radial.prepareMagneticSweep(m, ...
        struct('MeshStrategy',mesh{1},'DomainReduction','PeriodicSector'));
    [~,drawing]=rnfoundry.em.rotary.radial.buildMagneticSweepMesh(m,d,o);
    assertEqual([drawing.NDrawnPoles drawing.NDrawnSlots],[4 12]);
end
end

function test_eccentric_force_reports_full_machine_remesh()
m=makeFEASlottedMachine('external');
r=rnfoundry.em.rotary.radial.runRadialSlottedGapForceSweep(m, ...
    struct('Displacements',0.45*m.g));
assertEqual(r.Provenance.MeshStrategy,'conventional');
assertEqual(r.Provenance.MotionStrategy,'Remesh');
assertEqual(r.Provenance.DomainReduction,'FullMachine');
assertEqual(r.Provenance.SectorCopies,1);
assertTrue(isfinite(r.ClosingForce));
end
