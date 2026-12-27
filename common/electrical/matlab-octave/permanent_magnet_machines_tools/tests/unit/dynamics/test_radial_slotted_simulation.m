function test_suite=test_radial_slotted_simulation()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_prescribed_reversal_open_circuit()
p=fixture(); before=p.Machine.toStruct();
s=struct('Time',1:.01:1.04,'Speed',[-20 -10 0 10 20],'InitialAngle',.3,'IncludeLosses',false);
r=rnfoundry.em.rotary.radial.simulate(p,s);
assertEqual(r.Time,s.Time.');
assertElementsAlmostEqual(r.Angle,.3+cumtrapz(s.Time,s.Speed).','absolute',1e-12);
assertElementsAlmostEqual(r.Speed,s.Speed.','absolute',1e-12);
assertEqual(r.TerminalVoltage,r.EMF);
assertEqual(r.PhaseCurrent,zeros(5,3));
assertEqual(r.Torque.Total,zeros(5,1));
assertTrue(max(abs(r.Torque.Cogging))>.01);
assertEqual(r.EMF(3,:),zeros(1,3));
assertTrue(r.ReachedEnd);
assertEqual(before,p.Machine.toStruct());
end

function test_legacy_electromagnetics_and_circuit()
p=fixture(); m=p.Machine; w=m.Armature.Winding;
s=struct('Time',[0 .001],'Speed',-30,'InitialAngle',.4,'InitialCurrent',[1;-2;1], ...
    'FieldDirection',-1,'NoOfMachines',3,'Temperature',80,'SkinEffect',true, ...
    'RlVRp',4,'LgVLc',.5,'IncludeLosses',false);
sim=rnfoundry.em.rotary.radial.RadialSlottedSimulation(p,s);
[dy,r]=sim.evaluate(0,sim.InitialState);
d=m.toLegacyStruct();
d.FieldDirection=-1; d.PoleWidth=m.PoleSpan; d.CoilPositions=coilpos(3);
d.slm_fluxlinkage=p.Magnetic.FluxLinkageModel.Fit;
d.RDCPhase=p.Circuit.ReferenceDCPhaseResistance*eye(3);
d.WireResistivityBase=w.Conductor.resistivity();
d.AlphaResistivity=.00393; d.TemperatureBase=20;
d.WireStrandDiameter=w.Conductor.StrandDiameter;
d.NStrands=w.Conductor.StrandCount;
o=struct('TempDependantResistivity',true,'Temperature',80, ...
    'FreqDependantResistance',true,'NoOfMachines',3);
[te,~,emf,gradient,d]=machineodesim_AM(d,o,.4,0,-30,0,s.InitialCurrent/w.ParallelBranches);
d.RLoad=4*d.RDCPhase;
d.L=.0015*ones(3)+.0075*eye(3);
di=circuitode_linear(s.InitialCurrent,emf,d);
assertElementsAlmostEqual(dy,di,'absolute',1e-9);
assertElementsAlmostEqual(r.EMF,emf.','absolute',1e-12);
assertElementsAlmostEqual(r.FluxGradient,gradient.','absolute',1e-12);
assertElementsAlmostEqual(r.Torque.Electromagnetic,te,'absolute',1e-12);
assertElementsAlmostEqual(r.PhaseResistance,d.RPhase(1,1),'absolute',1e-12);
assertElementsAlmostEqual(r.Power.Converted,-te*r.Speed,'absolute',1e-11);
stored=sim.Scenario.Copies*s.InitialCurrent.'*sim.Scenario.MachineL*dy;
assertElementsAlmostEqual(r.Power.Converted,r.Power.Copper+r.Power.Terminal+stored,'absolute',1e-10);
end

function test_rl_transient_and_voltage_feedback()
p=fixture();
s=struct('Time',linspace(0,.01,21),'Speed',0,'InitialCurrent',[1 -1 0], ...
    'LoadResistance',.4,'LoadInductance',.001,'IncludeLosses',false);
r=rnfoundry.em.rotary.radial.simulate(p,s);
tau=(.006-.0015+.001)/(.4+p.Circuit.ReferenceDCPhaseResistance);
assertElementsAlmostEqual(r.PhaseCurrent,exp(-r.Time/tau)*s.InitialCurrent,'absolute',1e-6);
s=rmfield(s,'LoadInductance');
a=rnfoundry.em.rotary.radial.simulate(p,s);
s=rmfield(s,'LoadResistance');
s.TerminalVoltage=@(t,x,v,i).4*i;
b=rnfoundry.em.rotary.radial.simulate(p,s);
assertElementsAlmostEqual(b.PhaseCurrent,a.PhaseCurrent,'absolute',1e-7);
assertElementsAlmostEqual(b.TerminalVoltage,.4*b.PhaseCurrent,'absolute',1e-12);
assertElementsAlmostEqual(b.FinalState,b.PhaseCurrent(end,:).','absolute',1e-12);
end

function test_shaft_balance_and_coast_down()
p=fixture();
s=struct('Time',linspace(0,.05,21),'AppliedTorque',@(t,x,v)2, ...
    'InitialSpeed',-3,'AdditionalInertia',.01,'Damping',.5,'InitialAngle',.2, ...
    'NoOfMachines',2,'IncludeLosses',false);
inertia=.01+2*p.Machine.NStages*p.MassProperties.Field.PolarMomentOfInertia;
r=rnfoundry.em.rotary.radial.simulate(p,s);
a=.5/inertia;
assertElementsAlmostEqual(r.Speed,4-7*exp(-a*r.Time),'absolute',1e-6);
assertElementsAlmostEqual(r.Angle,.2+4*r.Time-7*(1-exp(-a*r.Time))/a,'absolute',1e-7);
assertElementsAlmostEqual(r.Acceleration,(2-.5*r.Speed)/inertia,'absolute',1e-10);
assertEqual(r.Torque.Total,zeros(21,1));
s.Time=linspace(0,.003,11); s.AppliedTorque=0; s.Damping=0;
s.LoadResistance=0; s.InitialSpeed=10;
r=rnfoundry.em.rotary.radial.simulate(p,s);
assertTrue(r.Speed(end)<s.InitialSpeed);
assertEqual(r.TerminalVoltage,zeros(11,3));
assertElementsAlmostEqual(r.Torque.Total,r.Torque.Electromagnetic,'absolute',1e-12);
assertElementsAlmostEqual(r.Torque.Total,r.Acceleration*inertia,'absolute',1e-12);
assertElementsAlmostEqual(r.Torque.Total.*r.Speed,-r.Power.Converted,'absolute',1e-10);
end

function test_invalid_scenarios_and_callbacks()
p=fixture();
s=struct('Time',[0 1],'Speed',2,'IncludeLosses',false);
bad={'Time',[1 1];'Speed',[1 2 3];'AppliedTorque',0;'InitialSpeed',0; ...
    'NoOfMachines',.5;'LoadResistance',-1;'TerminalVoltage',[1 2]; ...
    'InitialCurrent',[1 1 1];'FieldDirection',0;'Temperature',-1000; ...
    'ODEOptions',odeset('Vectorized','on');'Unknown',true};
for j=1:size(bad,1)
    v=s; v.(bad{j,1})=bad{j,2};
    assertExceptionThrown(@()rnfoundry.em.rotary.radial.RadialSlottedSimulation(p,v), ...
        'rnfoundry:em:InvalidSimulationScenario');
end
s.IncludeLosses=true;
assertExceptionThrown(@()rnfoundry.em.rotary.radial.RadialSlottedSimulation(p,s), ...
    'rnfoundry:em:MissingPreparedLosses');
s.IncludeLosses=false;
s.TerminalVoltage=@(t,x,v,i)NaN(3,1);
sim=rnfoundry.em.rotary.radial.RadialSlottedSimulation(p,s);
assertExceptionThrown(@()sim.evaluate(0,sim.InitialState),'rnfoundry:em:InvalidSimulationInput');
assertExceptionThrown(@()sim.evaluate(0,[1 2]),'rnfoundry:em:InvalidSimulationState');
s.LoadResistance=1;
assertExceptionThrown(@()rnfoundry.em.rotary.radial.RadialSlottedSimulation(p,s), ...
    'rnfoundry:em:InvalidSimulationScenario');
end

function p=fixture()
[m,sweep]=makePreparedMagneticFixture(2,.05);
p=rnfoundry.em.rotary.radial.prepareRadialSlottedMagneticModel(m,sweep);
p=p.withProperties(sweep);
info=struct('CoilsPerModelledPhase',2,'SectorCopies',6,'TurnsPerCoil',20);
a=rnfoundry.em.fea.RadialSlottedInductanceResult(2,[0 .004 -.001],[.25 .006 .002],info);
p=p.withInductance(a);
end

function test_active_rectifier_against_phase_equations()
p=fixture();
converter=rnfoundry.em.rotary.ActiveRectifier(48,.02,[2 3],[5 6],@(t,x,v)[1;-2]);
s=struct('Time',[0 .01],'Speed',3,'InitialAngle',.2,'InitialCurrent',[2;-3;1], ...
    'InitialIntegral',[.12 -.05],'Rectifier',converter,'IncludeLosses',false);
problem=rnfoundry.em.rotary.radial.RadialSlottedSimulation(p,s);
[dy,r]=problem.evaluate(0,problem.InitialState);
theta=.2*pi/p.Machine.PoleSpan+pi;
dq=abc2dq0(s.InitialCurrent,theta,true);
err=[1;-2]-dq(1:2);
voltage=[2;3].*err+[5;6].*s.InitialIntegral(:)+ ...
    3*pi/p.Machine.PoleSpan*[-.0045*dq(2);p.Magnetic.FluxLinkageModel.PhasePeak];
bridge=-dq02abc(voltage,theta,true);
R=(p.Circuit.ReferenceDCPhaseResistance+.02)*eye(3);
di=activerectifiercurrentderiv(s.InitialCurrent,r.EMF,R,problem.Scenario.MachineL,bridge/48,48,0);
assertElementsAlmostEqual(dy,[di;err],'absolute',1e-10);
assertElementsAlmostEqual(r.Rectifier.Duty,bridge.'/48,'absolute',1e-12);
assertElementsAlmostEqual(r.Power.DC,p.Machine.NStages*bridge.'*s.InitialCurrent,'absolute',1e-10);
% Trial evaluations must not advance either integrator.
problem.evaluate(.002,problem.InitialState+.002*dy);
assertEqual(problem.evaluate(0,problem.InitialState),dy);
end

function test_active_rectifier_limits_and_closed_loop()
p=fixture();
s=struct('Time',linspace(0,.01,11),'Speed',0,'IncludeLosses',false);
s.Rectifier=rnfoundry.em.rotary.ActiveRectifier(24,.01,[3 3],[20 20],[0 1]);
r=rnfoundry.em.rotary.radial.simulate(p,s);
assertTrue(r.Rectifier.CurrentDQ(end,2)>.5 && r.Rectifier.CurrentDQ(end,2)<1.1);
assertTrue(max(abs(r.Rectifier.CurrentDQ(:,1)))<1e-8);
assertElementsAlmostEqual(r.FinalState(end-1:end),r.Rectifier.Integral(end,:).','absolute',1e-12);
s=rmfield(s,'Speed'); s.AppliedTorque=1; s.InitialSpeed=1e5;
s.Rectifier=rnfoundry.em.rotary.ActiveRectifier(.01,.01,[5 5],[0 0],[1 2],.001);
sim=rnfoundry.em.rotary.radial.RadialSlottedSimulation(p,s);
[dy,start]=sim.evaluate(0,sim.InitialState);
assertEqual(start.Rectifier.Duty,zeros(1,3));
assertEqual(dy(end-1:end),zeros(2,1));
[dy,at]=sim.evaluate(.002,sim.InitialState);
assertEqual(at.Acceleration,dy(5));
assertElementsAlmostEqual(max(abs(at.Rectifier.Duty)),1,'absolute',1e-12);
assertElementsAlmostEqual(at.Rectifier.VoltageDQ(1),.005,'absolute',1e-12);
s.LoadInductance=0;
assertExceptionThrown(@()rnfoundry.em.rotary.radial.RadialSlottedSimulation(p,s), ...
    'rnfoundry:em:InvalidSimulationScenario');
end

function test_solver_lifecycle_and_terminal_event()
p=fixture();
s=struct('Time',[0 .02],'Speed',0,'IncludeLosses',false,'LoadResistance',.4, ...
    'InitialCurrent',[1 -1 0],'Solver',@ode23,'ODEOptions', ...
    odeset('MaxStep',.00025,'Events',@stopEarly));
r=rnfoundry.em.rotary.radial.simulate(p,s);
assertFalse(r.ReachedEnd);
a=rnfoundry.em.analysis.summarise(p,s,r);
assertFalse(a.ReachedEnd);
assertEqual(a.Time(end),r.Time(end));
assertTrue(isempty(a.ElectricalCycles.Cycles));
assertEqual(r.Events.Index,1);
assertElementsAlmostEqual(r.Events.Time,.0031,'absolute',1e-10);
assertElementsAlmostEqual(r.Time(end),r.Events.Time,'absolute',1e-10);
assertElementsAlmostEqual(r.FinalState,r.Events.State.','absolute',1e-9);
end

function [value,terminal,direction]=stopEarly(t,y) %#ok<INUSD>
value=t-.0031; terminal=1; direction=1;
end

function test_saved_history_against_legacy()
p=fixture();
s=struct('Time',linspace(0,.004,401),'Speed',30,'InitialAngle',.2, ...
    'IncludeLosses',false,'LoadResistance',.4,'NoOfMachines',2, ...
    'ODEOptions',odeset('AbsTol',1e-10,'RelTol',1e-8,'MaxStep',1e-5));
for loadL=[0 .004]
    s.LoadInductance=loadL;
    [r,a]=rnfoundry.em.rotary.radial.simulate(p,s);
    d=p.Machine.toLegacyStruct();
    d.PhaseResistance=ones(1,3)*r.PhaseResistance(1);
    d.LoadResistance=s.LoadResistance;
    o=struct('NoOfMachines',s.NoOfMachines,'LoadModel','Simple RL Circuit');
    d=odeelectricalresults(r.Time,r.PhaseCurrent,r.EMF,d.PhaseResistance,d,o);
    for key={'IPhasePeak','ICoilRms','JCoilRms','EMFPhaseRms','EnergyLoadTotal', ...
            'EnergyPhaseRTotal','PowerSystemMean','VoltageGenTerminalPhaseRms'}
        assertElementsAlmostEqual(a.Legacy.(key{1}),d.(key{1}),'relative',1e-10);
    end
    assertTrue(max(a.Voltage.PeakResidual)<1e-11);
    assertTrue(abs(a.Residual.Machine)<2e-7);
    assertTrue(abs(a.Residual.Load)<1e-7);
    assertTrue(abs(a.Residual.Conversion)<1e-12);
    assertTrue(a.Legacy.VoltageGenTerminalPhaseRms>a.Terminal.VoltageRMS(a.Legacy.PhaseIndex));
    assertElementsAlmostEqual(a.Terminal.Energy.Net,d.EnergyLoadTotal+a.StorageChange.LoadMagnetic, ...
        'absolute',1e-7);
    assertEqual(a.Torque.Cogging.Work,trapz(r.Angle,r.Torque.Cogging));
    assertFalse(a.Orders.Cogging.SweepResolved);
end
end

function test_operating_windows_and_generation()
p=fixture();
s=struct('Time',linspace(0,.1,201),'Speed',-20,'FieldDirection',-1,'IncludeLosses',false);
r=rnfoundry.em.rotary.radial.simulate(p,s);
a=rnfoundry.em.analysis.summarise(p,s,r,struct('TimeWindow',[.0001 .0998],'MaximumOrder',1));
assertElementsAlmostEqual(a.Duration,.0997,'absolute',1e-12);
assertEqual(a.Terminal.ActivePower,0);
assertTrue(isnan(a.Terminal.PowerFactor));
assertTrue(isnan(a.GeneratorEfficiency));
assertTrue(a.ElectricalCycles.Valid);
assertTrue(a.Orders.Cogging.Valid);
assertEqual(a.ElectricalCycles.Cycles.Direction,-1);
assertTrue(all(a.Motion.Electrical.Rate<0));
assertTrue(all(a.Motion.Cogging.Frequency>0));
assertEqual(a.Motion.FluxLookupPoleSpans,a.Motion.CoggingLookupPoleSpans);
assertTrue(all(isnan(a.ElectricalCycles.Cycles.CurrentTHD)));
assertExceptionThrown(@()rnfoundry.em.analysis.summarise(p,s,r,struct('TimeWindow',[0 .2])), ...
    'rnfoundry:em:InvalidTimeWindow');
end

function test_controller_and_shaft_reports()
p=fixture();
s=struct('Time',linspace(0,.005,101),'AppliedTorque',1,'InitialSpeed',-3, ...
    'Damping',.1,'AdditionalInertia',.03,'IncludeLosses',false);
s.Rectifier=rnfoundry.em.rotary.ActiveRectifier(24,.01,[3 3],[20 20],[0 1]);
r=rnfoundry.em.rotary.radial.simulate(p,s);
s.AppliedTorque=@(t,x,v)error('No repeated calls allowed');
a=rnfoundry.em.analysis.summarise(p,s,r);
assertTrue(abs(a.Residual.Rectifier)<1e-12);
assertTrue(abs(a.Residual.Shaft)<1e-6);
assertTrue(a.Energy.Conduction.Net>0);
assertTrue(a.Energy.DC.Imported>0);
assertFalse(isfield(a.Energy,'LoadResistive'));
end
