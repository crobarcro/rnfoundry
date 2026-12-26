function test_suite=test_offline_preparation()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_conventional_internal_preparation_against_legacy()
m=makeTiledSweepMachine('internal'); before=m.toStruct();
[p,raw]=rnfoundry.em.rotary.radial.prepare(m);
assertEqual(before,m.toStruct());
assertEqual(before,p.Machine.toStruct());
assertTrue(isempty(p.GapForce) && isempty(raw.GapForce));
assertEqual(size(raw.Magnetic.CoreField.Bx,2),10);
assertEqual(p.Circuit.DAxisInductance.Mutual,raw.Inductance.DAxis.MutualInductance);
legacy=legacyPreparedReference(m,raw.Magnetic);
checkDynamics(p,raw.Inductance,legacy);
assertElementsAlmostEqual(p.MassProperties.Total,legacy.TotalMass,'absolute',1e-12);
assertElementsAlmostEqual(p.MassProperties.Field.PolarMomentOfInertia, ...
    legacy.RotorMomentOfInertia,'absolute',1e-14);
assertElementsAlmostEqual(p.Diagnostics.ForcePerAreaToothSurface, ...
    legacy.ForcePerAreaToothSurface,'absolute',1e-9);
assertEqual(p.Diagnostics.PeakArmatureToothFluxDensity,legacy.ArmatureToothFluxDensityPeak);
assertElementsAlmostEqual(p.Circuit.ReferenceDCPhaseResistance,legacy.PhaseResistance(1),'absolute',1e-12);
assertEqual(p.Magnetic.FluxLinkageModel.PeakFluxLinkageFEAPosition,legacy.MagSimFEAPeakFluxLinkagePosition);
grid=linspace(0,2,301);
assertElementsAlmostEqual(p.Magnetic.FluxLinkageModel.evaluate(grid), ...
    periodicslmeval(grid,legacy.slm_fluxlinkage,0,false),'absolute',1e-10);
assertElementsAlmostEqual(p.Magnetic.CoggingTorqueModel.evaluate(grid), ...
    periodicslmeval(grid,legacy.slm_coggingtorque,0,false),'absolute',1e-10);
for x=[.1 .6 1.4]
    [~,fi,fe]=lossforces_AM(legacy,struct('NoOfMachines',1),x,30);
    assertElementsAlmostEqual(p.Losses.Core.evaluate(x,30),-30*fi,'absolute',1e-9);
    assertElementsAlmostEqual(p.Losses.WindingExternalFieldEddyCurrentLossModel.evaluate(x,30), ...
        -30*fe,'absolute',1e-10);
end
end

function test_tiled_single_layer_without_losses()
m=makePreparationMachine('single');
options=struct('Magnetic',struct('MeshStrategy','tiled'),'IncludeLosses',false);
[p,raw]=rnfoundry.em.rotary.radial.prepare(m,options);
assertTrue(isempty(p.Losses) && isempty(raw.Magnetic.CoreField));
assertEqual(raw.Magnetic.Provenance.MeshStrategy,'tiled');
assertEqual(raw.Inductance.Provenance.MeshStrategy,'conventional');
assertEqual(raw.Inductance.Provenance.CoilsPerModelledPhase,1);
assertEqual(numel(raw.Magnetic.SlotVectorPotential.MeasuredLayerAreas),1);
assertTrue(p.Circuit.QAxisInductance.Self>0 && p.MassProperties.Total>0);
assertTrue(max(abs(p.Magnetic.FluxLinkageModel.evaluate(linspace(0,2,100))))>0);
end

function test_tiled_fractional_slot_tooth_coil()
m=makePreparationMachine('fractional');
[p,raw]=rnfoundry.em.rotary.radial.prepare(m,struct('Magnetic',struct('MeshStrategy','tiled')));
assertEqual(m.Armature.Winding.SlotsPerPole,1.5);
assertEqual(raw.Magnetic.Provenance.NSlots,3);
assertEqual(raw.Inductance.Provenance.CoilsPerModelledPhase,1);
a=rnfoundry.em.rotary.radial.coilRegionAreas(m);
measured=raw.Magnetic.SlotVectorPotential.MeasuredLayerAreas;
assertTrue(all(abs(measured./a-1)<1e-3));
legacy=legacyPreparedReference(m,raw.Magnetic);
assertElementsAlmostEqual(p.MassProperties.Total,legacy.TotalMass,'absolute',1e-12);
grid=linspace(0,2,151);
assertElementsAlmostEqual(p.Magnetic.FluxLinkageModel.evaluate(grid), ...
    periodicslmeval(grid,legacy.slm_fluxlinkage,0,false),'absolute',1e-10);
[~,fi,fe]=lossforces_AM(legacy,struct('NoOfMachines',1),.1,100);
assertElementsAlmostEqual(p.Losses.Core.evaluate(.1,100),-100*fi,'absolute',1e-9);
assertElementsAlmostEqual(p.Losses.WindingExternalFieldEddyCurrentLossModel.evaluate(.1,100), ...
    -100*fe,'absolute',1e-10);
end

function checkDynamics(p,inductance,d)
% Same FEA data, independent legacy circuit assembly and ODE evaluation.
d.FieldDirection=1;
d.CoilInductance=[inductance.DAxis.SelfInductance inductance.DAxis.MutualInductance];
d=rmfield(d,'PhaseInductance');
d.RlVRp=2; d.LgVLc=.25;
o=struct('LoadModel','Simple RL Circuit','NoOfMachines',2, ...
    'TempDependantResistivity',false,'FreqDependantResistance',false);
d=circuitprops_AM(d,o);
s=struct('Time',linspace(0,.01,21),'Speed',-30,'InitialAngle',.1, ...
    'RlVRp',2,'LgVLc',.25,'NoOfMachines',2,'ODEOptions',odeset('RelTol',1e-10,'AbsTol',1e-12,'MaxStep',1e-5));
run=rnfoundry.em.rotary.radial.RadialSlottedSimulation(p,s);
r=run.run();
assertTrue(r.ReachedEnd);
assertElementsAlmostEqual(run.Scenario.TotalL,d.L,'absolute',1e-12);
for k=1:numel(r.Time)
    cur=r.PhaseCurrent(k,:).';
    [te,~,emf,~,design]=machineodesim_AM(d,o,r.Angle(k),0,r.Speed(k),0,cur/d.Branches);
    di=circuitode_linear(cur,emf,design);
    [extra,parts]=torquefcn_RADIAL_SLOTTED(d,o,r.Angle(k),r.Speed(k),emf,cur);
    assertElementsAlmostEqual(r.CurrentDerivative(k,:),di.','absolute',1e-7);
    assertElementsAlmostEqual(r.EMF(k,:),emf.','absolute',1e-9);
    assertElementsAlmostEqual([r.Torque.CoreLoss(k) r.Torque.WindingLoss(k) ...
        r.Torque.Cogging(k)],parts(3:5),'absolute',1e-9);
    assertElementsAlmostEqual(r.Torque.Total(k),te+extra,'absolute',1e-9);
end
for speed=[-.005 0 .0005 30]
    s.Speed=speed;
    sim=rnfoundry.em.rotary.radial.RadialSlottedSimulation(p,s);
    [~,at]=sim.evaluate(0,sim.InitialState);
    tq=torquefcn_RADIAL_SLOTTED(d,o,s.InitialAngle,speed,at.EMF.',sim.InitialState);
    assertElementsAlmostEqual(at.Torque.Total,tq,'absolute',1e-9);
end
% The original prescribed motion entry point needs the optional ppuval MEX.
% Use the same kernels and exact constant speed in the portable comparison.
[~,currents]=ode45(@(t,y)legacyRhs(t,y,d,o,s.InitialAngle,-30),s.Time,run.InitialState,s.ODEOptions);
disp(['Maximum current trajectory difference (A) ' num2str(max(abs(r.PhaseCurrent(:)-currents(:))))]);
assertElementsAlmostEqual(r.PhaseCurrent,currents,'absolute',1e-6);
end

function dy=legacyRhs(t,current,d,o,initial,speed)
[~,~,emf,~,d]=machineodesim_AM(d,o,initial+speed*t,0,speed,0,current/d.Branches);
dy=circuitode_linear(current,emf,d);
end
