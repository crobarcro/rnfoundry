function test_suite=test_legacy_rotary_torque()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_cogging_is_reported_and_excluded_from_rotary_total()
x=linspace(0,2,20);
s=slmengine(x,ones(size(x)),'knots',6,'EndCon','periodic','Plot','off');
zero=slmengine(x,zeros(size(x)),'knots',6,'EndCon','periodic','Plot','off');
d=struct('PowerPoles',2,'NStages',1,'PoleWidth',pi/6,'CoilPositions',coilpos(3), ...
    'NCoilsPerPhase',2,'slm_eddysfdpart',zero,'slm_coggingtorque',s);
d.CoreLossSLMs=struct('hxslm',s,'cxslm',zero,'exslm',zero);
for speed=[-10 0 .0005 .005 10]
    [t,b]=torquefcn_RADIAL_SLOTTED(d,struct('NoOfMachines',1),.3,speed,zeros(3,1),zeros(3,1));
    assertElementsAlmostEqual(b(5),1,'absolute',1e-12);
    assertEqual(t,sum(b(1:4)));
    assertElementsAlmostEqual(t,-sign(speed)*2*min(1,(speed/.001)^2),'absolute',1e-10);
end
end
