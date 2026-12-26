function test_suite=test_core_loss()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_angular_fields_and_volume_scaling()
x=linspace(0,1,27);
c=struct('Position',x.','AngularStep',pi/6/26,'Centroids',[.1 .2;.1 .3], ...
    'dV',[2;1]*1e-4,'ModelledPoles',2, ...
    'Bx',[sin(2*pi*x);cos(2*pi*x)],'By',[cos(2*pi*x);sin(2*pi*x)]);
coeff=struct('kh',110,'kc',.8,'ke',.5,'beta',2);
a=rnfoundry.em.CoreLossModel(c,coeff,12);
c.dV=c.dV*6; c.ModelledPoles=12;
b=rnfoundry.em.CoreLossModel(c,coeff,12);
v=[-20 0 10 20];
[p,h,eddy,excess]=a.evaluate(.3,v);
assertEqual(p(2),0);
assertTrue(all(p([1 3 4])>0));
assertEqual(p(1),p(4));
assertElementsAlmostEqual([h(4)/h(3),eddy(4)/eddy(3),excess(4)/excess(3)], ...
    [2,4,2^1.5],'absolute',1e-12);
assertElementsAlmostEqual(p,b.evaluate(.3,v),'absolute',1e-11);
assertElementsAlmostEqual(a.evaluate([.3;.3],20),[p(1);p(4)],'absolute',1e-11);
end

function test_reject_invalid_sampling()
s=makeMagneticSweepData(3);
s.CoreField=struct('Position',s.Positions,'AngularStep',.5,'Centroids',[0 0], ...
    'dV',0,'ModelledPoles',2,'Bx',[1 2 1],'By',[0 0 0]);
assertExceptionThrown(@()rnfoundry.em.fea.MagneticSweepResult(s),'rnfoundry:em:InvalidCoreField');
assertExceptionThrown(@()rnfoundry.em.rotary.radial.resolveMagneticSweepOptions( ...
    makeExternalSlottedMachine(),struct('CollectCoreField',1)),'rnfoundry:em:InvalidSweepOptions');
end
