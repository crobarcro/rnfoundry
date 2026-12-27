function p=makeEvaluationFixture()
%MAKEEVALUATIONFIXTURE Synthetic radial-slotted circuit, no winding MEX or FEA.
[m,sweep]=makePreparedMagneticFixture(2,.05);
p=rnfoundry.em.rotary.radial.prepareRadialSlottedMagneticModel(m,sweep);
p=p.withProperties(sweep);
info=struct('CoilsPerModelledPhase',2,'SectorCopies',6,'TurnsPerCoil',20);
a=rnfoundry.em.fea.RadialSlottedInductanceResult(2,[0 .004 -.001],[.25 .006 .002],info);
p=p.withInductance(a);
end
