function validateEvaluationMachine(machine,preparation)
%VALIDATEEVALUATIONMACHINE Check drawing inputs before creating a solver session.
machine.validate();
d=machine.toLegacyStruct();
materials=d.MagFEASimMaterials;
keys=fieldnames(materials);
for k=1:numel(keys)
    item=materials.(keys{k});
    if isstruct(item) && isscalar(item) && isfield(item,'Name')
        if isfield(item,'Density') && ~isempty(item.Density)
            validateattributes(item.Density,{'numeric'},{'real','finite','scalar','positive'});
        end
        item=item.Name;
    end
    if ~ischar(item) || ~isrow(item) || isempty(strtrim(item))
        error('rnfoundry:em:MissingEvaluationMaterial','Supply a named %s material.',keys{k});
    end
end
iron=materials.ArmatureYoke;
if preparation.IncludeLosses && isstruct(iron) && isfield(iron,'CoreLoss')
    coeff=iron.CoreLoss;
    if ~isstruct(coeff) || ~isscalar(coeff) || ~all(isfield(coeff,{'kh','kc','ke','beta'}))
        error('rnfoundry:em:InvalidCoreCoefficients','Provide kh, kc, ke and beta.');
    end
    for key={'kh','kc','ke','beta'}
        validateattributes(coeff.(key{1}),{'numeric'},{'scalar','real','finite','nonnegative'});
    end
    if coeff.beta<=1, error('rnfoundry:em:InvalidCoreCoefficients','beta must exceed one.'); end
end
settings=struct();
if isfield(preparation,'Magnetic'), settings=preparation.Magnetic; end
s=rnfoundry.em.rotary.radial.resolveMagneticSweepOptions(machine,settings);
rnfoundry.em.rotary.radial.inductanceDomain(d);
if strcmp(s.MeshStrategy,'tiled')
    rnfoundry.em.rotary.radial.resolveTiledSector(machine,s.DomainReduction);
else
    rnfoundry.em.rotary.radial.resolveMagneticSweepDomain(machine,s.DomainReduction);
end
end
