function test_suite=test_operating_orders()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_three_phase_power()
t=(0:256)'/256;
x=bsxfun(@minus,2*pi*t,[0 2*pi/3 4*pi/3]);
v=10*sqrt(2)*cos(x);
i=2*sqrt(2)*cos(x-pi/3);
a=rnfoundry.em.analysis.terminalPower(t,v,i,2);
assertElementsAlmostEqual([a.ActivePower a.PowerFactor a.ApparentPower a.NonactivePower], ...
    [60 .5 120 60*sqrt(3)],'absolute',1e-10);
assertElementsAlmostEqual(a.InstantaneousImaginaryPower,60*sqrt(3)*ones(size(t)),'absolute',1e-10);
a=rnfoundry.em.analysis.terminalPower(t,v+1,i+2);
assertElementsAlmostEqual(a.ZeroSequencePower,6*ones(size(t)),'absolute',1e-10);
assertElementsAlmostEqual(a.ZeroSequencePower+a.AlphaBetaPower,a.InstantaneousPower,'absolute',1e-10);
for d=[-1 1]
    z=rnfoundry.em.analysis.electricalCycles(t,d*2*pi*t,d*2*pi*ones(size(t)), ...
        v,i+.2*sqrt(2)*sin(5*x),2);
    c=z.Cycles(1);
    assertTrue(c.QuasiSteady);
    assertEqual(c.Direction,d);
    assertElementsAlmostEqual(c.CurrentTHD,[.1 .1 .1],'absolute',1e-12);
    assertElementsAlmostEqual([c.FundamentalActivePower c.FundamentalReactivePower ...
        c.DisplacementFactor c.PowerFactor],[60 60*sqrt(3) .5 .5/sqrt(1.01)],'absolute',1e-10);
end
end

function test_nonuniform_power_and_zero_crossings()
t=[0;.1;1];
a=rnfoundry.em.analysis.terminalPower(t,ones(3,1),[-1;1;1]);
assertElementsAlmostEqual([a.Energy.Net a.Energy.Exported a.Energy.Imported a.PowerFactor], ...
    [.9 .925 .025 .9],'absolute',1e-12);
a=rnfoundry.em.analysis.terminalPower(t,[1 0;2 0;4 0],[0 1;0 1;0 1]);
assertEqual(a.ActivePower,0);
assertElementsAlmostEqual(a.VoltageRMS,[sqrt(9.25) 0],'absolute',1e-12);
assertTrue(isempty(a.InstantaneousImaginaryPower));
end

function test_variable_speed_and_reversal()
u=(0:1/256:2.25).';
t=sqrt(1+2*u)-1;
x=2*pi*u;
rate=2*pi*(1+t);
z=rnfoundry.em.analysis.trackOrders(t,x,rate,cos(3*x));
assertTrue(z.Valid);
assertFalse(z.Cycles(1).StationarySpeed);
assertElementsAlmostEqual(abs(z.Cycles(1).Phasor(3)),1/sqrt(2),'absolute',1e-12);
assertElementsAlmostEqual(z.Segments.Remainder,.25,'absolute',1e-12);
x=[x;x(end);flipud(x)];
rate=[rate;0;-flipud(rate)];
z=rnfoundry.em.analysis.trackOrders((1:numel(x))',x,rate,cos(x));
assertEqual([z.Cycles.Direction],[1 1 -1 -1]);
assertEqual([z.Segments.CompleteCycles],[2 2]);
end

function test_sparse_stopped_and_incomplete()
t=(0:4)'/4;
z=rnfoundry.em.analysis.trackOrders(t,2*pi*t,ones(5,1),t);
assertFalse(z.Valid);
assertEqual(z.Cycles.MaxOrder,1);
assertTrue(all(isnan(z.Cycles.Phasor)));
z=rnfoundry.em.analysis.trackOrders(t,t,ones(5,1),t);
assertTrue(isempty(z.Cycles));
z=rnfoundry.em.analysis.trackOrders(t,t*0,t*0,t);
assertTrue(isempty(z.Segments));
assertExceptionThrown(@()rnfoundry.em.analysis.trackOrders(t,t,t,t, ...
    struct('SamplesPerCycle',10)),'rnfoundry:em:InvalidAnalysisOptions');
end

function test_cycle_power_on_a_speed_ramp()
% Uniform angle samples have deliberately unequal time weights.
u=(0:256)'/256;
t=sqrt(1+2*u)-1;
x=2*pi*u;
v=cos(x)+.3; i=cos(x);
a=rnfoundry.em.analysis.electricalCycles(t,x,2*pi*(1+t),v,i,1);
c=a.Cycles(1);
assertFalse(c.QuasiSteady);
assertTrue(c.Valid);
assertElementsAlmostEqual(c.FundamentalActivePower,.5,'absolute',1e-12);
assertElementsAlmostEqual(c.ActivePower,trapz(t,v.*i)/t(end),'absolute',1e-12);
assertTrue(abs(c.ActivePower-c.FundamentalActivePower)>.001);
end

function test_interpolated_boundaries_and_amplitude()
t=(0:.007:3.01)';
p=2*pi*t+.26;
a=rnfoundry.em.analysis.electricalCycles(t,p,2*pi*ones(size(t)), ...
    (1+t).*cos(p),cos(p),1);
assertEqual(numel(a.Cycles),3);
assertElementsAlmostEqual(a.Cycles(2).Time,[1 2],'absolute',1e-12);
assertTrue(a.Cycles(3).ActivePower>a.Cycles(1).ActivePower);
assertElementsAlmostEqual(a.Cycles(2).StartPhase,2*pi+.26,'absolute',1e-12);
end

function test_clipping_cannot_repair_a_sparse_interval()
t=(0:64)'/64;
phase=2*pi*t;
gaps=diff(phase);
gaps(1)=pi/4;
z=rnfoundry.em.analysis.electricalCycles(t,phase,2*pi*ones(size(t)), ...
    cos(phase),cos(phase),1,struct(),gaps);
assertEqual(z.Cycles.MaxOrder,3);
assertFalse(z.Cycles.Valid);
assertTrue(isnan(z.Cycles.FundamentalReactivePower));
end
