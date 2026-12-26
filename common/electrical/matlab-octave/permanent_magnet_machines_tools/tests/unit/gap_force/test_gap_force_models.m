function test_suite = test_gap_force_models
try test_functions=localfunctions(); catch, test_functions={}; end
initTestSuite;
end
function test_dependency_free_2c()
rnfoundry.em.test.test_gap_force_preparation();
end

function test_eccentric_sweep_defaults_to_remeshing()
m=makeInternalSlottedMachine();
o=rnfoundry.em.rotary.radial.resolveGapForceSweepOptions(m);
assertEqual(o.MeshStrategy,'conventional');
assertEqual(o.MotionStrategy,'Remesh');
assertEqual(o.DomainReduction,'FullMachine');
assertEqual(rnfoundry.em.rotary.radial.resolveGapForceSweepOptions(m,o),o);
end

function test_stationary_full_ring_only()
m=makeInternalSlottedMachine();
resolve=@(o)rnfoundry.em.rotary.radial.resolveGapForceSweepOptions(m,o);
t=resolve(struct('MeshStrategy','tiled'));
assertEqual(t.MotionStrategy,'AnnularDisplacement');
assertEqual(t.DomainReduction,'FullMachine');
assertTrue(t.WarmStart);
assertEqual(resolve(struct('MotionStrategy','annulardisplacement')),t);
assertEqual(resolve(t),t);
for bad={struct('MeshStrategy','tiled','MotionStrategy','Remesh'), ...
        struct('MeshStrategy','conventional','MotionStrategy','AnnularDisplacement'), ...
        struct('MotionStrategy','SlidingMesh'),struct('DomainReduction','PeriodicSector'), ...
        struct('MeshStrategy','tiled','DomainReduction','Auto'),struct('GapLayers',3), ...
        struct('MeshStrategy','tiled','WarmStart',1),struct('MeshStrategy','tiled','GapLayers',257), ...
        struct('MeshStrategy','tiled','TracePitchDegrees',0), ...
        struct('MeshStrategy','tiled','TracePitchDegrees',eps), ...
        struct('MeshStrategy','tiled','QualityLimits',[0 NaN 0])}
    assertExceptionThrown(@()resolve(bad{1}),'rnfoundry:em:InvalidGapForceSweepOptions');
end
assertExceptionThrown(@()resolve(struct('MeshStrategy','tiled','Displacements',.999*m.g)), ...
    'rnfoundry:em:InsufficientCollar');
end

function test_signed_components_and_absolute_closing_force()
make=@(f)rnfoundry.em.fea.RadialGapForceSweepResult([0 .001],[.1 800],struct(),f);
r=make([.1 .05;-800 1]);
assertEqual(r.ForceX,[.1;-800]);
assertEqual(r.ForceY,[.05;1]);
assertEqual(r.ClosingForce,abs(r.ForceX));
assertExceptionThrown(@()make([.1 0;700 0]),'rnfoundry:em:InvalidRadialGapForceSweepResult');
assertExceptionThrown(@()make([.1 NaN;-800 0]),'rnfoundry:em:InvalidRadialGapForceSweepResult');
end
