function [mass,diagnostics]=prepareRadialSlottedProperties(machine,sweep)
%PREPARERADIALSLOTTEDPROPERTIES Legacy one-stack masses (kg), J (kg m^2)
% and nominal open-circuit observations, without further solver calls.
if ~isa(machine,'rnfoundry.em.rotary.radial.SlottedPMMachine') || ...
        ~isa(sweep,'rnfoundry.em.fea.MagneticSweepResult')
    error('rnfoundry:em:InvalidPropertyInputs','Expected a slotted machine and its magnetic sweep.');
end
validateattributes(sweep.ArmatureIronArea,{'numeric'},{'scalar','real','finite','positive'});
validateattributes(sweep.PerPoleRadialForce,{'numeric'},{'scalar','real','finite'});
validateattributes(sweep.ToothFluxDensity,{'numeric'},{'nonempty','real','finite'});
validateattributes(sweep.AirGapField.Magnitude,{'numeric'},{'nonempty','real','finite'});
a=machine.Armature; f=machine.Field; w=a.Winding;
poles=w.PoleCount;
field.Magnet=part(f.MagnetMaterial,7500, ...
    .5*(f.Rmo^2-f.Rmi^2)*f.thetam*poles*machine.ls);
field.BackIron=part(f.BackIronMaterial,7800, ...
    .5*(f.Rbo^2-f.Rbi^2)*machine.thetap*poles*machine.ls);
field.Support=0;
field.Total=field.Magnet.Mass+field.BackIron.Mass+field.Support;
rInner=min(f.Rbi,f.Rmi); rOuter=max(f.Rbo,f.Rmo);
field.PolarMomentOfInertia=.5*field.Total*(rInner^2+rOuter^2);

armature.Winding=part(w.Conductor.Material,8960,w.CopperVolume);
armature.Iron=part(a.IronMaterial,7800,sweep.ArmatureIronArea*machine.ls);
armature.Iron.Area=sweep.ArmatureIronArea;
armature.Iron.AreaSource='MagneticSweepResult.ArmatureIronArea';
armature.Support=0; armature.Epoxy=0;
armature.Total=armature.Winding.Mass+armature.Iron.Mass+armature.Support+armature.Epoxy;
mass=struct('Field',field,'Armature',armature,'Total',field.Total+armature.Total);

force=sweep.PerPoleRadialForce;
faceArea=2*pi*a.Ra*(1-a.thetasg/a.thetas)*machine.ls;
diagnostics=struct('PeakArmatureToothFluxDensity',max(sweep.ToothFluxDensity(:)), ...
    'PeakAirGapFluxDensity',max(sweep.AirGapField.Magnitude(:)), ...
    'NominalPerPoleRadialForce',force,'ForcePerAreaToothSurface',force*poles/faceArea, ...
    'ForceDefinition','Projected domain resultant per modelled pole');
if isfield(sweep.Provenance,'DomainReduction')
    diagnostics.ForceDomain=sweep.Provenance.DomainReduction;
end
end

function p=part(material,legacyDensity,volume)
% Named FEMM magnetic library entries commonly have no density. Use
% designandevaloptions_common defaults for these and report the assumption.
density=legacyDensity; source='Legacy default';
if isstruct(material) && isfield(material,'Density') && ~isempty(material.Density)
    density=material.Density;
    source='Material.Density';
end
validateattributes(density,{'numeric'},{'scalar','real','finite','positive'});
p=struct('Volume',volume,'Density',density,'DensitySource',source,'Mass',density*volume);
end
