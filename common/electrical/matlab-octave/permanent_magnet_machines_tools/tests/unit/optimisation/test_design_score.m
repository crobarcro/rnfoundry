function test_suite=test_design_score()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function e=evaluation()
p=makeEvaluationFixture();
s=struct('Time',linspace(0,.004,81),'InitialAngle',.2,'Speed',30, ...
    'NoOfMachines',2,'LoadResistance',.4,'LoadInductance',.004);
ev=rnfoundry.em.optim.DesignEvaluator(struct('LoadSource','scenario','Scenario',s));
e=ev.evaluatePrepared(p);
if ~e.Valid, error('%s',e.Failure.Message); end
end

function o=costOptions()
o=struct('Objective','CostPerWatt','Boundary','AC','Prices', ...
    struct('Copper',10,'Magnet',65,'FieldIron',2,'ArmatureIron',3,'FixedCost',100));
end

function test_physical_objective_and_portable_inputs()
e=evaluation();
a=e.Runs.Summary;
o=struct('Boundary','AC','Objective','MaximiseExport');
s=rnfoundry.em.optim.score(e,o);
assertTrue(s.Valid && s.Feasible);
assertEqual(s.Total,-a.Terminal.ActivePower);
assertTrue(s.ExportPower>s.Metrics.PowerLoadMean);
assertEqual(s.Metrics.VoltageGenTerminalPhaseRms,a.Terminal.VoltageRMS);
assertTrue(a.Legacy.VoltageGenTerminalPhaseRms>max(a.Terminal.VoltageRMS));
x=rnfoundry.em.optim.scoreInputs(e);
path=[tempname '.mat'];
cleanup=onCleanup(@()delete(path)); %#ok<NASGU>
save(path,'x','-v7');
stored=load(path);
assertTrue(isequaln(s,rnfoundry.em.optim.score(stored.x,o)));
o.Limits=struct('max_JCoilRms',max(a.CurrentDensity.RMS)/2);
s=rnfoundry.em.optim.score(x,o);
assertTrue(s.Valid && ~s.Feasible);
assertTrue(s.Total>s.BaseScore);
assertEqual(s.Penalties.Value,max(a.CurrentDensity.RMS));
o.Boundary='DC';
s=rnfoundry.em.optim.score(x,o);
assertFalse(s.Valid);
assertTrue(isinf(s.Total));
end

function test_prices_scaling_finance_and_invalid_export()
e=evaluation(); x=rnfoundry.em.optim.scoreInputs(e);
o=costOptions();
c=rnfoundry.em.optim.score(x,o);
mass=e.MassProperties;
total=100+e.Copies*(10*mass.Armature.Winding.Mass+65*mass.Field.Magnet.Mass+ ...
    2*mass.Field.BackIron.Mass+3*mass.Armature.Iron.Mass);
assertElementsAlmostEqual(c.Cost.Total,total,'relative',1e-12);
assertElementsAlmostEqual(c.Total,total/c.ExportPower,'relative',1e-12);
assertEqual(c.Metrics.TotalMass,e.Copies*mass.Total);
assertTrue(isequaln(c,rnfoundry.em.optim.score(x,o)));
o.Objective='LevelisedCost';
for rate=[0 .05]
    o.Finance=struct('DiscountRate',rate,'ProjectYears',20,'CapacityFactor',.6);
    c=rnfoundry.em.optim.score(x,o);
    ref=amortizedenergycostperkwhr(total,c.ExportPower,rate,20,.6);
    assertElementsAlmostEqual(c.Total,ref,'relative',1e-12);
end
for watts=[0 -100]
    x.Duty.MeanPower.Terminal=watts;
    c=rnfoundry.em.optim.score(x,o);
    assertFalse(c.Valid);
    assertTrue(isinf(c.Total));
end
end

function test_aliases_thresholds_and_penalty_order()
m=struct('JCoilRms',110,'EMFPhaseRms',[99 100.01],'TotalMass',4,'TorquePeak',2);
limits=struct('max_TotalMass',4,'max_EMFPhaseRms',100,'maxAllowedJrms',100);
t=rnfoundry.em.optim.penalties(m,limits,100);
assertEqual({t.Metric},{'JCoilRms','EMFPhaseRms','TotalMass'});
assertElementsAlmostEqual([t.Contribution],[110 100.01 0],'absolute',1e-10);
limits.max_JCoilRms=101;
assertExceptionThrown(@()rnfoundry.em.optim.penalties(m,limits,100),'rnfoundry:em:ConflictingLimits');
assertExceptionThrown(@()rnfoundry.em.optim.penalties(m,struct('max_Stress',42),1),'rnfoundry:em:InvalidLimits');
for value=[90 99.99 100 100.01 110]
    d.JCoilRms=value;
    for kind={'upper','lower','target'}
        switch kind{1}
            case 'upper', key='max_JCoilRms';
            case 'lower', key='min_JCoilRms';
            case 'target', key='target_JCoilRms';
        end
        options=struct(); options.(key)=100;
        options.([key '_penfactor'])=[.7 .2];
        legacy=addpenalty_AM(d,options,kind{1},'JCoilRms',100,100);
        t=rnfoundry.em.optim.penalties(d,options,100);
        assertElementsAlmostEqual(100+sum([t.Contribution]),legacy,'absolute',1e-10);
    end
end
end

function test_insufficient_orders_and_unavailable_data()
e=evaluation(); o=costOptions();
for key={'max_CoggingTorquePeak','max_VoltagePercentTHD','max_FundamentalReactivePower'}
    o.Limits=struct(key{1},100);
    s=rnfoundry.em.optim.score(e,o);
    assertFalse(s.Valid);
    assertFalse(s.Penalties.Available);
    assertTrue(isinf(s.Total));
end
o.RequiredCoggingOrder=1;
o.Limits=struct('max_CoggingTorquePeak',100);
s=rnfoundry.em.optim.score(e,o);
assertTrue(s.Valid);
assertEqual(s.Penalties.Value,max(abs([e.Intrinsic.Cogging.Minimum e.Intrinsic.Cogging.Maximum])));
e.Valid=false; e.Failure=struct('Message','premature stop');
s=rnfoundry.em.optim.score(e,o);
assertTrue(isinf(s.Total));
assertEqual(s.Reason,'premature stop');
end

function test_dc_import_and_rectifier_boundary()
p=makeEvaluationFixture();
s=struct('Time',linspace(0,.01,41),'Speed',0, ...
    'Rectifier',rnfoundry.em.rotary.ActiveRectifier(24,.01,[3 3],[20 20],[0 1]));
ev=rnfoundry.em.optim.DesignEvaluator(struct('Scenario',s,'LoadSource','scenario'));
e=ev.evaluatePrepared(p);
o=struct('Objective','MaximiseExport','Boundary','DC');
r=rnfoundry.em.optim.score(e,o);
assertTrue(r.Valid && r.Total>0);
assertElementsAlmostEqual(r.ExportPower,e.Duty.MeanPower.Terminal-e.Duty.MeanPower.Conduction,'absolute',1e-12);
assertTrue(isnan(r.Efficiency));
end

function test_fixed_population_matches_legacy_cost_and_ranking()
x=rnfoundry.em.optim.scoreInputs(evaluation());
o=costOptions();
o.Prices.FixedCost=0;
o.Limits=struct('max_TotalMass',x.Copies*x.MassProperties.Total*1.02);
s=struct('Evaluation',struct('CopperCost',10,'MagnetCost',65,'FieldIronCost',2, ...
    'ArmatureIronCost',3,'CostScaleFactor',1),'basescorefcn',@costscore_AM, ...
    'max_TotalMass',o.Limits.max_TotalMass);
% Hold all measurement conventions identical to isolate scoring semantics.
powers=[105 120 98];
scales=[1 1.1 .9];
for k=1:3
    y=x; y.Duty.MeanPower.Terminal=powers(k);
    y.MassProperties.Total=scales(k)*x.MassProperties.Total;
    y.MassProperties.Armature.Winding.Mass=scales(k)*x.MassProperties.Armature.Winding.Mass;
    r=rnfoundry.em.optim.score(y,o);
    d=struct('PowerLoadMean',powers(k),'TotalMass',y.Copies*y.MassProperties.Total, ...
        'CopperMass',y.Copies*y.MassProperties.Armature.Winding.Mass, ...
        'MagnetMass',y.Copies*y.MassProperties.Field.Magnet.Mass, ...
        'FieldIronMass',y.Copies*y.MassProperties.Field.BackIron.Mass, ...
        'ArmatureIronMass',y.Copies*y.MassProperties.Armature.Iron.Mass);
    old(k)=machinescore_RADIAL_SLOTTED(d,s); %#ok<AGROW>
    current(k)=r.Total; %#ok<AGROW>
end
assertElementsAlmostEqual(current,old,'relative',1e-12);
[~,order]=sort(current); [~,ref]=sort(old);
assertEqual(order,ref);
end

function test_resolved_harmonics_and_direction()
p=makeEvaluationFixture();
q=struct('Scenario',struct('Time',linspace(0,.12,401),'Speed',-20, ...
    'LoadResistance',.4),'LoadSource','scenario','Analysis',struct('MaximumOrder',3));
ev=rnfoundry.em.optim.DesignEvaluator(q);
e=ev.evaluatePrepared(p);
assertTrue(e.Valid);
o=struct('Objective','MaximiseExport','Boundary','AC','Limits', ...
    struct('max_VoltagePercentTHD',100,'max_CurrentPercentTHD',100, ...
    'max_FundamentalReactivePower',100));
s=rnfoundry.em.optim.score(e,o);
assertTrue(s.Valid);
cycles=e.Runs.Summary.ElectricalCycles.Cycles;
assertElementsAlmostEqual(s.Penalties(2).Value,100*max([cycles.VoltageTHD]),'absolute',1e-10);
assertTrue(all([cycles.Direction]==-1));
end

function test_legacy_inconsistencies_are_isolated()
o=struct('Evaluation',struct('CopperCost',10));
d=costestimate_AM(struct('CopperMass',2),o);
again=costestimate_AM(d,o);
assertEqual([d.CostEstimate again.CostEstimate],[20 40]);
d.OptimInfo.BaseScore=100; d.JCoilRms=110;
limits=struct('maxAllowedJrms',100);
[first,d,resolved]=electricalpenalties_AM(d,limits,100);
second=electricalpenalties_AM(d,resolved,100);
modern=rnfoundry.em.optim.penalties(d,limits,100);
assertElementsAlmostEqual([first second 100+modern.Contribution],[100 210 210],'absolute',1e-10);
end
