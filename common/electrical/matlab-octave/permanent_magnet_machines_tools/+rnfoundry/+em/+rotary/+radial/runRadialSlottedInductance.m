function raw=runRadialSlottedInductance(machine,mesh)
%RUNRADIALSLOTTEDINDUCTANCE Characterise the two legacy d/q positions.
% MESH accepts the magnetic sweep region size settings and AirGapMaterial.
if nargin<2, mesh=struct(); end
if ~isstruct(mesh) || ~isscalar(mesh) || any(isfield(mesh, ...
        {'CoggingIntervalsPerCycle','PhaseCurrents','MeshStrategy','MotionStrategy','DomainReduction','NPositions','CollectCoreField'}))
    error('rnfoundry:em:InvalidInductanceOptions','Only region settings are supported.');
end
[d,o]=rnfoundry.em.rotary.radial.prepareMagneticSweep(machine,mesh);
[pairs,copies,count]=rnfoundry.em.rotary.radial.inductanceDomain(d);
areas=rnfoundry.em.rotary.radial.coilRegionAreas(machine);
current=inductancesimcurrent(areas(1),d.CoilTurns);
positions=d.yd/(2*d.qsp)+[-.5 -.25];
% As in slottedLfemmprob_radial, remove the magnets for this calculation.
d.MagFEASimMaterials.Magnet='Air';
obs=zeros(2,3);
for k=1:2
    obs(k,:)=measure(d,o,pairs,current,positions(k));
end
settings=rmfield(o,{'PhaseCurrents','MeshStrategy','MotionStrategy','DomainReduction','NPositions','CollectCoreField'});
p=struct('Solver','xfemm.femmsession','MeshStrategy','conventional', ...
    'MotionStrategy','Remesh','NPolePairs',pairs,'SectorCopies',copies, ...
    'CoilsPerModelledPhase',count,'ExcitationArea',areas(1), ...
    'TurnsPerCoil',d.CoilTurns,'RegionSettings',settings,'MagnetMaterial','Air');
raw=rnfoundry.em.fea.RadialSlottedInductanceResult(current,obs(1,:),obs(2,:),p);
end

function obs=measure(d,o,pairs,current,position)
p=slottedfemmprob_radial(d,'FractionalPolePosition',position,'NPolePairs',pairs, ...
    'NWindingLayers',d.CoilLayers,'CoilCurrent',[current zeros(1,d.Phases-1)], ...
    'MagnetRegionMeshSize',o.MagnetRegionMeshSize, ...
    'BackIronRegionMeshSize',o.BackIronRegionMeshSize, ...
    'RotorOuterRegionsMeshSize',o.OuterRegionsMeshSize, ...
    'StatorOuterRegionsMeshSize',o.OuterRegionsMeshSize, ...
    'AirGapMeshSize',o.AirGapMeshSize,'ShoeGapRegionMeshSize',o.ShoeGapRegionMeshSize, ...
    'YokeRegionMeshSize',o.YokeRegionMeshSize,'CoilRegionMeshSize',o.CoilRegionMeshSize);
% A closed stationary drawing has a meshed air gap and an empty bore.
% The FEM writer needs the bore in its hole list even for one pole pair.
if 2*pairs==d.Poles
    p=rnfoundry.em.rotary.radial.fullMachineHoles(p);
end
analysis=rnfoundry.em.fea.XFemmSessionAnalysis(p);
cleanup=onCleanup(@() delete(analysis)); %#ok<NASGU>
analysis.solve();
excited=analysis.Session.getcircuitprops('1');
neighbour=analysis.Session.getcircuitprops('2');
if abs(excited(1)-current)>1e-8*current
    error('rnfoundry:em:ExcitationMismatch','Unexpected phase current in inductance solve.');
end
obs=[position excited(3) neighbour(3)];
end
