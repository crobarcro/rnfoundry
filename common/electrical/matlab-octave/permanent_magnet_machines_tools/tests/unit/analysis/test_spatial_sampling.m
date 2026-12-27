function test_suite=test_spatial_sampling()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end
function test_sampling_options()
m=makeExternalSlottedMachine();
resolve=@(o)rnfoundry.em.rotary.radial.resolveMagneticSweepOptions(m,o);
o=resolve(struct());
assertEqual(o.NPositions,10);
v=struct('CoggingIntervalsPerCycle',8);
o=resolve(v);
assertEqual(o.NPositions,25);
v.NPositions=51;
o=resolve(v);
assertEqual(o.NPositions,51);
for k={0,2,3.1,Inf,NaN,'4',[3 4],3+1i}
    v.CoggingIntervalsPerCycle=k{1};
    assertExceptionThrown(@()resolve(v),'rnfoundry:em:InvalidSweepOptions');
end
s=rnfoundry.em.analysis.sweepSampling(m,[0 .01 .02 .04 .08 .4 .7 .8 .9 1]);
assertEqual(s.MaxCoggingOrder,0);
end
function test_orders_and_repetition()
m=makeExternalSlottedMachine();
x=linspace(0,1,49).';
y=2+3*sin(6*pi*x)+.5*cos(12*pi*x);
a=rnfoundry.em.analysis.cogging(m,x,y);
assertEqual(a.Sampling.MaxCoggingOrder,7);
assertElementsAlmostEqual([a.Mean a.Work a.RMS a.RepetitionRMS], ...
    [2 2*m.PoleSpan sqrt(4+9/2+.25/2) 0],'absolute',1e-12);
assertElementsAlmostEqual(a.Spectrum.Amplitude([1 4 7]),[2;3;.5],'absolute',1e-12);
b=rnfoundry.em.analysis.cogging(m,x,y+sin(2*pi*x));
assertTrue(b.RepetitionRMS>1);
assertElementsAlmostEqual(b.Spectrum.Amplitude(2),1,'absolute',1e-12);
end
function test_raw_and_skewed()
[m,r]=makePreparedMagneticFixture(2,.15);
p=rnfoundry.em.rotary.radial.prepareRadialSlottedMagneticModel(m,r);
d=rnfoundry.em.analysis.intrinsic(p);
assertEqual(d.RawCogging.Sampling.MaxCoggingOrder,1);
assertTrue(d.CoilGradient.RMS>0);
assertTrue(d.Cogging.PeakToPeak>0);
z=copyMagneticSweepResult(r,struct('CoggingTorque',zeros(size(r.Positions))));
a=rnfoundry.em.analysis.compareSweeps(m,z,r);
assertEqual(a.CoggingTorque.RelativeToPeak,1);
assertEqual(a.DirectFluxLinkage.MaxAbsolute,0);
a=rnfoundry.em.analysis.compareSweeps(m,r,z);
assertTrue(isnan(a.CoggingTorque.RelativeToPeak));
end
