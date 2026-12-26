function test_suite=test_circuit()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_axis_observations_and_phase_topology()
[m,sweep]=makePreparedMagneticFixture(2,0);
before=m.toStruct(); w=m.Armature.Winding;
p=struct('CoilsPerModelledPhase',2,'SectorCopies',6,'TurnsPerCoil',20);
a=rnfoundry.em.fea.RadialSlottedInductanceResult(2,[0 .004 -.001],[.25 .006 .002],p);
assertEqual(a.DAxis.NeighbourLinkage,-.001);
assertEqual(a.DAxis.MeanCoilMutual,.00025);
base=rnfoundry.em.rotary.radial.prepareRadialSlottedMagneticModel(m,sweep);
out=base.withInductance(a); c=out.Circuit;
assertTrue(isempty(base.Circuit));
withMass=out.withProperties(sweep);
assertTrue(isempty(out.MassProperties));
assertEqual(withMass.Circuit,c);
assertTrue(withMass.MassProperties.Total>0);
assertEqual(c.DAxisInductance.Mutual,.0005);
assertEqual(c.QAxisInductance.Self,.003);
assertElementsAlmostEqual(c.DAxisInductance.PhaseSelf,.006,'absolute',1e-15);
assertElementsAlmostEqual(c.QAxisInductance.PhaseMutual,.003,'absolute',1e-15);
r=1.72e-8*w.MeanTurnLength*20/(2*pi*(.0005/2)^2);
assertElementsAlmostEqual(c.ReferenceDCCoilResistance,r,'absolute',1e-14);
assertElementsAlmostEqual(c.ReferenceDCPhaseResistance,3*r,'absolute',1e-14);
assertEqual(before,out.Machine.toStruct());
p.TurnsPerCoil=21;
bad=rnfoundry.em.fea.RadialSlottedInductanceResult(2,[0 .004 -.001],[.25 .006 .002],p);
assertExceptionThrown(@()base.withInductance(bad),'rnfoundry:em:IncompatibleInductance');
end

function test_reject_incompatible_excitation_before_solver()
m=makeExternalSlottedMachine();
assertExceptionThrown(@()rnfoundry.em.rotary.radial.runRadialSlottedInductance(m), ...
    'rnfoundry:em:InvalidInductanceDomain');
assertExceptionThrown(@()rnfoundry.em.rotary.radial.runRadialSlottedInductance(m, ...
    struct('MeshStrategy','tiled')),'rnfoundry:em:InvalidInductanceOptions');
end
