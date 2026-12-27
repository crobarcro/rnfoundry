function test_suite=test_design_evaluation()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_candidate_to_duty_profile()
rnfoundry.em.test.ensureLegacyWindingLayout();
chrom=[.32;.8;.2;.1;.5;.002;.1;2;.8;.7;.6;.4;.05;5.2;.025;.7];
for side={'external','internal'}
    space=rnfoundry.em.optim.RadialSlottedDesignSpace(struct('ArmatureType',side{1}));
    ref=makeTiledSweepMachine(side{1});
    d=ref.toLegacyStruct();
    q(1)=struct('LoadSource','candidate','Scenario',struct('Time',linspace(0,.01,81),'Speed',30));
    q(2)=struct('LoadSource','open','Scenario',struct('Time',linspace(0,.005,21),'Speed',-30));
    pre=struct('Magnetic',struct('MeshStrategy','tiled'),'IncludeLosses',false);
    opts=struct('Preparation',pre,'KeepRaw',true,'KeepHistories',true);
    evaluator=rnfoundry.em.optim.DesignEvaluator(q,opts);
    bad=evaluator.evaluate(space,chrom);
    assertEqual(bad.Failure.Identifier,'rnfoundry:em:MissingEvaluationMaterial');
    opts.BuildData=struct('MagFEASimMaterials',d.MagFEASimMaterials);
    evaluator=rnfoundry.em.optim.DesignEvaluator(q,opts);
    e=evaluator.evaluate(space,chrom);
    if ~e.Valid, error('%s: %s',e.Stage,e.Failure.Message); end
    assertEqual(e.Provenance.Magnetic.MeshStrategy,'tiled');
    assertEqual(e.Raw.Magnetic.Provenance,e.Provenance.Magnetic);
    assertTrue(~isempty(e.Repair.Applied));
    assertEqual(e.Runs(1).Resolved.RlVRp,10);
    assertEqual(e.Runs(2).Summary.Terminal.ActivePower,0);
    s=q(1).Scenario;
    s.IncludeLosses=false;
    s.LoadResistance=10*e.Prepared.Circuit.ReferenceDCPhaseResistance;
    [r,a]=rnfoundry.em.rotary.radial.simulate(e.Prepared,s);
    assertTrue(a.Terminal.ActivePower>0);
    assertElementsAlmostEqual(r.PhaseCurrent,e.Runs(1).History.PhaseCurrent,'absolute',1e-10);
    assertElementsAlmostEqual(e.Duty.MeanPower.Terminal,2*a.Terminal.ActivePower/3,'absolute',1e-8);
    score=rnfoundry.em.optim.score(e,struct('Boundary','AC','Objective','MaximiseExport'));
    assertTrue(score.Valid && score.Feasible);
    assertEqual(score.Total,-e.Duty.MeanPower.Terminal);
end
end
