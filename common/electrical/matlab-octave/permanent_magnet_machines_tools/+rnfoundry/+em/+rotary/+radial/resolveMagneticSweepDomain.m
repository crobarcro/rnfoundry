function sector = resolveMagneticSweepDomain(machine,request)
%RESOLVEMAGNETICSWEEPDOMAIN Select a whole-pair domain using signed winding symmetry.
%   Auto permits a closed ring when no proper periodic sector exists.
%   PeriodicSector requires at least two copies. FullMachine disables reduction.
if nargin < 2, request = 'Auto'; end
if ~ischar(request) || ~isrow(request)
    error('rnfoundry:em:InvalidSweepOptions','DomainReduction must be a character vector.');
end
w = machine.Armature.Winding;
pairs = double(w.PoleCount)/2;
slots = double(w.SlotCount);
if pairs ~= fix(pairs)
    error('rnfoundry:em:InvalidSweepOptions','A magnetic domain requires whole pole pairs.');
end
copies = 1;
switch lower(request)
    case {'auto','periodicsector'}
        % A pole pair preserves magnet polarity. The signed circuit
        % assignment must also repeat in every layer, including the last.
        phases = w.Layout.Phases;
        common = gcd(pairs,slots);
        for candidate = common:-1:2
            if mod(common,candidate) ~= 0, continue; end
            n = slots/candidate;
            if isequaln(phases,repmat(phases(1:n,:),candidate,1))
                copies = candidate;
                break
            end
        end
        if copies == 1 && strcmpi(request,'PeriodicSector')
            error('rnfoundry:em:NoPeriodicSector', ...
                'The signed winding and pole pairs have no smaller periodic sector.');
        end
    case 'fullmachine'
        % Keep every pole and slot even when a smaller sector exists.
    otherwise
        error('rnfoundry:em:InvalidSweepOptions','Unsupported magnetic domain reduction.');
end
closure = 'periodic';
if copies == 1, closure = 'closed'; end
sector = struct('PolePairs',pairs/copies,'Slots',slots/copies,'Copies',copies, ...
    'Angle',2*pi/copies,'Closure',closure);
end
