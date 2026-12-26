classdef ActiveRectifier
    %ACTIVERECTIFIER Averaged three-phase bridge with d/q PI current control.
    % Use explicit gains [d q] and a fixed [Id Iq] or reference(t,theta,omega).
    % All dynamic state belongs to the ODE, including the two PI integrals.
    properties (SetAccess=private)
        Vdc
        Rds
        Kp
        Ki
        Reference
        EnableTime
    end
    methods
        function obj=ActiveRectifier(vdc,rds,kp,ki,reference,enableTime)
            validateattributes(vdc,{'numeric'},{'real','scalar','finite','positive'});
            validateattributes(rds,{'numeric'},{'real','scalar','finite','nonnegative'});
            validateattributes(kp,{'numeric'},{'real','vector','numel',2,'finite','nonnegative'});
            validateattributes(ki,{'numeric'},{'real','vector','numel',2,'finite','nonnegative'});
            obj.Vdc=double(vdc);
            obj.Rds=double(rds);
            obj.Kp=double(kp(:));
            obj.Ki=double(ki(:));
            if ~isa(reference,'function_handle'), reference=pair(reference); end
            obj.Reference=reference;
            if nargin<6
                obj.EnableTime=-Inf;
            else
                validateattributes(enableTime,{'numeric'},{'real','scalar','finite'});
                obj.EnableTime=double(enableTime);
            end
        end

        function [terminal,rate,sample]=evaluate(obj,t,theta,omega,current,integral,p)
            % Match prescribedmotodetorquefcn_activerect_ROTARY's angle,
            % feed-forward, phase voltage sign and two voltage limits.
            pairs=pi/p.Machine.PoleSpan;
            angle=pairs*theta+pi;
            dq=abc2dq0(current,angle,true);
            reference=obj.Reference;
            if isa(reference,'function_handle'), reference=pair(reference(t,theta,omega)); end
            err=reference-dq(1:2);
            if t<=obj.EnableTime
                rate=zeros(2,1);
                v=zeros(2,1);
                bridge=zeros(3,1);
            else
                rate=err;
                command=obj.Kp.*err+obj.Ki.*integral;
                limit=.5*obj.Vdc;
                axis=p.Circuit.DAxisInductance;
                ls=axis.PhaseSelf-axis.PhaseMutual;
                feedforward=pairs*omega*[-ls*dq(2);p.Magnetic.FluxLinkageModel.PhasePeak];
                v=min(limit,max(-limit,command))+feedforward;
                bridge=-dq02abc(v,angle,true);
                bridge=bridge/max(1,max(abs(bridge))/obj.Vdc);
            end
            terminal=bridge+obj.Rds*current;
            if nargout>2
                sample=struct('CurrentDQ',dq(1:2).','Reference',reference.', ...
                    'Error',err.','Integral',integral.','VoltageDQ',v.', ...
                    'BridgeVoltage',bridge.','Duty',bridge.'/obj.Vdc);
            end
        end
    end
end

function v=pair(v)
if ~isnumeric(v) || ~isvector(v) || numel(v)~=2 || ~isreal(v) || any(~isfinite(v))
    error('rnfoundry:em:InvalidCurrentReference','Supply finite direct and quadrature reference currents.');
end
v=double(v(:));
end
