function test_suite=test_preparation()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_prepare_rejects_invalid_options_before_fea()
m=makeTiledSweepMachine('external');
before=m.toStruct();
run=@(o)rnfoundry.em.rotary.radial.prepare(m,o);
for name={'UseFemm','QuietFemm','SolveMethod','RotationMethod'}
    assertExceptionThrown(@()run(struct(name{1},true)),'rnfoundry:em:InvalidPreparationOptions');
end
assertExceptionThrown(@()run(struct('NSkewPositions',1.5)), ...
    'rnfoundry:em:InvalidMagneticPreparationOptions');
assertExceptionThrown(@()run(struct('IncludeLosses',1)), ...
    'rnfoundry:em:InvalidPreparationOptions');
assertExceptionThrown(@()run(struct('Magnetic',struct('CollectCoreField',false))), ...
    'rnfoundry:em:InvalidPreparationOptions');
assertExceptionThrown(@()run(struct('Magnetic',struct('PhaseCurrents',[1 0 0]))), ...
    'rnfoundry:em:NonzeroSweepCurrent');
assertExceptionThrown(@()run(struct('IncludeLosses',false,'GapForce',true)), ...
    'rnfoundry:em:InvalidPreparationOptions');
assertExceptionThrown(@()run(struct('IncludeLosses',false, ...
    'GapForce',struct('Displacements',m.g))), ...
    'rnfoundry:em:InvalidGapForceSweepOptions');
assertEqual(before,m.toStruct());
end

function test_missing_phases_rejected_before_expensive_angular_sweep()
m=makeExternalSlottedMachine();
assertExceptionThrown(@()rnfoundry.em.rotary.radial.prepare(m), ...
    'rnfoundry:em:InvalidInductanceDomain');
end
