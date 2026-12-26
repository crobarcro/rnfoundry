function options = resolveGapForceSweepOptions(machine,options)
%RESOLVEGAPFORCESWEEPOPTIONS Validate full-ring remeshing or conforming annular motion.
if nargin < 2 || isempty(options), options=struct(); end
if ~isa(machine,'rnfoundry.em.rotary.radial.SlottedPMMachine') || ~isstruct(options) || ~isscalar(options)
    error('rnfoundry:em:InvalidGapForceSweepOptions','Expected a slotted machine and options struct.');
end
names=fieldnames(options);
if any(~ismember(names,{'Displacements','MeshStrategy','MotionStrategy','DomainReduction', ...
        'TracePitchDegrees','GapLayers','WarmStart','QualityLimits'}))
    error('rnfoundry:em:InvalidGapForceSweepOptions','Unknown gap-force sweep option.');
end
options=rnfoundry.em.rotary.radial.resolveSweepStrategies(options,'gap force');
if ~isfield(options,'Displacements')
    options.Displacements=[linspace(0,0.9*machine.g,3),0.95*machine.g];
end
d=options.Displacements;
if ~isnumeric(d) || ~isreal(d) || ~isvector(d) || isempty(d) ...
        || any(~isfinite(d(:))) || any(d(:)<0) || any(d(:)>=machine.g)
    error('rnfoundry:em:InvalidGapForceSweepOptions', ...
        'Displacements must be a finite real vector in [0,g).');
end
options.Displacements=double(d(:));
tiled=strcmp(options.MeshStrategy,'tiled');
if ~tiled
    if any(isfield(options,{'TracePitchDegrees','GapLayers','WarmStart','QualityLimits'}))
        error('rnfoundry:em:InvalidGapForceSweepOptions','Strip controls require tiled meshing.');
    end
    return
end
if ~isfield(options,'TracePitchDegrees'), options.TracePitchDegrees=.08; end
if ~isfield(options,'GapLayers'), options.GapLayers=7; end
if ~isfield(options,'WarmStart'), options.WarmStart=true; end
if ~isfield(options,'QualityLimits'), options.QualityLimits=[1e-6 1e-4 0]; end
p=options.TracePitchDegrees; n=options.GapLayers; q=options.QualityLimits;
if ~isnumeric(p) || ~isscalar(p) || ~isreal(p) || ~isfinite(p) || p<=0 || ...
        ~isnumeric(n) || ~isscalar(n) || ~isreal(n) || n~=fix(n) || n<1 || n>256 || ...
        ~islogical(options.WarmStart) || ~isscalar(options.WarmStart) || ...
        ~isnumeric(q) || ~isreal(q) || ~isvector(q) || numel(q)~=3 || ...
        any(~isfinite(q)) || any(q<0)
    error('rnfoundry:em:InvalidGapForceSweepOptions', ...
        'Expected a positive pitch, 1..256 layers, logical WarmStart and three nonnegative limits.');
end
% XFEMM indexes strip nodes with signed integer indices.
if (double(n)+1)*360/double(p)>double(intmax('int32'))
    error('rnfoundry:em:InvalidGapForceSweepOptions','The requested strip exceeds the native index range.');
end
options.TracePitchDegrees=double(p);
options.GapLayers=double(n);
options.QualityLimits=reshape(double(q),1,3);
% Leave room for nodes on polygonal faces, while retaining 99.8% of g.
if any(d>=.998*machine.g)
    error('rnfoundry:em:InsufficientCollar','Displacement reaches the deformable collar limit. Use Remesh.');
end
end
