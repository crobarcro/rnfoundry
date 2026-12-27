function test_suite=test_inductance_parity()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_dq_against_independently_meshed_legacy_drawings()
% Legacy slottedLfemmprob_radial, analyse_mfemm, circuitRL('1') and
% abs(getcircuitprops('2') linkage)/I. See OFFLINE_PREPARATION.md.
reference=[.00120614062229 .000189430211678 .0012062494823 .000189451696255
           .00151328973818 .000220459158687 .00151425271586 .000220584394837];
positions={'external','internal'};
for k=1:2
    m=makeTiledSweepMachine(positions{k}); before=m.toStruct();
    if k==1
        % Also exercise orchestration and raw core acquisition in the
        % native CI tier without adding a constrained-fit dependency.
        o=struct('IncludeLosses',false,'Magnetic', ...
            struct('NPositions',5,'CollectCoreField',true));
        [p,raw]=rnfoundry.em.rotary.radial.prepare(m,o);
        a=raw.Inductance;
        assertEqual(size(raw.Magnetic.CoreField.Bx,2),5);
        assertTrue(isempty(p.Losses) && p.MassProperties.Total>0);
        assertEqual(p.Circuit.DAxisInductance.Self,a.DAxis.SelfInductance);
        scenario=struct('Time',linspace(0,.002,11),'Speed',30, ...
            'RlVRp',2,'IncludeLosses',false);
        [r,report]=rnfoundry.em.rotary.radial.simulate(p,scenario);
        assertTrue(report.Terminal.ActivePower>0);
        assertTrue(max(report.Voltage.PeakResidual)<1e-8);
        assertFalse(report.Orders.Cogging.SweepResolved);
        assertEqual(report.RawCogging.Sampling,raw.Magnetic.Provenance.Sampling);
        assertTrue(r.ReachedEnd && any(r.Power.Copper>0));
        assertElementsAlmostEqual(r.Torque.Total.*r.Speed,-r.Power.Converted,'absolute',1e-8);
    else
        a=rnfoundry.em.rotary.radial.runRadialSlottedInductance(m);
    end
    assertEqual(m.toStruct(),before);
    assertEqual([a.DAxis.Position a.QAxis.Position],[0 .25]);
    assertEqual(a.Provenance.CoilsPerModelledPhase,2);
    assertTrue(a.DAxis.NeighbourLinkage<0 && a.QAxis.NeighbourLinkage<0);
    actual=[a.DAxis.SelfInductance a.DAxis.MutualInductance ...
            a.QAxis.SelfInductance a.QAxis.MutualInductance];
    assertTrue(all(abs(actual./reference(k,:)-1)<.002));
end
end

function test_two_pole_stationary_drawings_mark_the_bore()
% A full pole pair closes the ring. There are no radial cuts to bound the
% central void and no sliding band to exclude from the stationary solve.
for orientation={'external','internal'}
    side=orientation{1};
    ref=makeTiledSweepMachine(side);
    source=ref.toLegacyStruct();
    d=rnfoundry.em.test.baseInput(side,2);
    d.Poles=2; d.yd=3; d.thetam=.8*pi;
    d.thetacg=.50*pi/3; d.thetacy=.60*pi/3; d.thetasg=.15*pi/3;
    d.WindingLayout=struct('Phases',source.WindingLayout.Phases(1:6,:), ...
        'Coils',repmat([1 4 3 6 5 2],2,1));
    d.MagFEASimMaterials=source.MagFEASimMaterials;
    m=rnfoundry.em.rotary.radial.SlottedPMMachine.fromThicknesses(d);
    a=rnfoundry.em.rotary.radial.runRadialSlottedInductance(m);
    assertEqual(a.Provenance.SectorCopies,1);
    assertTrue(a.DAxis.SelfInductance>0 && a.QAxis.SelfInductance>0);
end
end
