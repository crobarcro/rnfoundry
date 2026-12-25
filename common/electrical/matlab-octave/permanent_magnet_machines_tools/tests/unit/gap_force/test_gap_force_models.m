function test_suite = test_gap_force_models
try test_functions=localfunctions(); catch, test_functions={}; end
initTestSuite;
end
function test_dependency_free_2c
rnfoundry.em.test.test_gap_force_preparation();
end

function test_eccentric_sweep_requires_full_machine_remeshing()
m=makeInternalSlottedMachine();
o=rnfoundry.em.rotary.radial.resolveGapForceSweepOptions(m);
assertEqual(o.MeshStrategy,'conventional');
assertEqual(o.MotionStrategy,'Remesh');
assertEqual(o.DomainReduction,'FullMachine');
assertEqual(rnfoundry.em.rotary.radial.resolveGapForceSweepOptions(m,o),o);
for bad={struct('MeshStrategy','tiled'),struct('MotionStrategy','SlidingMesh'), ...
         struct('DomainReduction','PeriodicSector')}
    assertExceptionThrown(@() rnfoundry.em.rotary.radial.runRadialSlottedGapForceSweep( ...
        m,bad{1}),'rnfoundry:em:InvalidGapForceSweepOptions');
end
end
