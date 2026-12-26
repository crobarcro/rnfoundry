function nSkewPositions=resolveSkewPositions(options)
%RESOLVESKEWPOSITIONS Validate the skew quadrature before starting FEA.
if ~isstruct(options) || ~isscalar(options)
    error('rnfoundry:em:InvalidMagneticPreparationOptions', ...
        'Magnetic preparation options must be a scalar structure.');
end
names=fieldnames(options);
if any(~strcmp(names,'NSkewPositions'))
    error('rnfoundry:em:InvalidMagneticPreparationOptions', ...
        'Only NSkewPositions is supported by magnetic preparation.');
end
if isfield(options,'NSkewPositions'), nSkewPositions=options.NSkewPositions;
else, nSkewPositions=10;
end
if ~isnumeric(nSkewPositions) || ~isscalar(nSkewPositions) ...
        || ~isreal(nSkewPositions) || ~isfinite(nSkewPositions) || nSkewPositions<1 ...
        || nSkewPositions~=fix(nSkewPositions)
    error('rnfoundry:em:InvalidMagneticPreparationOptions', ...
        'NSkewPositions must be a finite positive integer scalar.');
end
end
