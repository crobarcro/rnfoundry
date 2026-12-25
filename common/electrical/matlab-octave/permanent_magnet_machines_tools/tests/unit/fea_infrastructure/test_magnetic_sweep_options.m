function test_suite = test_magnetic_sweep_options()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_mesh_alias_and_motion_are_independent()
m=makeExternalSlottedMachine();
defaults=rnfoundry.em.rotary.radial.resolveMagneticSweepOptions(m);
assertEqual(defaults.MeshStrategy,'conventional');
assertEqual(defaults.MotionStrategy,'SlidingMesh');
assertEqual(defaults.DomainReduction,'Auto');
for name={'conventional','Conventional','sliding'}
    [~,o]=rnfoundry.em.rotary.radial.prepareMagneticSweep(m,struct('MeshStrategy',name{1}));
    assertEqual(o,defaults);
end
for domain={'Auto','PeriodicSector','FullMachine'}
    opts=struct('MeshStrategy','Tiled','MotionStrategy','slidingmesh', ...
        'DomainReduction',lower(domain{1}));
    o=rnfoundry.em.rotary.radial.resolveMagneticSweepOptions(m,opts);
    assertEqual(o.MeshStrategy,'tiled');
    assertEqual(o.MotionStrategy,'SlidingMesh');
    assertEqual(o.DomainReduction,domain{1});
    opts.MeshStrategy='sliding';
    o.MeshStrategy='conventional';
    assertEqual(rnfoundry.em.rotary.radial.resolveMagneticSweepOptions(m,opts),o);
end
end

function test_unsupported_strategies_fail_before_fea()
m=makeExternalSlottedMachine();
invalid={struct('MeshStrategy','SlidingMesh'),struct('MeshStrategy',42), ...
    struct('MotionStrategy','Remesh'),struct('MotionStrategy','tiled'), ...
    struct('DomainReduction','AntiperiodicSector'),struct('DomainReduction','unknown'), ...
    struct('DomainReduction',true),struct('MotionStrategy',{{'SlidingMesh'}})};
for k=1:numel(invalid)
    assertExceptionThrown(@() rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep( ...
        m,invalid{k}),'rnfoundry:em:InvalidSweepOptions');
end
end

function test_low_level_controls_are_rejected_before_fea()
m=makeExternalSlottedMachine();
names={'SolveMethod','UseFemm','QuietFemm','RotationMethod'};
values={'femmsession',true,true,'SlidingMesh'};
for k=1:numel(names)
    o=struct(); o.(names{k})=values{k};
    assertExceptionThrown(@() rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep(m,o), ...
        'rnfoundry:em:UnknownSweepOption');
end
end

function test_invalid_position_counts_are_rejected_before_fea()
m=makeExternalSlottedMachine();
for value={1,2.5,Inf}
    assertExceptionThrown(@() rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep( ...
        m,struct('NPositions',value{1})),'rnfoundry:em:InvalidSweepOptions');
end
end

function test_invalid_phase_currents_are_rejected_before_fea()
m=makeExternalSlottedMachine();
values={[0;0],[0;0;NaN],'not numeric'};
for k=1:numel(values)
    assertExceptionThrown(@() rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep( ...
        m,struct('PhaseCurrents',values{k})),'rnfoundry:em:InvalidSweepOptions');
end
end


function test_zero_current_default_and_explicit_values()
m=makeExternalSlottedMachine();
defaults=rnfoundry.em.rotary.radial.resolveMagneticSweepOptions(m,struct());
explicit=rnfoundry.em.rotary.radial.resolveMagneticSweepOptions( ...
    m,struct('PhaseCurrents',zeros(3,1)));
assertEqual(defaults.PhaseCurrents,zeros(3,1));
assertEqual(explicit.PhaseCurrents,zeros(3,1));
assertExceptionThrown(@() rnfoundry.em.rotary.radial.resolveMagneticSweepOptions( ...
    m,struct('PhaseCurrents',[0;1;0])),'rnfoundry:em:NonzeroSweepCurrent');
end

function test_air_gap_material_boundary_does_not_mutate_machine()
m=makeExternalSlottedMachine(); before=m.toStruct();
[defaultDesign,defaults]=rnfoundry.em.rotary.radial.prepareMagneticSweep(m,struct());
material=struct('Name','test vacuum','Mu_x',1,'Mu_y',1);
[explicitDesign,explicit]=rnfoundry.em.rotary.radial.prepareMagneticSweep( ...
    m,struct('AirGapMaterial',material));
assertEqual(defaults.AirGapMaterial,'Air');
assertEqual(explicit.AirGapMaterial,material);
assertEqual(defaultDesign.MagFEASimMaterials.AirGap,'Air');
assertEqual(explicitDesign.MagFEASimMaterials.AirGap,material);
assertEqual(m.toStruct(),before);
assertFalse(isfield(m.toStruct(),'AirGapMaterial'));
end

function test_closed_band_and_bore_seed_order()
p=struct('Holes',[],'BlockLabels',struct('BlockType','Air','Coords',[1 0],'InGroup',0));
q=rnfoundry.em.rotary.radial.fullMachineHoles(p);
assertEqual(numel(q.Holes),1);
assertEqual(q.Holes.Coords,[0 0]);
p.BlockLabels(2)=struct('BlockType','<No Mesh>','Coords',[0 0],'InGroup',7);
q=rnfoundry.em.rotary.radial.fullMachineHoles(p,0.079);
assertEqual(q.BlockLabels,p.BlockLabels(1));
assertEqual(numel(q.Holes),2);
assertEqual(q.Holes(1).Coords,[0.079 0]);
assertEqual(q.Holes(2).Coords,[0 0]);
assertEqual(q.Holes(2).InGroup,7);
end
