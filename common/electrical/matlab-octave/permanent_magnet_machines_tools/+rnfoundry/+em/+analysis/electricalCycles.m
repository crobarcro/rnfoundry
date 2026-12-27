function a=electricalCycles(t,phase,rate,v,i,copies,options,sourceGaps)
%ELECTRICALCYCLES Angle-domain fundamental and band-limited distortion.
% Local active power and true PF retain physical time weights.
if nargin<8, sourceGaps=[]; end
if nargin<7, options=struct(); end
if ~isequal(size(v),size(i))
    error('rnfoundry:em:InvalidHistory','Current and voltage dimensions must match.');
end
t=t(:);
n=size(v,2);
a=rnfoundry.em.analysis.trackOrders(t,phase,rate,[v i],options,sourceGaps);
for k=1:numel(a.Cycles)
    c=a.Cycles(k);
    b=c.Time;
    idx=c.SourceIndices(1):c.SourceIndices(2);
    source=t(idx);
    ts=[b(1);source(source>b(1) & source<b(2));b(2)];
    vi=interp1(source,[v(idx,:) i(idx,:)],ts);
    local=rnfoundry.em.analysis.terminalPower(ts,vi(:,1:n),vi(:,n+1:end),copies);
    a.Cycles(k).ActivePower=local.ActivePower;
    a.Cycles(k).ApparentPower=local.ApparentPower;
    a.Cycles(k).PowerFactor=local.PowerFactor;
    u=c.Phasor(1,1:n);
    j=c.Phasor(1,n+1:end);
    z=copies*sum(u.*conj(j));
    if ~c.Valid, z=complex(NaN,NaN); end
    a.Cycles(k).FundamentalActivePower=real(z);
    a.Cycles(k).FundamentalReactivePower=imag(z);
    a.Cycles(k).VoltageTHD=c.THD(1:n);
    a.Cycles(k).CurrentTHD=c.THD(n+1:end);
    a.Cycles(k).DisplacementFactor=NaN;
    if abs(z)>64*eps(local.ApparentPower)
        a.Cycles(k).DisplacementFactor=real(z)/abs(z);
    end
    a.Cycles(k).QuasiSteady=c.Valid && c.StationarySpeed;
end
end
