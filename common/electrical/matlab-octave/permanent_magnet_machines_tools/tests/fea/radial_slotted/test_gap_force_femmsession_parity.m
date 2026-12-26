function test_suite=test_gap_force_femmsession_parity()
% Long-running nonlinear controls. See ANNULAR_GAP_FORCE.md for provenance.
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_external_full_ring()
compare('external',[-1.04138218 -1.61114082
                  -720.477174   -.80497092
                 -1423.447090  -2.98482343
                 -1506.031163  -1.29180368]);
end

function test_internal_full_ring()
compare('internal',[-.42821375  .42539203
                   -851.821860 1.35775621
                  -1761.148787 1.17202264
                  -1876.655350 -1.70950988]);
end

function compare(side,reference)
m=makeTiledSweepMachine(side);
before=m.toStruct();
report=benchmarkGapForce(m);
assertEqual(m.toStruct(),before);
x=[0;.45;.90;.95]*m.g;
grid=report.FitGrid;
legacy=polyfitn([0;x],[0;abs(reference(:,1))],2);
for name={'Remesh','Annular'}
    entry=report.(name{1});
    r=entry.Raw;
    assertEqual(r.Displacements,[x;0]);
    assertEqual(r.ClosingForce,abs(r.ForceX));
    assertEqual(r.Provenance.SectorCopies,1);
    assertEqual(r.Provenance.DomainReduction,'FullMachine');
    assertTrue(all(r.ForceX(2:4)<0));
    % Independent meshes, absolute error at symmetry and for transverse load.
    % At symmetry the true load is zero. Unstructured redraws leave
    % up to 5.94 N residual here. Repeated tiles cancel much more closely.
    assertTrue(abs(r.ForceX(1))<7);
    if strcmp(name{1},'Annular'), assertTrue(abs(r.ForceX(1))<1e-4); end
    assertTrue(all(abs(r.ForceX(2:4)./reference(2:4,1)-1)<.03));
    assertTrue(max(abs(r.ForceY(1:4)-reference(:,2)))<=10);
    assertTrue(max(abs([r.ForceX(end)-r.ForceX(1),r.ForceY(end)-r.ForceY(1)]))<1e-4);
    oracle=polyfitn([0;x],[0;r.ClosingForce(1:4)],2);
    fit=entry.Fit.evaluate(grid(:));
    assertElementsAlmostEqual(fit,polyvaln(oracle,grid(:)),'absolute',1e-9);
    assertTrue(max(abs(fit-polyvaln(legacy,grid(:))))<.03*max(abs(reference(:,1))));
end
p=report.Annular.Raw.Provenance;
assertEqual(p.MovingOuter,strcmp(side,'internal'));
assertTrue(all(p.OrderingBuildCount==1));
assertTrue(all(p.MinimumAngleDegrees>0 & p.MinimumAreaRatio>0 & p.CollarClearance>0));
end
