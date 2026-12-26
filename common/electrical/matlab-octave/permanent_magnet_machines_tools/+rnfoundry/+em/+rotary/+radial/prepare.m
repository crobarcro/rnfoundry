function [prepared,raw]=prepare(machine,options)
%PREPARE Offline radial-slotted preparation. Returns value objects only.
%   [P,RAW] = rnfoundry.em.rotary.radial.prepare(M,OPTIONS)
%   OPTIONS.Magnetic contains sweep options (including MeshStrategy).
%   OPTIONS.NSkewPositions defaults to 10, OPTIONS.IncludeLosses to true.
%   OPTIONS.GapForce defaults to [] (disabled). Supply a scalar options
%   struct to invoke the existing full-machine eccentric remesh service.
%   Inductance shares the region settings but uses stationary d/q solves.
if nargin<2, options=struct(); end
if ~isstruct(options) || ~isscalar(options) || ...
        ~isempty(setdiff(fieldnames(options),{'Magnetic','NSkewPositions','IncludeLosses','GapForce'}))
    error('rnfoundry:em:InvalidPreparationOptions','Unsupported preparation option.');
end
if ~isfield(options,'Magnetic'), options.Magnetic=struct(); end
if ~isfield(options,'IncludeLosses'), options.IncludeLosses=true; end
if ~isfield(options,'GapForce'), options.GapForce=[]; end
if ~islogical(options.IncludeLosses) || ~isscalar(options.IncludeLosses)
    error('rnfoundry:em:InvalidPreparationOptions','IncludeLosses must be a scalar logical.');
end
fit=struct();
if isfield(options,'NSkewPositions'), fit.NSkewPositions=options.NSkewPositions; end
rnfoundry.em.rotary.radial.resolveSkewPositions(fit);
[design,sweep]=rnfoundry.em.rotary.radial.prepareMagneticSweep(machine,options.Magnetic);
rnfoundry.em.rotary.radial.inductanceDomain(design);
if options.IncludeLosses
    if isfield(options.Magnetic,'CollectCoreField') && ~sweep.CollectCoreField
        error('rnfoundry:em:InvalidPreparationOptions','Losses require core-field collection.');
    end
    if exist('lsqlin','file')~=2 && ...
            ~(exist('mlsei','file')==2 && exist('mexlsei','file')==3)
        error('rnfoundry:em:MissingConstrainedFit', ...
            'Winding loss fitting requires lsqlin or RNFoundry mlsei with mexlsei.');
    end
    sweep.CollectCoreField=true;
end
gap=options.GapForce;
if ~isequal(gap,[])
    if ~isstruct(gap) || ~isscalar(gap)
        error('rnfoundry:em:InvalidPreparationOptions','GapForce must be [] or a scalar struct.');
    end
    gap=rnfoundry.em.rotary.radial.resolveGapForceSweepOptions(machine,gap);
end
mesh=rmfield(sweep,{'NPositions','CollectCoreField','PhaseCurrents', ...
    'MeshStrategy','MotionStrategy','DomainReduction'});
raw.Magnetic=rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep(machine,sweep);
prepared=rnfoundry.em.rotary.radial.prepareRadialSlottedMagneticModel(machine,raw.Magnetic,fit);
prepared=prepared.withProperties(raw.Magnetic);
if options.IncludeLosses, prepared=prepared.withLosses(raw.Magnetic); end
raw.Inductance=rnfoundry.em.rotary.radial.runRadialSlottedInductance(machine,mesh);
prepared=prepared.withInductance(raw.Inductance);
raw.GapForce=[];
if ~isempty(gap)
    raw.GapForce=rnfoundry.em.rotary.radial.runRadialSlottedGapForceSweep(machine,gap);
    prepared=prepared.withGapForce( ...
        rnfoundry.em.rotary.radial.prepareRadialSlottedGapForceModel(machine,raw.GapForce));
end
end
