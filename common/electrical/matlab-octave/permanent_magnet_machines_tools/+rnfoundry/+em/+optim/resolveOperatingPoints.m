function points=resolveOperatingPoints(machine,requests,candidate,hasLosses)
%RESOLVEOPERATINGPOINTS Resolve every load and analysis window before solving.
id='rnfoundry:em:InvalidOperatingPoint';
if ~isstruct(requests) || isempty(requests) || ~isvector(requests) || ...
        ~all(isfield(requests,{'Scenario','LoadSource'})) || ...
        ~isempty(setdiff(fieldnames(requests),{'Scenario','LoadSource','Analysis','Weight'}))
    error(id,'Supply a vector of operating points with Scenario and LoadSource.');
end
for k=1:numel(requests)
    q=requests(k);
    s=q.Scenario;
    if ~isstruct(s) || ~isscalar(s) || ~ischar(q.LoadSource) || ~isrow(q.LoadSource)
        error(id,'Expected a scalar Scenario and a load source name.');
    end
    source=lower(q.LoadSource);
    switch source
        case 'candidate'
            if isempty(candidate) || supplied(s,{'RlVRp','LoadResistance','TerminalVoltage','Rectifier'})
                error(id,'Candidate loading requires a candidate and no competing load.');
            end
            v=candidate.Variables;
            if isfield(v,'RlVRp')
                s.RlVRp=v.RlVRp;
            elseif isfield(v,'LoadResistance')
                s.LoadResistance=v.LoadResistance;
            end
            if ~supplied(s,{'RlVRp','LoadResistance'})
                error(id,'Missing candidate resistance or ratio.');
            end
        case {'scenario','open'}
            % The resolved open-circuit flag below distinguishes these.
        otherwise
            error(id,'LoadSource must be candidate, scenario or open.');
    end
    if ~isfield(s,'IncludeLosses'), s.IncludeLosses=hasLosses; end
    o=rnfoundry.em.rotary.radial.resolveSimulationInputs(machine,s,hasLosses);
    if o.OpenCircuit~=strcmp(source,'open')
        error(id,'Only LoadSource=open permits an omitted circuit.');
    end
    if k>1 && o.Copies~=points(1).Copies
        error(id,'Use the same number of machines across the duty profile.');
    end
    a=struct();
    if isfield(q,'Analysis') && ~isempty(q.Analysis), a=q.Analysis; end
    if ~isstruct(a) || ~isscalar(a), error(id,'Analysis must be a scalar struct.'); end
    window=o.Time([1 end]).';
    if isfield(a,'TimeWindow')
        window=a.TimeWindow;
        if ~isnumeric(window) || ~isreal(window) || numel(window)~=2 || ...
                any(~isfinite(window)) || window(1)<o.Time(1) || window(2)>o.Time(end) || window(1)>=window(2)
            error('rnfoundry:em:InvalidTimeWindow','Select a nonempty window within the requested times.');
        end
        a=rmfield(a,'TimeWindow');
    end
    a=rnfoundry.em.analysis.resolveOrderOptions(a);
    a.TimeWindow=double(window(:).');
    weight=diff(a.TimeWindow);
    if isfield(q,'Weight')
        weight=q.Weight;
        validateattributes(weight,{'numeric'},{'real','scalar','positive','finite'});
    end
    points(k)=struct('Scenario',s,'LoadSource',source,'Analysis',a, ...
        'Weight',double(weight),'Copies',o.Copies); %#ok<AGROW>
end
weights=[points.Weight];
if ~isfinite(sum(weights)), error(id,'Duty weights exceed the numeric range.'); end
for k=1:numel(points), points(k).Share=weights(k)/sum(weights); end
end

function yes=supplied(s,keys)
yes=false;
for k=1:numel(keys)
    if isfield(s,keys{k}) && ~isempty(s.(keys{k})), yes=true; return; end
end
end
