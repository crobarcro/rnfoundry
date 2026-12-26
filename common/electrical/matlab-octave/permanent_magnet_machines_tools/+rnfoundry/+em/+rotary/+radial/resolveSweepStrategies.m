function options = resolveSweepStrategies(options,sweep)
%RESOLVESWEEPSTRATEGIES Canonical names for the supported radial FEA paths.
%   A mesh describes construction, motion describes how positions change,
%   and domain reduction describes how much of the machine is drawn.
switch sweep
    case 'magnetic'
        meshes = {'conventional','tiled'};
        motion = 'SlidingMesh';
        domains = {'Auto','FullMachine','PeriodicSector'};
        id = 'rnfoundry:em:InvalidSweepOptions';
    case 'gap force'
        id = 'rnfoundry:em:InvalidGapForceSweepOptions';
        meshes = {'conventional','tiled'};
        if ~isfield(options,'MeshStrategy') && isfield(options,'MotionStrategy') ...
                && ischar(options.MotionStrategy) && strcmpi(options.MotionStrategy,'AnnularDisplacement')
            options.MeshStrategy='tiled';
        end
        motion = 'Remesh';
        if strcmp(choice('MeshStrategy',meshes),'tiled')
            motion = 'AnnularDisplacement';
        end
        domains = {'FullMachine'};
    otherwise
        error('rnfoundry:em:InvalidSweepOptions','Unknown radial sweep type.');
end
options.MeshStrategy = choice('MeshStrategy',meshes);
options.MotionStrategy = choice('MotionStrategy',{motion});
options.DomainReduction = choice('DomainReduction',domains);

    function value = choice(name,allowed)
        value = allowed{1};
        if ~isfield(options,name), return; end
        requested = options.(name);
        if ischar(requested) && isrow(requested)
            if strcmp(name,'MeshStrategy') && strcmpi(requested,'sliding')
                requested = 'conventional';
            end
            match = strcmpi(requested,allowed);
            if any(match)
                value = allowed{match};
                return
            end
        end
        error(id,'Supported %s values for the %s sweep are %s.', ...
            name,sweep,strjoin(allowed,', '));
    end
end
