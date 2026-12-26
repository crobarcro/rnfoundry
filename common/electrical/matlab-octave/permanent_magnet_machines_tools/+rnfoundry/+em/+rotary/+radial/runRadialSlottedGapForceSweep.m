function [result,timing] = runRadialSlottedGapForceSweep(machine,options)
%RUNRADIALSLOTTEDGAPFORCESWEEP Stationary, zero-current full-ring forces.
% Default conventional/Remesh rebuilds at each displacement. Opt in to
% tiled/AnnularDisplacement for one conforming mesh (XFEMM #189).
% The field moves towards -x. Raw Fx, Fy and |Fx| are in N, timing in s.
if nargin < 2, options=struct(); end
total=tic;
o=rnfoundry.em.rotary.radial.resolveGapForceSweepOptions(machine,options);
[design,~]=rnfoundry.em.rotary.radial.prepareMagneticSweep(machine);
d=o.Displacements; n=numel(d); force=zeros(n,2);
p=struct('Solver','xfemm.femmsession','Geometry','FullMachineRebuiltPerSample', ...
    'MeshStrategy',o.MeshStrategy,'MotionStrategy',o.MotionStrategy, ...
    'DomainReduction',o.DomainReduction,'SectorCopies',1, ...
    'TranslationAxis','negative global x','ForceIntegral',18,'ForceScaling','full machine', ...
    'PhysicalClearance',machine.g-d,'WarmStartUsed',false(n,1), ...
    'NodeCount',zeros(n,1),'Iterations',zeros(n,1),'ColdRetry',false(n,1));
tiled=strcmp(o.MeshStrategy,'tiled');
if tiled
    [input,drawing,radii,intervals]=annularDrawing(machine,design,o);
    analysis=rnfoundry.em.fea.XFemmSessionAnalysis(input);
    cleanup=onCleanup(@()delete(analysis)); %#ok<NASGU>
    s=analysis.Session;
    if ~ismethod(s,'makeConformingGap') || ~ismethod(s,'setAnnularDisplacement')
        error('rnfoundry:em:AnnularMotionUnavailable','Rebuild the XFEMM session bindings with annular motion support.');
    end
    outer=strcmp(machine.Armature.Position,'internal');
    s.setNativeInstanced(true);
    s.setTemplateOrdering(true);
    s.setNativeWarmStart(o.WarmStart);
    s.makeConformingGap(drawing.AGEBoundNames{1},design.MagFEASimMaterials.AirGap, ...
        o.GapLayers,outer,0,o.QualityLimits);
    p.Geometry='ConformingAnnularStrip';
    p.MovingOuter=outer;
    p.CollarRadii=radii;
    p.TraceIntervals=intervals;
    p.TracePitchDegrees=360/intervals;
    p.GapLayers=o.GapLayers;
    p.Assemblies=zeros(n,1);
    p.WarmStart=o.WarmStart;
    p.QualityLimits=o.QualityLimits;
    p.CollarClearance=zeros(n,1);
    p.MinimumAngleDegrees=zeros(n,1);
    p.MinimumAreaRatio=zeros(n,1);
    p.OrderingBuildCount=zeros(n,1);
end
timing=struct('Setup',toc(total),'Sample',zeros(n,1));
for k=1:n
    step=tic;
    if tiled
        % Absolute poses in the original coordinates. A rejected edit
        % must never be followed by sampling the preceding solution.
        try
            s.setAnnularDisplacement(radii(1),radii(2),-d(k),0,outer,o.WarmStart && k>1);
        catch err
            error('rnfoundry:em:AnnularPlacementFailed', ...
                'Sample %d at %.12g m rejected by XFEMM. %s',k,d(k),err.message);
        end
        [force(k,:),status]=measure(analysis,drawing.Groups);
        info=s.instancedInfo();
        p.CollarClearance(k)=info.minimumClearanceMetres;
        p.MinimumAngleDegrees(k)=info.minimumAngleDegrees;
        p.MinimumAreaRatio(k)=info.minimumAreaRatio;
        p.OrderingBuildCount(k)=info.nativeOrderingBuildCount;
        p.Assemblies(k)=status.assemblies;
    else
        [force(k,:),status]=remesh(design,d(k));
    end
    p.NodeCount(k)=status.nodeCount;
    p.WarmStartUsed(k)=status.warmStartUsed;
    if isfield(status,'iterations'), p.Iterations(k)=status.iterations; end
    if isfield(status,'coldRetry'), p.ColdRetry(k)=status.coldRetry; end
    timing.Sample(k)=toc(step);
end
result=rnfoundry.em.fea.RadialGapForceSweepResult(d,abs(force(:,1)),p,force);
timing.Total=toc(total);
end

function [force,status]=remesh(design,d)
problem=slottedfemmprob_radial(design,'DrawingType','Full');
% The original air label at one pole pitch can cross the moving
% outer magnet face. Its half translation keeps at least (g-d)/2
% clearance from both circular faces by the triangle inequality.
xy=vertcat(problem.BlockLabels.Coords);
gap=find(abs(hypot(xy(:,1),xy(:,2))-design.Rgm)<64*eps(max(1,design.Rgm)));
if ~isscalar(gap)
    error('rnfoundry:em:GapLabel','Expected one mid-gap air label.');
end
problem.BlockLabels(gap).Coords(1)=problem.BlockLabels(gap).Coords(1)-d/2;
problem=translategroups_mfemm(problem, ...
    [problem.Groups.Magnet,problem.Groups.RotorBackIron],-d,0);
problem=rnfoundry.em.rotary.radial.fullMachineHoles(problem);
analysis=rnfoundry.em.fea.XFemmSessionAnalysis(problem);
cleanup=onCleanup(@()delete(analysis)); %#ok<NASGU>
[force,status]=measure(analysis,problem.Groups);
end

function [force,status]=measure(analysis,groups)
status=analysis.solve();
s=analysis.Session;
s.clearblock();
s.groupselectblock([groups.Magnet,groups.RotorBackIron]);
force=[s.blockintegral(18),s.blockintegral(19)];
end

function [input,drawing,radii,intervals]=annularDrawing(machine,d,o)
sweep=rnfoundry.em.rotary.radial.resolveMagneticSweepOptions(machine, ...
    struct('MeshStrategy','tiled','DomainReduction','FullMachine'));
[input,drawing]=rnfoundry.em.rotary.radial.buildMagneticSweepMesh(machine,d,sweep);
% Matching counts on both sides are required for the conforming strip.
multiple=lcm(d.Poles/2,d.Qs);
intervals=multiple*ceil(max(100*d.Poles/2,360/o.TracePitchDegrees)/multiple);
pitch=360/intervals;
radii=d.Rgm+[-1 1]*.499*d.g;
for k=1:numel(input.tiles)
    tile=input.tiles{k};
    g=tile.geometry;
    for j=1:numel(g.arcs)
        a=g.arcs{j};
        node=g.nodes{a.n0+1};
        if isfield(a,'boundary') && strcmp(a.boundary,tile.airGapBoundary)
            a.maxSegDegrees=a.arcLength/(intervals/tile.repeat.count);
        elseif abs(hypot(node.x,node.y)-d.Rgm)<=d.g
            a.maxSegDegrees=min(a.maxSegDegrees,pitch);
        end
        g.arcs{j}=a;
    end
    input.tiles{k}.geometry=g;
end
end
