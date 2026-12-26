function [design,options]=prepareMagneticSweep(machine,options)
%PREPAREMAGNETICSWEEP Build temporary drawing input without machine mutation.
if nargin < 2, options=struct(); end
options=rnfoundry.em.rotary.radial.resolveMagneticSweepOptions(machine,options);
design=machine.toLegacyStruct();
design.MagFEASimMaterials.AirGap=options.AirGapMaterial;
design.MagFEASimMaterials=drawingMaterials(design.MagFEASimMaterials);
design.FirstSlotCenter=0;
end

function materials=drawingMaterials(materials)
% Separate component-only properties from the FEMM material schema.
% A name plus optional physical properties is a library reference.
names=fieldnames(materials);
for k=1:numel(names)
    m=materials.(names{k});
    if isstruct(m)
        extra=intersect(fieldnames(m),{'CoreLoss','Resistivity'});
        if ~isempty(extra), m=rmfield(m,extra); end
        if isfield(m,'Name') && isempty(setdiff(fieldnames(m),{'Name','Density'}))
            m=m.Name;
        end
        materials.(names{k})=m;
    end
end
end
