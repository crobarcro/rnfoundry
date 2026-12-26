classdef RadialSlottedInductanceResult
    % Two stationary, single-phase excitations. Positions are pole spans.
    % The legacy CoilInductance is the linkage/current of the entire
    % modelled circuit. Retain its signed neighbour observation as well.
    properties (SetAccess=private)
        ExcitationCurrent
        DAxis
        QAxis
        Provenance
    end
    methods
        function obj=RadialSlottedInductanceResult(current,d,q,provenance)
            validateattributes(current,{'numeric'},{'scalar','real','finite','positive'});
            if ~isstruct(provenance) || ~isscalar(provenance) || ...
                    ~all(isfield(provenance,{'CoilsPerModelledPhase','SectorCopies','TurnsPerCoil'}))
                error('rnfoundry:em:InvalidInductance','Missing modelled winding count.');
            end
            validateattributes(provenance.TurnsPerCoil,{'numeric'},{'scalar','integer','positive','finite'});
            validateattributes(provenance.SectorCopies,{'numeric'},{'scalar','integer','positive','finite'});
            count=provenance.CoilsPerModelledPhase;
            validateattributes(count,{'numeric'},{'scalar','integer','positive','finite'});
            obj.ExcitationCurrent=current;
            obj.DAxis=axisResult(d,current,count);
            obj.QAxis=axisResult(q,current,count);
            obj.Provenance=provenance;
        end
    end
end

function axis=axisResult(observation,current,count)
% Columns are fractional pole position, excited and adjacent linkage (Wb).
validateattributes(observation,{'numeric'},{'real','finite','size',[1 3]});
axis=struct('Position',observation(1),'ExcitedLinkage',observation(2), ...
    'NeighbourLinkage',observation(3),'SelfInductance',observation(2)/current, ...
    'MutualInductance',abs(observation(3))/current);
axis.MeanCoilSelf=axis.SelfInductance/count;
axis.MeanCoilMutual=axis.MutualInductance/count;
end
