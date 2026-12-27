function test_suite=test_prepared_annular_dynamics()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_full_preparation_and_loaded_shaft()
% Full stack with both FEA motion types and independent domain choices.
m=makeTiledSweepMachine('external');
before=m.toStruct();
options.Magnetic=struct('MeshStrategy','tiled');
options.GapForce=struct('MotionStrategy','AnnularDisplacement');
[p,raw]=rnfoundry.em.rotary.radial.prepare(m,options);
assertEqual(raw.GapForce.Provenance.DomainReduction,'FullMachine');
assertEqual(raw.Magnetic.Provenance.MotionStrategy,'SlidingMesh');
assertEqual(raw.GapForce.Provenance.MotionStrategy,'AnnularDisplacement');
assertEqual(numel(raw.GapForce.Displacements),4);
assertTrue(all(raw.GapForce.Provenance.OrderingBuildCount==1));
assertTrue(abs(p.GapForce.evaluate(.95*m.g)-1506)<45);
s=struct('Time',linspace(0,.003,11),'AppliedTorque',5,'InitialSpeed',30, ...
    'AdditionalInertia',.05,'Damping',.01,'RlVRp',2);
[r,report]=rnfoundry.em.rotary.radial.simulate(p,s);
evaluator=rnfoundry.em.optim.DesignEvaluator(struct('LoadSource','scenario','Scenario',s));
e=evaluator.evaluatePrepared(p);
assertTrue(e.Valid);
assertElementsAlmostEqual(e.Duty.MeanPower.Terminal,report.Terminal.ActivePower,'absolute',1e-8);
assertTrue(report.Energy.CoreLoss.Net>0 && report.Energy.WindingLoss.Net>0);
assertTrue(abs(report.Residual.Conversion)<1e-9);
assertTrue(r.ReachedEnd && all(r.Power.CoreLoss>0) && any(r.Power.Copper>0));
assertTrue(all(r.Torque.CoreLoss<=0) && any(r.Torque.WindingLoss<0));
assertElementsAlmostEqual(r.Torque.Total.*r.Speed, ...
    -r.Power.Converted-r.Power.CoreLoss-r.Power.WindingLoss,'absolute',1e-8);
assertElementsAlmostEqual((.05+m.NStages*p.MassProperties.Field.PolarMomentOfInertia)*r.Acceleration, ...
    5-.01*r.Speed+r.Torque.Total,'absolute',1e-9);
assertEqual(p.Machine.toStruct(),before);
assertEqual(m.toStruct(),before);
end
