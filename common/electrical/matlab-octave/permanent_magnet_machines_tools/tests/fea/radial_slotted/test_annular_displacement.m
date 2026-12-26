function test_suite=test_annular_displacement()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_reject_poor_geometry_without_sampling_an_old_field()
m=makeTiledSweepMachine('external');
o=struct('MeshStrategy','tiled','Displacements',.95*m.g,'QualityLimits',[.9 0 0]);
assertExceptionThrown(@()rnfoundry.em.rotary.radial.runRadialSlottedGapForceSweep(m,o), ...
    'rnfoundry:em:AnnularPlacementFailed');
end

function test_single_session_reuses_ordering_and_returns_to_centre()
m=makeTiledSweepMachine('external');
before=m.toStruct();
o=struct('MeshStrategy','tiled','Displacements',[0 .45 0]*m.g);
[r,t]=rnfoundry.em.rotary.radial.runRadialSlottedGapForceSweep(m,o);
p=r.Provenance;
assertEqual(m.toStruct(),before);
assertEqual(p.MotionStrategy,'AnnularDisplacement');
assertEqual(p.DomainReduction,'FullMachine');
assertEqual(p.SectorCopies,1);
assertTrue(all(p.OrderingBuildCount==1) && all(p.NodeCount==p.NodeCount(1)));
assertFalse(p.WarmStartUsed(1));
assertTrue(any(p.WarmStartUsed(2:end)));
assertTrue(all(p.MinimumAngleDegrees>0 & p.MinimumAreaRatio>0));
assertElementsAlmostEqual(p.CollarClearance,p.PhysicalClearance-.002*m.g,'absolute',1e-12);
assertTrue(t.Total>=sum(t.Sample) && t.Setup>0);
assertEqual(r.ClosingForce,abs(r.ForceX));
assertTrue(abs(r.ForceX(2)+720.47717)<.02*720.47717);
assertTrue(abs(r.ForceX(3)-r.ForceX(1))<1e-4);
assertTrue(abs(r.ForceY(3)-r.ForceY(1))<1e-4);
end
