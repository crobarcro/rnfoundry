classdef PreparedMagneticModel
    %PREPAREDMAGNETICMODEL Fitted magnetic section of a prepared machine.
    properties (SetAccess = private)
        FluxLinkageModel
        CoggingTorqueModel
        RawCogging = []
    end
    methods
        function obj = PreparedMagneticModel(fluxModel,coggingModel,rawCogging)
            if ~isa(fluxModel,'rnfoundry.em.FluxLinkageModel') ...
                    || ~isa(coggingModel,'rnfoundry.em.CoggingTorqueModel')
                error('rnfoundry:em:InvalidPreparedMagneticModel', ...
                    'Both fitted magnetic model value objects are required.');
            end
            obj.FluxLinkageModel=fluxModel;
            obj.CoggingTorqueModel=coggingModel;
            if nargin>=3, obj.RawCogging=rawCogging; end
        end
        function x=sweepPosition(obj,lookupPosition,slotPosition)
            % Invert the slot-A and peak-linkage shifts, in pole spans.
            % Slot position is measured from the first slot centre.
            if nargin<3, slotPosition=0; end
            validateattributes(slotPosition,{'numeric'},{'real','finite','scalar'});
            validateattributes(lookupPosition,{'numeric'},{'real','finite'});
            x=double(lookupPosition)+obj.FluxLinkageModel.PeakFluxLinkageFEAPosition ...
                +double(slotPosition);
        end
    end
end
