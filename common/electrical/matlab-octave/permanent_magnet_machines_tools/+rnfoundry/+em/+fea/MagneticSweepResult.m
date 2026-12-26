classdef MagneticSweepResult
    %MAGNETICSWEEPRESULT Value-semantic raw magnetic FEA observations.
    properties (SetAccess = private)
        Positions
        CoggingTorque
        DirectFluxLinkage
        ToothFluxDensity
        SlotVectorPotential
        SlotFlux
        CoreField
        AirGapField
        CoilArea
        ArmatureIronArea
        PerPoleRadialForce
        Provenance
    end
    methods
        function obj = MagneticSweepResult(s)
            required = {'Positions','CoggingTorque','DirectFluxLinkage', ...
                'ToothFluxDensity','SlotVectorPotential','SlotFlux', ...
                'AirGapField','CoilArea','ArmatureIronArea', ...
                'PerPoleRadialForce','Provenance'};
            if nargin ~= 1 || ~isstruct(s) || ~all(isfield(s,required))
                error('rnfoundry:em:InvalidMagneticSweepResult', ...
                      'MagneticSweepResult requires all documented raw-result fields.');
            end
            n = numel(s.Positions);
            if n < 2 || any(~isfinite(s.Positions(:))) || ...
                    numel(s.CoggingTorque) ~= n || ...
                    numel(s.ToothFluxDensity) ~= n || ...
                    size(s.DirectFluxLinkage,1) ~= n || ...
                    size(s.AirGapField.Magnitude,1) ~= n
                error('rnfoundry:em:InvalidMagneticSweepResult', ...
                      'Raw observation dimensions must agree with Positions.');
            end
            if isfield(s,'CoreField') && ~isempty(s.CoreField)
                c=s.CoreField;
                if ~isstruct(c) || ~isscalar(c) || ~all(isfield(c, ...
                        {'Position','Centroids','dV','AngularStep','ModelledPoles','Bx','By'}))
                    error('rnfoundry:em:InvalidCoreField','Missing core-field observations.');
                end
                count=numel(c.dV);
                if count<1 || ~isequal(c.Position(:),s.Positions(:)) ...
                        || ~isequal(size(c.Centroids),[count 2]) ...
                        || ~isequal(size(c.dV),[count 1]) || any(c.dV<=0) ...
                        || ~isequal(size(c.Bx),[count n]) || ~isequal(size(c.By),[count n]) ...
                        || any(~isfinite(c.Bx(:))) || any(~isfinite(c.By(:))) ...
                        || any(~isfinite(c.dV)) || any(~isfinite(c.Centroids(:)))
                    error('rnfoundry:em:InvalidCoreField','Expected finite elements by position and positive volumes.');
                end
                validateattributes(c.AngularStep,{'numeric'},{'scalar','finite','positive'});
                validateattributes(c.ModelledPoles,{'numeric'},{'scalar','integer','positive','finite'});
                obj.CoreField=c;
            end
            for k = 1:numel(required), obj.(required{k}) = s.(required{k}); end
        end
    end
end
