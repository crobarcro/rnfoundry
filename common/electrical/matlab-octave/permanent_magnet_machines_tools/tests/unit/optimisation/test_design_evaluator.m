function test_suite=test_design_evaluator()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_direct_equivalence_and_reuse()
p=makeEvaluationFixture();
q=struct('LoadSource','scenario','Scenario',struct('Time',linspace(0,.004,41), ...
    'Speed',30,'RlVRp',2),'Analysis',struct('TimeWindow',[.001 .004]));
q(2)=q;
q(2).Scenario=rmfield(q(1).Scenario,'RlVRp');
q(2).Scenario.LoadResistance=2*p.Circuit.ReferenceDCPhaseResistance;
q(2).Analysis.TimeWindow=[0 .004];
ev=rnfoundry.em.optim.DesignEvaluator(q,struct('KeepHistories',true));
e=ev.evaluatePrepared(p);
if ~e.Valid, error('%s',e.Failure.Message); end
s=q(1).Scenario; s.IncludeLosses=false;
[r,a]=rnfoundry.em.rotary.radial.simulate(p,s,q(1).Analysis);
assertEqual(e.Runs(1).History.PhaseCurrent,r.PhaseCurrent);
assertEqual(e.Runs(2).History.PhaseCurrent,r.PhaseCurrent);
assertEqual(e.Runs(1).Summary.Terminal.ActivePower,a.Terminal.ActivePower);
expected=(a.Energy.Terminal.Net+trapz(r.Time,r.Power.Terminal))/.007;
assertElementsAlmostEqual(e.Duty.MeanPower.Terminal,expected,'absolute',1e-10);
assertEqual(e.Stage,'complete');
assertTrue(isempty(e.Raw));
q(1).Weight=1; q(2).Weight=3;
ev=rnfoundry.em.optim.DesignEvaluator(q);
w=ev.evaluatePrepared(p);
assertEqual(w.Duty.Shares,[.25 .75]);
assertTrue(isempty(w.Runs(1).History));
assertElementsAlmostEqual(w.Duty.MeanPower.Terminal,.25*a.Terminal.ActivePower+ ...
    .75*e.Runs(2).Summary.Terminal.ActivePower,'absolute',1e-10);
end

function test_preflight_and_load_source()
p=makeEvaluationFixture();
s=struct('Time',[0 .01],'Speed',30);
q=struct('Scenario',s,'LoadSource','candidate');
id='rnfoundry:em:InvalidOperatingPoint';
for useRatio=[true false]
    space=rnfoundry.em.optim.RadialSlottedDesignSpace(struct('UseResistanceRatio',useRatio));
    c=space.decode(ones(16,1));
    points=rnfoundry.em.optim.resolveOperatingPoints(p.Machine,q,c,false);
    assertEqual(isfield(points.Scenario,'RlVRp'),useRatio);
    assertEqual(isfield(points.Scenario,'LoadResistance'),~useRatio);
end
q.Scenario.TerminalVoltage=zeros(3,1);
assertExceptionThrown(@()rnfoundry.em.optim.resolveOperatingPoints(p.Machine,q,c,false),id);
q.Scenario=s; q.LoadSource='scenario';
ev=rnfoundry.em.optim.DesignEvaluator(q);
e=ev.evaluatePrepared(p);
assertEqual(e.Failure.Identifier,id);
q.LoadSource='open';
q(2)=q;
q(2).Scenario.IncludeLosses=true;
ev=rnfoundry.em.optim.DesignEvaluator(q);
e=ev.evaluatePrepared(p);
assertEqual(e.Failure.Identifier,'rnfoundry:em:MissingPreparedLosses');
assertTrue(isempty(e.Runs));
q(2).Scenario=s; q(2).Analysis=struct('MaximumOrder',0);
ev=rnfoundry.em.optim.DesignEvaluator(q);
e=ev.evaluatePrepared(p);
assertEqual(e.Failure.Identifier,'rnfoundry:em:InvalidAnalysisOptions');
assertTrue(isempty(e.Runs));
end

function test_termination_and_quality()
p=makeEvaluationFixture();
q=struct('LoadSource','scenario','Scenario',struct('Time',linspace(0,.004,21), ...
    'Speed',30,'LoadResistance',.4));
ev=rnfoundry.em.optim.DesignEvaluator(q,struct('MaxEnergyResidual',0));
e=ev.evaluatePrepared(p);
assertEqual(e.Failure.Identifier,'rnfoundry:em:EnergyResidual');
q.Scenario.Solver=@truncated;
ev=rnfoundry.em.optim.DesignEvaluator(q);
e=ev.evaluatePrepared(p);
assertFalse(e.Valid);
assertEqual(e.Failure.Kind,'incomplete');
assertFalse(e.Runs.ReachedEnd);
q.Scenario.Solver=@broken;
ev=rnfoundry.em.optim.DesignEvaluator(q);
e=ev.evaluatePrepared(p);
assertEqual(e.Failure.Identifier,'fixture:failure');
assertEqual(e.Stage,'simulation');
end

function [t,y]=truncated(~,time,y0,~)
t=time(1:2); y=[y0.';y0.'];
end
function [t,y]=broken(varargin) %#ok<STOUT,INUSD>
error('fixture:failure','Solver failed');
end
