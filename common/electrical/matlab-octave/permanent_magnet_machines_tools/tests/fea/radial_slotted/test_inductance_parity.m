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
    a=rnfoundry.em.rotary.radial.runRadialSlottedInductance(m);
    assertEqual(m.toStruct(),before);
    assertEqual([a.DAxis.Position a.QAxis.Position],[0 .25]);
    assertEqual(a.Provenance.CoilsPerModelledPhase,2);
    assertTrue(a.DAxis.NeighbourLinkage<0 && a.QAxis.NeighbourLinkage<0);
    actual=[a.DAxis.SelfInductance a.DAxis.MutualInductance ...
            a.QAxis.SelfInductance a.QAxis.MutualInductance];
    assertTrue(all(abs(actual./reference(k,:)-1)<.002));
end
end
