function test_suite = test_tiled_magnetic_sweep()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_external_tiled_sweep()
compareMeshes('external');
end

function test_internal_tiled_sweep()
compareMeshes('internal');
end

function compareMeshes(position)
% This comparison changes the triangulation. The separate conventional
% sweep tests retain the much tighter same-mesh legacy tolerances.
report = benchmarkTiledMagneticSweep(makeTiledSweepMachine(position),10,1);
assertEqual(report.sliding,report.conventional);
for mesh={'conventional','tiled'}
    p = report.(mesh{1}).Provenance;
    assertEqual(p.MeshStrategy,mesh{1});
    assertEqual(p.MotionStrategy,'SlidingMesh');
    assertEqual(p.Rotation,p.MotionStrategy);
    assertEqual(p.RequestedDomainReduction,'Auto');
    assertEqual(p.DomainReduction,'PeriodicSector');
end
p = report.tiled.Provenance;
assertEqual([p.NPolePairs p.NSlots p.SectorCopies],[1 6 6]);
assertEqual(p.InstanceCount,7);
assertEqual(p.OrderingBuildCount,1);
assertEqual(p.MaterializationCount,0);
assertFalse(p.WarmStartUsed(1));
assertTrue(any(p.WarmStartUsed(2:end)));
% A few ulps in nominally duplicate slot positions can change which peak
% the legacy fitter selects. Compare the actual grids and the signed fit.
assertTrue(report.SameSlotPositions);
e = report.Error;
assertTrue(e.PeakPosition.MaxAbsolute <= 2/999);
checkRelative(e.DirectFlux,0.005);
checkRelative(e.PreparedFlux,0.01);
checkRelative(e.SlotA,0.005);
checkRelative(e.SlotB,0.03);
checkRelative(e.GapB,0.04);
checkRelative(e.ToothB,0.07);
checkRelative(e.RadialForce,0.01);
checkRelative(e.CoilArea,1e-8);
checkRelative(e.IronArea,1e-4);
checkRelative(e.Torque,0.07);
checkRelative(e.PreparedTorque,0.07);
end

function checkRelative(metric,limit)
assertTrue(metric.ReferencePeak>0);
assertTrue(metric.MaxAbsolute <= limit*metric.ReferencePeak, ...
    sprintf('Maximum difference %g exceeds %g of reference peak %g.', ...
    metric.MaxAbsolute,limit,metric.ReferencePeak));
end

function test_cogging_refinement()
m=makeTiledSweepMachine('external');
o=struct('MeshStrategy','tiled','CoggingIntervalsPerCycle',3);
a=rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep(m,o);
o.CoggingIntervalsPerCycle=6;
b=rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep(m,o);
d=rnfoundry.em.analysis.compareSweeps(m,a,b);
assertEqual([a.Provenance.NPositions b.Provenance.NPositions],[10 19]);
assertEqual(d.Reference.Sampling.MaxCoggingOrder,2);
assertTrue(isfinite(d.CoggingTorque.RelativeToPeak));
p=rnfoundry.em.rotary.radial.prepareRadialSlottedMagneticModel(m,b);
assertEqual(p.Magnetic.RawCogging,d.Reference);
end
