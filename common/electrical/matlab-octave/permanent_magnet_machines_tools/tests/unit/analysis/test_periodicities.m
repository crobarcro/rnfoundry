function test_suite=test_periodicities()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end
function test_linear_and_shifted()
m=rnfoundry.em.LinearMachine(.1);
p=rnfoundry.em.analysis.periodicities(m);
assertFalse(isfield(p,'Cogging'));
assertElementsAlmostEqual(p.Electrical.phase([-.2 0 .4]),[-2 0 4]*pi,'absolute',1e-12);
s=rnfoundry.em.SpatialPeriodicity(.5,.25);
assertEqual(s.phase(.25),0);
assertElementsAlmostEqual(s.frequency([-1 0 1]),[2 0 2],'absolute',1e-12);
assertTrue(s.rate(-1)<0);
end
function test_slotted()
for m={makeExternalSlottedMachine(),makeInternalSlottedMachine()}
    p=rnfoundry.em.analysis.periodicities(m{1});
    assertElementsAlmostEqual([p.Mechanical.Pitch p.Electrical.Pitch p.Pole.Pitch ...
        p.Slot.Pitch p.Cogging.Pitch],2*pi./[1 6 12 36 36],'absolute',1e-12);
    restored=rnfoundry.em.rotary.radial.SlottedPMMachine.fromStruct(m{1}.toStruct());
    assertEqual(p,rnfoundry.em.analysis.periodicities(restored));
end
end
function test_fractional_and_registration()
c=rnfoundry.em.SpatialPeriodicity.cogging(10,24);
assertElementsAlmostEqual(c.Pitch,2*pi/120,'absolute',1e-14);
[m,r]=makePreparedMagneticFixture();
p=rnfoundry.em.rotary.radial.prepareRadialSlottedMagneticModel(m,r);
offset=p.Magnetic.FluxLinkageModel.PeakFluxLinkageFEAPosition;
assertEqual(p.Magnetic.sweepPosition(0),offset);
slot=.31;
assertElementsAlmostEqual(p.Magnetic.sweepPosition(r.SlotVectorPotential.Position(:,4)-offset, ...
    -slot),r.Positions,'absolute',1e-12);
end
