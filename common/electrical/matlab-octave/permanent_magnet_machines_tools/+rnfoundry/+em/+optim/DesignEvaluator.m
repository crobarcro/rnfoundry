classdef DesignEvaluator
    %DESIGNEVALUATOR Unscreened radial-slotted evaluation. See DESIGN_EVALUATION.md.
    % evaluate(space,chromosome) prepares once for the whole duty profile.
    % evaluatePrepared(p) bypasses construction and FEA for an existing model.
    properties (SetAccess=private)
        Points
        Options
    end
    methods
        function obj=DesignEvaluator(points,options)
            if nargin<2, options=struct(); end
            defaults=struct('BuildData',struct(),'Preparation',struct(), ...
                'KeepRaw',false,'KeepHistories',false,'MaxEnergyResidual',Inf);
            if ~isstruct(options) || ~isscalar(options) || ...
                    ~isempty(setdiff(fieldnames(options),fieldnames(defaults)))
                error('rnfoundry:em:InvalidEvaluationOptions','Unknown evaluator option.');
            end
            keys=fieldnames(options);
            for k=1:numel(keys), defaults.(keys{k})=options.(keys{k}); end
            validateattributes(defaults.KeepRaw,{'logical'},{'scalar'});
            validateattributes(defaults.KeepHistories,{'logical'},{'scalar'});
            validateattributes(defaults.MaxEnergyResidual,{'numeric'},{'scalar','real','nonnegative','nonnan'});
            if ~isstruct(defaults.Preparation) || ~isscalar(defaults.Preparation) || ...
                    ~isstruct(defaults.BuildData) || ~isscalar(defaults.BuildData)
                error('rnfoundry:em:InvalidEvaluationOptions','Expected scalar Preparation and BuildData.');
            end
            if ~isfield(defaults.Preparation,'IncludeLosses'), defaults.Preparation.IncludeLosses=true; end
            validateattributes(defaults.Preparation.IncludeLosses,{'logical'},{'scalar'});
            obj.Options=defaults;
            obj.Points=points;
        end

        function e=evaluate(obj,space,chrom)
            e=initial(obj);
            e.Chromosome=chrom;
            try
                e.Stage='construction';
                e.DesignOptions=space.Options;
                e.SimOptions=space.SimOptions;
                e.Decoded=space.decode(chrom);
                [e.Candidate,e.Repair]=space.repair(e.Decoded);
                m=space.build(e.Candidate,obj.Options.BuildData);
                e.Machine=m;
                e.Stage='validation';
                pre=obj.Options.Preparation;
                e.Points=rnfoundry.em.optim.resolveOperatingPoints(m,obj.Points,e.Candidate,pre.IncludeLosses);
                rnfoundry.em.optim.validateEvaluationMachine(m,pre);
                e.Stage='preparation';
                [p,raw]=rnfoundry.em.rotary.radial.prepare(m,pre);
                e.Provenance.Magnetic=raw.Magnetic.Provenance;
                e.Provenance.Inductance=raw.Inductance.Provenance;
                if ~isempty(raw.GapForce), e.Provenance.GapForce=raw.GapForce.Provenance; end
                if obj.Options.KeepRaw, e.Raw=raw; end
            catch err
                e=failed(e,err);
                return
            end
            e=operate(e,p);
        end

        function e=evaluatePrepared(obj,p)
            e=initial(obj);
            try
                e.Stage='validation';
                if ~isa(p,'rnfoundry.em.PreparedMachineModel') || ~isscalar(p) || ...
                        ~isa(p.Machine,'rnfoundry.em.rotary.radial.SlottedPMMachine') || isempty(p.Circuit)
                    error('rnfoundry:em:IncompletePreparation','Supply a prepared radial-slotted circuit.');
                end
                e.Provenance.Source='prepared';
                e.Machine=p.Machine;
                e.Points=rnfoundry.em.optim.resolveOperatingPoints(p.Machine,obj.Points,[],~isempty(p.Losses));
            catch err
                e=failed(e,err);
                return
            end
            e=operate(e,p);
        end
    end
end

function e=initial(obj)
e=struct('Valid',false,'Stage','','Failure',[],'Options',obj.Options, ...
    'Provenance',struct('Source','candidate'),'Raw',[],'Runs',struct([]),'PointIndex',0);
end

function e=operate(e,p)
try
    e.Prepared=p;
    e.MassProperties=p.MassProperties;
    e.Diagnostics=p.Diagnostics;
    e.Intrinsic=[];
    if ~isempty(p.Magnetic.RawCogging), e.Intrinsic=rnfoundry.em.analysis.intrinsic(p); end
    e.Copies=e.Points(1).Copies;
    e.Stage='validation';
    % Resolve all circuit-dependent quantities before starting the first ODE.
    for k=1:numel(e.Points)
        e.PointIndex=k;
        problems{k}=rnfoundry.em.rotary.radial.RadialSlottedSimulation(p,e.Points(k).Scenario); %#ok<AGROW>
    end
    for k=1:numel(e.Points)
        e.PointIndex=k;
        e.Stage='simulation';
        q=e.Points(k);
        problem=problems{k};
        e.Runs(k).Resolved=problem.Scenario;
        r=problem.run();
        e.Runs(k).Events=r.Events;
        e.Runs(k).ReachedEnd=r.ReachedEnd;
        e.Runs(k).FinalState=r.FinalState;
        e.Runs(k).History=[];
        if e.Options.KeepHistories, e.Runs(k).History=r; end
        if ~r.ReachedEnd || r.Time(1)>q.Analysis.TimeWindow(1) || r.Time(end)<q.Analysis.TimeWindow(2)
            error('rnfoundry:em:IncompleteEvaluation','The simulation stopped early or missed the requested window.');
        end
        e.Stage='reporting';
        a=rnfoundry.em.analysis.summarise(p,q.Scenario,r,q.Analysis);
        e.Runs(k).Summary=a;
        residual=cell2mat(struct2cell(a.Residual));
        if any(~isfinite(residual)) || ~isfinite(a.Terminal.ActivePower)
            error('rnfoundry:em:InvalidEvaluation','Nonfinite energy or power.');
        end
        if any(abs(residual)>e.Options.MaxEnergyResidual)
            error('rnfoundry:em:EnergyResidual','Energy residual exceeded the configured joule limit.');
        end
    end
    e.Duty=aggregate(e.Points,e.Runs);
    e.Valid=true;
    e.Stage='complete';
    e.PointIndex=0;
catch err
    e=failed(e,err);
end
end

function duty=aggregate(points,runs)
% A boundary is available only if measured at every point.
names=fieldnames(runs(1).Summary.MeanPower);
for k=2:numel(runs)
    names=intersect(names,fieldnames(runs(k).Summary.MeanPower));
end
duty.Shares=[points.Share];
for k=1:numel(names)
    name=names{k};
    values=arrayfun(@(r)r.Summary.MeanPower.(name),runs);
    duty.MeanPower.(name)=sum(duty.Shares.*values);
end
end

function e=failed(e,err)
kind=e.Stage;
switch err.identifier
    case {'rnfoundry:em:XFemmUnavailable','rnfoundry:em:TiledMeshUnavailable', ...
            'rnfoundry:em:MissingConstrainedFit','rnfoundry:em:WindingLayoutUnavailable', ...
            'MATLAB:UndefinedFunction','Octave:undefined-function'}
        kind='dependency';
    case 'rnfoundry:em:IncompleteEvaluation'
        kind='incomplete';
    case {'rnfoundry:em:InvalidSweepOptions','rnfoundry:em:InvalidPreparationOptions', ...
            'rnfoundry:em:InvalidGapForceSweepOptions'}
        kind='validation';
end
e.Failure=struct('Kind',kind,'Identifier',err.identifier,'Message',err.message,'Stack',err.stack);
end
