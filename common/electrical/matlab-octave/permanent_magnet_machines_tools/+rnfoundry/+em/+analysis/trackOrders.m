function a=trackOrders(t,phase,rate,y,options,sourceGaps)
%TRACKORDERS Complete cycles of monotone unwrapped phase (rad), rate in rad/s.
% Optional sourceGaps are original phase steps (rad) before window clipping.
% Columns of Y are signals. Coefficients use increasing travel in both directions.
if nargin<5, options=struct(); end
o=resolve(options);
validateattributes(t,{'numeric'},{'real','finite','vector'});
validateattributes(phase,{'numeric'},{'real','finite','vector','numel',numel(t)});
validateattributes(rate,{'numeric'},{'real','finite','vector','numel',numel(t)});
validateattributes(y,{'numeric'},{'real','finite','2d','nonempty'});
t=double(t(:)); phase=double(phase(:)); rate=double(rate(:)); y=double(y);
if numel(t)<2 || any(diff(t)<=0) || size(y,1)~=numel(t)
    error('rnfoundry:em:InvalidHistory','Require increasing times and one signal row per time.');
end
a.Options=o;
a.Cycles=struct([]);
a.Segments=struct([]);
a.Order=(1:o.MaximumOrder).';
step=diff(phase)/(2*pi);
direction=sign(step);
gaps=abs(step);
if nargin>=6 && ~isempty(sourceGaps)
    validateattributes(sourceGaps,{'numeric'},{'real','finite','vector','numel',numel(step)});
    gaps=max(gaps,abs(sourceGaps(:))/(2*pi));
end
% Never bridge an unresolved reversal, a rest or a full missing cycle.
bad=direction.*rate(1:end-1)<0 | direction.*rate(2:end)<0 | gaps>=1;
direction(bad)=0;
a.ExcludedIntervals=find(bad);
moving=abs(rate)>o.MinimumRate;
direction(~moving(1:end-1) & ~moving(2:end))=0;
boundary=find(diff(direction)~=0 | ~moving(2:end-1));
cuts=[1;boundary(:)+1;numel(t)];
for j=1:numel(cuts)-1
    first=cuts(j); last=cuts(j+1);
    d=direction(first);
    if d==0, continue; end
    x=d*(phase(first:last)-phase(first))/(2*pi);
    count=floor(x(end)+64*eps(max(1,x(end))));
    segment=struct('Time',[t(first) t(last)],'Direction',d,'CompleteCycles',count, ...
        'Remainder',max(0,x(end)-count));
    if isempty(a.Segments), a.Segments=segment; else, a.Segments(end+1)=segment; end
    if count==0, continue; end
    bounds=interp1(x,t(first:last),min((0:count)',x(end)));
    lo=1; hi=2;
    for k=1:count
        while lo<numel(x)-1 && x(lo+1)<=k-1, lo=lo+1; end
        while hi<numel(x) && x(hi)<k, hi=hi+1; end
        idx=first-1+(lo:hi);
        c=cycle(t(idx),x(lo:hi),rate(idx),y(idx,:),...
            bounds(k:k+1),d,k-1,o,max(gaps(idx(1):idx(end)-1)));
        c.Segment=numel(a.Segments);
        c.StartPhase=phase(first)+d*2*pi*(k-1);
        c.SourceIndices=[idx(1) idx(end)];
        if isempty(a.Cycles), a.Cycles=c; else, a.Cycles(end+1)=c; end
    end
end
a.Valid=~isempty(a.Cycles) && all([a.Cycles.Valid]) && isempty(a.ExcludedIntervals);
a.Status='ok';
if ~isempty(a.ExcludedIntervals)
    a.Status='unresolved motion';
elseif isempty(a.Cycles)
    a.Status='no complete cycle';
elseif ~a.Valid
    a.Status='insufficient resolution or low speed';
end
end

function c=cycle(t,x,rate,y,b,d,start,o,gap)
c.Time=b(:).';
c.Direction=d;
c.Frequency=1/diff(b);
c.MaxOrder=rnfoundry.em.analysis.orderLimit(gap);
r=abs([interp1(t,rate,b);rate(t>b(1) & t<b(2))]);
c.SpeedVariation=(max(r)-min(r))/(2*pi*c.Frequency);
c.StationarySpeed=c.SpeedVariation<=o.MaxSpeedVariation;
c.LowSpeed=min(r)<=o.MinimumRate;
c.Valid=c.MaxOrder>=o.MaximumOrder && ~c.LowSpeed;
c.Mean=nan(1,size(y,2));
c.Phasor=nan(o.MaximumOrder,size(y,2));
c.THD=nan(1,size(y,2));
if ~c.Valid, return; end
grid=start+(0:o.SamplesPerCycle-1)'/o.SamplesPerCycle;
z=interp1(x,y,grid);
f=fft(z,[],1)/o.SamplesPerCycle;
c.Mean=real(f(1,:));
c.Phasor=sqrt(2)*f(2:o.MaximumOrder+1,:);
if o.MaximumOrder>1
    base=abs(c.Phasor(1,:));
    use=base>64*eps(max(abs(z),[],1));
    c.THD(use)=sqrt(sum(abs(c.Phasor(2:end,use)).^2,1))./base(use);
end
end

function o=resolve(options)
o=struct('MaximumOrder',5,'SamplesPerCycle',128,'MinimumRate',0,'MaxSpeedVariation',.05);
id='rnfoundry:em:InvalidAnalysisOptions';
if ~isstruct(options) || ~isscalar(options) || ~isempty(setdiff(fieldnames(options),fieldnames(o)))
    error(id,'Unknown order tracking option.');
end
keys=fieldnames(options);
for j=1:numel(keys)
    k=keys{j}; v=options.(k);
    if ~isnumeric(v) || ~isscalar(v) || ~isreal(v) || ~isfinite(v) || v<0
        error(id,'Expected finite nonnegative scalar for %s.',k);
    end
    o.(k)=double(v);
end
if o.MaximumOrder<1 || fix(o.MaximumOrder)~=o.MaximumOrder || ...
        o.SamplesPerCycle<=2*o.MaximumOrder || fix(o.SamplesPerCycle)~=o.SamplesPerCycle
    error(id,'Positive integer orders require more than two samples per highest order.');
end
end
