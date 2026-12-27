function a=terminalPower(t,v,i,copies)
%TERMINALPOWER Outgoing current, simultaneous phase quantities (rows in time).
% Active power uses elapsed time. Nonactive power includes distortion.
if nargin<4, copies=1; end
validateattributes(t,{'numeric'},{'real','finite','vector'});
validateattributes(v,{'numeric'},{'real','finite','2d','nonempty'});
validateattributes(i,{'numeric'},{'real','finite','size',size(v)});
validateattributes(copies,{'numeric'},{'real','finite','positive','integer','scalar'});
t=double(t(:));
if numel(t)<2 || any(diff(t)<=0) || size(v,1)~=numel(t)
    error('rnfoundry:em:InvalidHistory','Supply increasing times and one phase row per time.');
end
v=double(v); i=double(i); copies=double(copies);
duration=t(end)-t(1);
a.InstantaneousPower=copies*sum(v.*i,2);
a.Energy=rnfoundry.em.analysis.energy(t,a.InstantaneousPower);
a.ActivePower=a.Energy.Net/duration;
a.PhaseActivePower=copies*trapz(t,v.*i,1)/duration;
a.VoltageRMS=sqrt(trapz(t,v.^2,1)/duration);
a.CurrentRMS=sqrt(trapz(t,i.^2,1)/duration);
a.ApparentPower=copies*norm(a.VoltageRMS)*norm(a.CurrentRMS);
a.PowerFactor=NaN;
if a.ApparentPower>0
    a.PowerFactor=max(-1,min(1,a.ActivePower/a.ApparentPower));
end
a.NonactivePower=sqrt(max(0,a.ApparentPower^2-a.ActivePower^2));
a.InstantaneousImaginaryPower=[];
a.ZeroSequencePower=[];
a.AlphaBetaPower=[];
if size(v,2)==3
    % Power invariant Clarke transform. q positive for lagging abc current.
    clarke=sqrt(2/3)*[1 -.5 -.5;0 sqrt(3)/2 -sqrt(3)/2;ones(1,3)/sqrt(2)];
    u=v*clarke.'; j=i*clarke.';
    a.InstantaneousImaginaryPower=copies*(u(:,2).*j(:,1)-u(:,1).*j(:,2));
    a.ZeroSequencePower=copies*u(:,3).*j(:,3);
    a.AlphaBetaPower=copies*sum(u(:,1:2).*j(:,1:2),2);
end
end
