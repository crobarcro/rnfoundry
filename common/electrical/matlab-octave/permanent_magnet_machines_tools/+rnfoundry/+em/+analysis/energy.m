function e=energy(t,p)
%ENERGY Signed integral and positive/negative magnitudes for sampled power.
% Split each trapezoid at any interpolated zero crossing.
dt=diff(t(:));
a=p(1:end-1,:); b=p(2:end,:);
positive=(max(a,0)+max(b,0))/2;
negative=(max(-a,0)+max(-b,0))/2;
cross=(a>0 & b<0) | (a<0 & b>0);
correction=abs(a(cross).*b(cross))./(2*abs(a(cross)-b(cross)));
positive(cross)=positive(cross)-correction;
negative(cross)=negative(cross)-correction;
e.Net=trapz(t,p,1);
e.Exported=dt.'*positive;
e.Imported=dt.'*negative;
end
