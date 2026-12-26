function test_suite=test_loss_parity()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_real_tiled_fields_against_legacy_fits()
compareFits(makeTiledSweepMachine('external'));
end

function test_single_layer_tiled_fields_against_legacy_fits()
compareFits(makePreparationMachine('single'));
end

function compareFits(m)
s=rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep(m, ...
    struct('CollectCoreField',true,'MeshStrategy','tiled'));
base=rnfoundry.em.rotary.radial.prepareRadialSlottedMagneticModel(m,s);
b=base.withLosses(s);
assertTrue(isempty(base.Losses));
d=legacyPreparedReference(m,s);
for x=[-.5 .1 .8 1.1]
    for speed=[-100 0 .001 5 100]
        [~,fi,fe]=lossforces_AM(d,struct('NoOfMachines',1),x,speed);
        assertElementsAlmostEqual(b.Losses.Core.evaluate(x,speed),-speed*fi,'absolute',1e-9);
        assertElementsAlmostEqual(b.Losses.WindingExternalFieldEddyCurrentLossModel.evaluate(x,speed), ...
            -speed*fe,'absolute',1e-10);
    end
end
end
