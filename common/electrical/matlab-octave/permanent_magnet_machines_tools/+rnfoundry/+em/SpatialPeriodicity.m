classdef SpatialPeriodicity
    %SPATIALPERIODICITY One cycle per Pitch metres or mechanical radians.
    % Reference is the position at zero phase. Phase is never wrapped.
    properties (SetAccess=private)
        Pitch
        Reference
    end
    methods (Static)
        function p=cogging(poles,slots)
            validateattributes(poles,{'numeric'},{'integer','positive','finite','scalar'});
            validateattributes(slots,{'numeric'},{'integer','positive','finite','scalar'});
            p=rnfoundry.em.SpatialPeriodicity(2*pi/lcm(double(poles),double(slots)));
        end
    end
    methods
        function obj=SpatialPeriodicity(pitch,reference)
            if nargin<2, reference=0; end
            validateattributes(pitch,{'numeric'},{'real','finite','positive','scalar'});
            validateattributes(reference,{'numeric'},{'real','finite','scalar'});
            obj.Pitch=double(pitch);
            obj.Reference=double(reference);
        end
        function y=phase(obj,position)
            validateattributes(position,{'numeric'},{'real','finite'});
            y=(double(position)-obj.Reference)*(2*pi/obj.Pitch);
        end
        function y=rate(obj,speed)
            validateattributes(speed,{'numeric'},{'real','finite'});
            y=double(speed)*(2*pi/obj.Pitch);
        end
        function y=frequency(obj,speed)
            y=abs(obj.rate(speed))/(2*pi);
        end
    end
end
