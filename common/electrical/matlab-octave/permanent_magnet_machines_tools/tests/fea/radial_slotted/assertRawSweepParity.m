function assertRawSweepParity(position)
machine=makeFEASlottedMachine(position); before=machine.toStruct();
options=struct('CollectCoreField',true,'NPositions',3,'AirGapMaterial','Air');
legacy=runLegacyRawMagneticSweep(machine,options);
% Exercise the historical alias and the default against the same legacy oracle.
if strcmp(position,'external'), options.MeshStrategy='sliding'; end
modern=rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep(machine,options);
assertEqual(modern.Provenance.MeshStrategy,'conventional');
assertEqual(modern.Provenance.MotionStrategy,'SlidingMesh');
assertEqual(modern.Provenance.DomainReduction,'PeriodicSector');
assertEqual(machine.toStruct(),before);
assertElementsAlmostEqual(modern.Positions,legacy.Positions,'absolute',1e-13);
assertElementsAlmostEqual(machine.thetap*modern.Positions,legacy.PhysicalAngles,'absolute',1e-13);
assertClose(modern.CoggingTorque,legacy.CoggingTorque,1e-8,1e-6);
assertClose(modern.DirectFluxLinkage,legacy.DirectFluxLinkage,1e-10,1e-6);
assertClose(modern.ToothFluxDensity,legacy.ToothFluxDensity,1e-8,1e-6);
assertClose(modern.SlotVectorPotential.Position,legacy.SlotVectorPotential.Position,1e-12,1e-9);
assertClose(modern.SlotVectorPotential.Integral,legacy.SlotVectorPotential.Integral,1e-10,1e-6);
assertClose(modern.SlotFlux.Position,legacy.SlotFlux.Position,1e-12,1e-9);
assertClose(modern.SlotFlux.Integral,legacy.SlotFlux.Integral,1e-10,1e-6);
assertClose(modern.AirGapField.Magnitude,legacy.AirGapField.Magnitude,1e-8,1e-6);
assertClose(modern.CoreField.Bx,legacy.CoreField.Bx,1e-9,1e-6);
assertClose(modern.CoreField.By,legacy.CoreField.By,1e-9,1e-6);
assertClose(modern.CoreField.dV,legacy.CoreField.dV(:),1e-16,1e-13);
assertClose(modern.CoreField.Centroids,[legacy.CoreField.meshx legacy.CoreField.meshy],1e-14,1e-13);
assertClose(modern.SlotVectorPotential.MeasuredLayerAreas,legacy.CoilAreas,1e-12,1e-7);
assertClose(modern.CoilArea,legacy.CoilArea,1e-12,1e-7);
assertClose(modern.ArmatureIronArea,legacy.ArmatureIronArea,1e-12,1e-7);
assertClose(modern.PerPoleRadialForce,legacy.PerPoleRadialForce,1e-7,1e-6);
end

function assertClose(a,b,absoluteTolerance,relativeTolerance)
limit=absoluteTolerance+relativeTolerance*max([1;abs(b(:))]);
assertTrue(isequal(size(a),size(b))&&all(abs(a(:)-b(:))<=limit));
end
