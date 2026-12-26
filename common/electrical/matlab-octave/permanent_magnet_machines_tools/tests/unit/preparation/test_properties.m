function test_suite=test_properties()
try, test_functions=localfunctions(); catch, end %#ok<NASGU>
initTestSuite;
end

function test_mass_and_diagnostics_both_orientations()
machines={makeExternalSlottedMachine(),makeInternalSlottedMachine()};
for k=1:2
    m=machines{k}; s=m.toStruct();
    s.Field.MagnetMaterial.Density=7550;
    s.Field.BackIronMaterial.Density=7770;
    s.Armature.IronMaterial.Density=7100;
    s.Armature.Winding.Conductor.Material.Density=8910;
    m=rnfoundry.em.rotary.radial.SlottedPMMachine.fromStruct(s);
    data=makeMagneticSweepData(3);
    data.ArmatureIronArea=.007; data.ToothFluxDensity=[1;1.4;1.3];
    data.AirGapField.Magnitude=[.3 .9;.4 .7;.2 .5]; data.PerPoleRadialForce=-42;
    raw=rnfoundry.em.fea.MagneticSweepResult(data);
    [mass,diagnostics]=rnfoundry.em.rotary.radial.prepareRadialSlottedProperties(m,raw);
    d=m.toLegacyStruct(); d.ArmatureIronArea=data.ArmatureIronArea;
    densities=struct('MagnetDensity',7550,'FieldIronDensity',7770,'ArmatureIronDensity',7100, ...
        'CopperDensity',8910,'EpoxyDensity',1100);
    legacy=materialmasses_RADIAL_SLOTTED(d,struct('Evaluation',densities));
    assertElementsAlmostEqual([mass.Field.Magnet.Mass mass.Field.BackIron.Mass ...
        mass.Armature.Winding.Mass mass.Armature.Iron.Mass mass.Total], ...
        [legacy.MagnetMass legacy.FieldIronMass legacy.CopperMass legacy.ArmatureIronMass ...
         legacy.TotalMass],'absolute',1e-12);
    if k==1, rr=d.Rbi^2+d.Rmo^2; else, rr=d.Rmi^2+d.Rbo^2; end
    assertElementsAlmostEqual(mass.Field.PolarMomentOfInertia,.5*rr*legacy.RotorMass,'absolute',1e-14);
    assertEqual(diagnostics.PeakArmatureToothFluxDensity,1.4);
    assertEqual(diagnostics.PeakAirGapFluxDensity,.9);
    assertEqual(diagnostics.NominalPerPoleRadialForce,-42);
    pressure=-42*d.Poles/(m.Armature.Ra*2*pi*(1-d.thetasg/d.thetas)*d.ls);
    assertElementsAlmostEqual(diagnostics.ForcePerAreaToothSurface,pressure,'absolute',1e-10);
    drawing=rnfoundry.em.rotary.radial.prepareMagneticSweep(m);
    assertEqual(drawing.MagFEASimMaterials.Magnet,'test magnet');
    assertEqual(s,m.toStruct());
end
end
