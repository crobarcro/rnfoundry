function [result, timing] = runRadialSlottedMagneticSweep(machine, options)
%RUNRADIALSLOTTEDMAGNETICSWEEP Zero-current XFEMM magnetic sweep.
%   RESULT = ... (MACHINE, OPTIONS) accepts a canonical SlottedPMMachine.
%   OPTIONS contains high-level sampling/current choices and optional named
%   mesh sizes. MeshStrategy is 'conventional' (default, alias 'sliding')
%   or 'tiled'. Both use MotionStrategy 'SlidingMesh'. DomainReduction is
%   'Auto' (default), 'FullMachine' or 'PeriodicSector'. See TILED_MAGNETIC_SWEEP.md.
%   TIMING gives setup and per-position wall times in s.
%   The first solve includes any deferred mesh generation.

start = tic;
if nargin < 2, options = struct(); end
[design,options]=rnfoundry.em.rotary.radial.prepareMagneticSweep(machine,options);
positions = linspace(0,1,options.NPositions);
angles = machine.thetap .* positions;
[input,problem] = rnfoundry.em.rotary.radial.buildMagneticSweepMesh(machine,design,options);
npolePairs = problem.NDrawnPoles/2;
analysis = rnfoundry.em.fea.XFemmSessionAnalysis(input);
cleanup = onCleanup(@() delete(analysis)); %#ok<NASGU>
session = analysis.Session;
tiled = strcmp(options.MeshStrategy,'tiled');
if tiled
    if ~ismethod(session,'setNativeVolumeBatching') || ~ismethod(session,'setNativeStiffnessCache')
        error('rnfoundry:em:TiledMeshUnavailable', ...
            'Update the XFEMM session bindings for native tiled assembly.');
    end
    session.setNativeInstanced(true);
    session.setTemplateOrdering(true);
    session.setNativeWarmStart(true);
    session.setNativeStiffnessCache(true);
    session.setNativeVolumeBatching(true);
end
positioner = rnfoundry.em.rotary.radial.SlidingMeshPositioner( ...
    machine.Armature.Position,problem.AGEBoundNames);

core=[];
n = numel(positions); torque = zeros(n,1); toothB = zeros(n,1);
directFlux = []; airGapMagnitude = zeros(n,100);
slotAPosition = []; slotAIntegral = []; slotBPosition = []; slotBIntegral = [];
coilArea = NaN; ironArea = NaN; radialForce = NaN;
gapTheta = linspace(0,2 .* design.thetap,100);
[toothX,toothY] = toothSamplePoints(design,100);
timing = struct('Setup',toc(start),'Solve',zeros(n,1),'Postprocess',zeros(n,1));
warm = false(n,1);
for posind = 1:n
    step = tic;
    % Apply at the first position too: this makes the positioner the single
    % authority for AGE state and preserves the legacy zero-angle first solve.
    positioner.apply(session,angles(posind));
    for circuitInd=1:numel(problem.Circuits)
        session.setCircuit(problem.Circuits(circuitInd).Name, ...
            'current',options.PhaseCurrents(circuitInd));
    end
    status = analysis.solve();
    timing.Solve(posind) = toc(step);
    step = tic;
    if tiled
        if ~status.nativeInstanced
            error('rnfoundry:em:TiledSolveFailed','XFEMM did not use the instanced mesh.');
        end
        warm(posind) = status.warmStartUsed;
    end
    session.smoothon();

    if posind == 1
        session.clearblock();
        session.groupselectblock([problem.Groups.Magnet,problem.Groups.RotorBackIron]);
        poleAngle = problem.NDrawnPoles .* design.thetap ./ 2;
        gvector = [cos(poleAngle),sin(poleAngle)];
        radialForce = dot([session.blockintegral(18),session.blockintegral(19)] ...
            ./ problem.NDrawnPoles,gvector);
        session.clearblock();
        session.groupselectblock(problem.Groups.ArmatureBackIron);
        ironArea = (session.blockintegral(5) ./ problem.NDrawnSlots) .* design.Qs;
        labels = problem.CoilLabelLocations;
        measuredAreas=zeros(design.CoilLayers,1);
        for layer=1:design.CoilLayers
            measuredAreas(layer)=session.blockintegral(5,labels(layer,1),labels(layer,2));
        end
        coilArea=measuredAreas(1);
    end

    if options.CollectCoreField
        if posind==1
            group=problem.Groups.ArmatureBackIron;
            xy=session.getgroupcentroids(group);
            volume=session.getgroupareas(group)*machine.ls;
            core=struct('Position',positions(:),'Centroids',xy,'dV',volume(:), ...
                'AngularStep',angles(2)-angles(1),'ModelledPoles',problem.NDrawnPoles, ...
                'Bx',zeros(size(xy,1),n),'By',zeros(size(xy,1),n), ...
                'ComponentOrder','legacy Bx = global y, By = global x');
        end
        points=session.getpointvalues(xy(:,1),xy(:,2));
        core.Bx(:,posind)=points(3,:).';
        core.By(:,posind)=points(2,:).';
    end
    toothB(posind) = max(vectorMagnitude(session.getb(toothX,toothY)));
    % XFEMM reports radial and tangential B on the unmeshed AGE in degrees.
    % Some XFEMM builds print every query angle from inside the MEX file.
    evalc('gapB = session.getgapb(problem.AGEBoundNames{1},rad2deg(gapTheta));');
    airGapMagnitude(posind,:) = hypot(gapB(:,1),gapB(:,2)).';

    flux = circuitFlux(problem,session,design,npolePairs);
    if isempty(directFlux), directFlux = zeros(n,numel(flux)); end
    directFlux(posind,:) = flux;
    session.clearblock();
    session.groupselectblock([problem.Groups.Magnet,problem.Groups.RotorBackIron]);
    torque(posind) = design.Poles(1) .* session.blockintegral(22) ./ (2 .* npolePairs);

    extractDesign = design; extractDesign.StatorDrawingInfo = problem;
    [apos,aint] = slotintAdata_RADIAL_SLOTTED(extractDesign,angles(posind),session);
    [bpos,bint] = slotBData(extractDesign,angles(posind),session);
    if isempty(slotAPosition)
        slotAPosition=zeros(n,numel(apos));
        slotAIntegral=zeros(n,size(aint,1),size(aint,2),size(aint,3));
        slotBPosition=zeros(n,numel(bpos));
        slotBIntegral=zeros(n,size(bint,1),size(bint,2),size(bint,3));
    end
    slotAPosition(posind,:)=apos(:).';
    slotAIntegral(posind,:,:,:)=reshape(aint,[1,size(aint,1),size(aint,2),size(aint,3)]);
    slotBPosition(posind,:)=bpos(:).';
    slotBIntegral(posind,:,:,:)=reshape(bint,[1,size(bint,1),size(bint,2),size(bint,3)]);
    timing.Postprocess(posind) = toc(step);
end

domain = 'PeriodicSector';
if problem.NDrawnPoles == design.Poles, domain = 'FullMachine'; end
s = struct('CoreField',core,'Positions',positions(:),'CoggingTorque',torque, ...
    'DirectFluxLinkage',directFlux,'ToothFluxDensity',toothB, ...
    'SlotVectorPotential',struct('Position',slotAPosition,'Integral',slotAIntegral, ...
        'MeasuredLayerAreas',measuredAreas), ...
    'SlotFlux',struct('Position',slotBPosition,'Integral',slotBIntegral), ...
    'AirGapField',struct('Theta',gapTheta,'Magnitude',airGapMagnitude), ...
    'CoilArea',coilArea,'ArmatureIronArea',ironArea, ...
    'PerPoleRadialForce',radialForce, ...
    'Provenance',struct('Solver','xfemm.femmsession','Rotation',options.MotionStrategy, ...
        'MotionStrategy',options.MotionStrategy,'DomainReduction',domain, ...
        'RequestedDomainReduction',options.DomainReduction, ...
        'MeshStrategy',options.MeshStrategy,'NSlots',problem.NDrawnSlots, ...
        'SectorCopies',design.Qs/problem.NDrawnSlots,'WarmStartUsed',warm, ...
        'NodeCount',status.nodeCount,'ElementCount',status.elementCount, ...
        'NPolePairs',npolePairs,'AGEBoundaryNames',{problem.AGEBoundNames}, ...
        'DrawCoilInsulation',false,'NPositions',n,'PhaseCurrents',options.PhaseCurrents));
s.Provenance.Sampling=rnfoundry.em.analysis.sweepSampling(machine,positions);
if tiled
    info = session.instancedInfo();
    s.Provenance.NativeSolver = status.nativeSolver;
    s.Provenance.InstanceCount = info.instanceCount;
    s.Provenance.OrderingBuildCount = info.nativeOrderingBuildCount;
    s.Provenance.MaterializationCount = info.materializationCount;
end
result = rnfoundry.em.fea.MagneticSweepResult(s);
timing.Total = toc(start);
end

function [x,y] = toothSamplePoints(design,n)
if strcmpi(design.ArmatureType,'external')
    radii=linspace(design.Rai,design.Ryo,n);
else
    radii=linspace(design.Ryi,design.Rao,n);
end
[x,y]=pol2cart(repmat(design.thetas,1,n),radii);
end

function value = vectorMagnitude(b)
value=sqrt(sum(b.^2,1));
end

function flux = circuitFlux(problem,session,design,npolePairs)
if isempty(problem.Circuits), flux=NaN; return; end
flux=zeros(1,numel(problem.Circuits));
for k=1:numel(problem.Circuits)
    props=session.getcircuitprops(problem.Circuits(k).Name);
    flux(k)=props(3);
end
flux=flux ./ double(design.qc .* npolePairs .* 2);
end

function [slotPos,slotIntB] = slotBData(design,theta,session)
labels=design.StatorDrawingInfo.CoilLabelLocations;
if design.CoilLayers == 1
    x=labels(:,1); y=labels(:,2); slotIntB=zeros(size(labels,1),2);
    for k=1:numel(y)
        session.clearblock(); session.selectblock(x(k),y(k));
        slotIntB(k,:)=[session.blockintegral(8),session.blockintegral(9)];
    end
else
    x=[labels(1:2:end,1),labels(2:2:end,1)];
    y=[labels(1:2:end,2),labels(2:2:end,2)]; slotIntB=zeros(size(y,1),4);
    for k=1:size(y,1)
        session.clearblock(); session.selectblock(x(k,1),y(k,1));
        slotIntB(k,1:2)=[session.blockintegral(8),session.blockintegral(9)];
        session.clearblock(); session.selectblock(x(k,2),y(k,2));
        slotIntB(k,3:4)=[session.blockintegral(8),session.blockintegral(9)];
    end
end
[thetaSlot,~]=cart2pol(x(:,1),y(:,1));
slotPos=(-thetaSlot./design.thetap)+design.FirstSlotCenter+theta./design.thetap;
end
