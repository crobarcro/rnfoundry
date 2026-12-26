classdef RadialGapForceSweepResult
    %RADIALGAPFORCESWEEPRESULT Raw full-machine eccentric closing-force samples.
    % Displacements are field-assembly translations toward negative global x
    % in metres. ClosingForce is the absolute global-x force in newtons for
    % the complete full-machine, stack-length-scaled FEM problem.
    properties (SetAccess = private)
        Displacements
        ClosingForce
        ForceX
        ForceY
        Provenance
    end
    methods
        function obj = RadialGapForceSweepResult(displacements,force,provenance,components)
            if (nargin ~= 3 && nargin ~= 4) || ~isnumeric(displacements) || ~isnumeric(force) ...
                    || ~isreal(displacements) || ~isreal(force) ...
                    || ~isvector(displacements) || ~isvector(force) ...
                    || isempty(displacements) || numel(displacements) ~= numel(force) ...
                    || any(~isfinite(displacements(:))) || any(~isfinite(force(:))) ...
                    || ~isstruct(provenance)
                error('rnfoundry:em:InvalidRadialGapForceSweepResult', ...
                    'Displacements and force must be aligned finite real vectors.');
            end
            obj.Displacements = displacements(:);
            obj.ClosingForce = force(:);
            if nargin==4
                if ~isnumeric(components) || ~isreal(components) || ...
                        ~isequal(size(components),[numel(force),2]) || ...
                        any(~isfinite(components(:))) || any(abs(components(:,1))~=force(:))
                    error('rnfoundry:em:InvalidRadialGapForceSweepResult','Expected signed x/y forces aligned with |Fx|.');
                end
                obj.ForceX=components(:,1);
                obj.ForceY=components(:,2);
            end
            obj.Provenance = provenance;
        end
    end
end
