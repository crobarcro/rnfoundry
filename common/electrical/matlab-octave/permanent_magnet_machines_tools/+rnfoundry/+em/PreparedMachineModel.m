classdef PreparedMachineModel
    %PREPAREDMACHINEMODEL Immutable-by-interface numerical preparation boundary.
    properties (SetAccess = private)
        Machine
        Magnetic
        Circuit
        Losses
        GapForce
        MassProperties
        Diagnostics
    end
    methods
        function obj = PreparedMachineModel(machine,magnetic,gapForce)
            if nargin < 3, gapForce = []; end
            if ~isa(machine,'rnfoundry.em.Machine') ...
                    || ~isa(magnetic,'rnfoundry.em.PreparedMagneticModel')
                error('rnfoundry:em:InvalidPreparedMachineModel', ...
                    'A canonical machine and prepared magnetic section are required.');
            end
            if ~isempty(gapForce) && ~isa(gapForce,'rnfoundry.em.RadialGapForceModel')
                error('rnfoundry:em:InvalidPreparedMachineModel','GapForce has an invalid type.');
            end
            obj.Machine=machine; obj.Magnetic=magnetic;
            obj.Circuit=[]; obj.Losses=[]; obj.GapForce=gapForce;
            obj.MassProperties=[]; obj.Diagnostics=[];
        end
        function result = withProperties(obj,raw)
            result=obj;
            [mass,diagnostics]=rnfoundry.em.rotary.radial.prepareRadialSlottedProperties(obj.Machine,raw);
            result.MassProperties=mass;
            result.Diagnostics=diagnostics;
        end
        function result = withLosses(obj,raw)
            result=obj;
            result.Losses=rnfoundry.em.rotary.radial.prepareRadialSlottedLosses(obj.Machine,raw,obj.Magnetic);
        end
        function result = withInductance(obj,raw)
            result=obj;
            result.Circuit=rnfoundry.em.rotary.radial.prepareRadialSlottedCircuit(obj.Machine,raw);
        end
        function result = withGapForce(obj,gapForce)
            if ~isempty(gapForce) && ~isa(gapForce,'rnfoundry.em.RadialGapForceModel')
                error('rnfoundry:em:InvalidPreparedMachineModel','GapForce has an invalid type.');
            end
            result = obj;
            result.GapForce = gapForce;
        end
    end
end
