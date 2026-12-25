function [input, drawing] = buildMagneticSweepMesh(machine, d, o)
%BUILDMAGNETICSWEEPMESH Draw one conventional model or two XFEMM prototypes.
%   INPUT is the session input. DRAWING retains physical observation points
%   and scaling independently of whether XFEMM repeats a mesh.
% This entry point also accepts previously resolved option structs.
o = rnfoundry.em.rotary.radial.resolveSweepStrategies(o,'magnetic');
args = {'NWindingLayers',d.CoilLayers,'SplitSlot',d.CoilLayers==2 && d.yd==1, ...
    'CoilCurrent',o.PhaseCurrents,'MagnetRegionMeshSize',o.MagnetRegionMeshSize, ...
    'BackIronRegionMeshSize',o.BackIronRegionMeshSize,'AirGapMeshSize',o.AirGapMeshSize, ...
    'StatorOuterRegionsMeshSize',o.OuterRegionsMeshSize, ...
    'RotorOuterRegionsMeshSize',o.OuterRegionsMeshSize, ...
    'YokeRegionMeshSize',o.YokeRegionMeshSize,'CoilRegionMeshSize',o.CoilRegionMeshSize, ...
    'ShoeGapRegionMeshSize',o.ShoeGapRegionMeshSize};
if strcmp(o.MeshStrategy,'conventional')
    if strcmp(o.DomainReduction,'Auto')
        % Preserve the established basic-winding drawing for existing callers.
        pairs = max(1,ceil(d.pb/2));
    else
        sector = rnfoundry.em.rotary.radial.resolveMagneticSweepDomain(machine,o.DomainReduction);
        pairs = sector.PolePairs;
    end
    [input,field,armature] = slottedfemmprob_radial(d,args{:}, ...
        'NPolePairs',pairs,'DrawingType','SlidingMesh');
    if field.NDrawnPoles == d.Poles
        input = rnfoundry.em.rotary.radial.fullMachineHoles(input,d.Rgm);
    end
    drawing = struct('Groups',input.Groups,'Circuits',input.Circuits, ...
        'AGEBoundNames',{input.AGEBoundNames},'NDrawnPoles',field.NDrawnPoles, ...
        'NDrawnSlots',armature.NDrawnSlots,'CoilLabelLocations',armature.CoilLabelLocations);
    return
end

[sector,overrides,turns] = rnfoundry.em.rotary.radial.resolveTiledSector(machine,o.DomainReduction);
if isempty(which('tiledmodel_mfemm')) || isempty(which('jsonencode'))
    error('rnfoundry:em:TiledMeshUnavailable', ...
        'Tiled sweeps require XFEMM tiledmodel_mfemm and JSON encoding.');
end
base = newproblem_mfemm('planar','Depth',d.ls,'MinAngle',15);
[base,~,seam] = addboundaryprop_mfemm(base,'Tile seam',4);
[base,~,gap] = addboundaryprop_mfemm(base,'Radial Sliding Air Gap',6);
[p,~,a] = slottedfemmprob_radial(d,args{:},'DrawingType','TilePrototypes','FemmProblem',base);

% Make both AGE chains cover the same integer number of intervals. Round
% the conventional 100 intervals per pole pair up to a common multiple.
multiple = lcm(sector.PolePairs,sector.Slots);
intervals = multiple*ceil(100*sector.PolePairs/multiple);
inner = d.Rgm-d.g/6;
outer = d.Rgm+d.g/6;
if strcmp(d.ArmatureType,'external')
    fieldR = [d.Rmo inner]; armatureR = [d.Rai outer];
    innerTile = 'field'; outerTile = 'armature';
else
    fieldR = [d.Rmi outer]; armatureR = [d.Rao inner];
    innerTile = 'armature'; outerTile = 'field';
end
air = p.Field.Materials(1).Name;
field = completeTile(p.Field,'field',sector.PolePairs,fieldR);
armature = completeTile(p.Armature,'armature',sector.Slots,armatureR);
coupling = struct('inner',innerTile,'outer',outerTile,'boundary',gap, ...
    'center',[0 0],'innerRadius',inner,'outerRadius',outer);
% jsonencode emits a number for a scalar. XFEMM requires an array even
% when there is only one instance of the slot in the periodic sector.
if sector.Slots == 1
    for k=1:numel(overrides)
        overrides{k}.turnScale = {overrides{k}.turnScale};
    end
end
input = tiledmodel_mfemm({field,armature},{coupling},overrides);
% The prototype's own polarity must match the sign convention of turnScale.
labels = input.tiles{2}.geometry.labels;
coils = labels(cellfun(@(b) isfield(b,'circuit'),labels));
for k=1:numel(turns)
    if ~strcmp(coils{k}.name,overrides{k}.label) || coils{k}.turns ~= turns(k) || ...
            ~strcmp(coils{k}.circuit,overrides{k}.circuit{1})
        error('rnfoundry:em:InvalidTileLabel','Inconsistent coil label for layer %d.',k);
    end
end
% Use the original slot frame and exactly the same angles and reflection
% as curvedstatorhalf2dfemmproblem. Rotating the first label a second time
% changes duplicate positions seen by unique() in the flux-linkage fit.
xy = a.LocalCoilLabelLocations;
pitch = d.thetap / (d.Qs/d.Poles);
centres = linspace(0,(sector.Slots-1)*pitch,sector.Slots) + pitch/2;
locations = zeros(sector.Slots*d.CoilLayers,2);
for j=0:sector.Slots-1
    angle = centres(j+1);
    rows = j*d.CoilLayers+(1:d.CoilLayers);
    locations(rows,:) = xy*[cos(angle) sin(angle); sin(angle) -cos(angle)];
end
drawing = struct('Groups',p.Field.Groups,'Circuits',p.Armature.Circuits, ...
    'AGEBoundNames',{{gap}},'NDrawnPoles',2*sector.PolePairs, ...
    'NDrawnSlots',sector.Slots,'CoilLabelLocations',locations);

    function spec = completeTile(problem,name,count,radii)
        step = sector.Angle/count;
        [x,y] = pol2cart([0;step],radii(2));
        [problem,~,ids] = addnodes_mfemm(problem,x,y);
        problem = addarcsegments_mfemm(problem,ids(1),ids(2),rad2deg(step), ...
            'BoundaryMarker',gap,'MaxSegDegrees',rad2deg(step)/(intervals/count));
        [x,y] = pol2cart(step/2,mean(radii));
        problem = addblocklabel_mfemm(problem,x,y,'BlockType',air,'MaxArea',o.AirGapMeshSize);
        problem = joinSeams(problem,step,seam);
        spec = struct('problem',problem,'name',name,'count',count, ...
            'closure',sector.Closure,'seamBoundary',seam,'airGapBoundary',gap);
    end
end

function p = joinSeams(p,pitch,seam)
% Tangle pairs exactly two segments. Retain intermediate radial vertices
% so the mesher splits both edges at the same material interfaces.
xy = reshape([p.Nodes.Coords],2,[]).';
ends = [[p.Segments.n0].' [p.Segments.n1].']+1;
remove = false(size(ends,1),1);
edge = zeros(2,2);
row = 0;
for angle = [0 pitch]
    row = row+1;
    along = xy*[cos(angle);sin(angle)];
    onRay = abs(xy*[-sin(angle);cos(angle)]) < 1e-10 & along > 0;
    remove = remove | all(onRay(ends),2);
    ids = find(onRay);
    if numel(ids) < 2
        error('rnfoundry:em:MissingTileSeam','Missing radial edge at %g radians.',angle);
    end
    [~,order] = sort(along(ids));
    edge(row,:) = reshape(ids(order([1 end])),1,2)-1;
end
p.Segments(remove) = [];
p = addsegments_mfemm(p,edge(:,1),edge(:,2),'BoundaryMarker',seam);
end
