function raw=runRadialSlottedInductance(machine,mesh)
%RUNRADIALSLOTTEDINDUCTANCE Characterise the two legacy d/q positions.
% MESH accepts the magnetic sweep region size settings and AirGapMaterial.
if nargin<2, mesh=struct(); end
if ~isstruct(mesh) || ~isscalar(mesh) || any(isfield(mesh, ...
        {'PhaseCurrents','MeshStrategy','MotionStrategy','DomainReduction','NPositions','CollectCoreField'}))
    error('rnfoundry:em:InvalidInductanceOptions','Only region settings are supported.');
end
[d,o]=rnfoundry.em.rotary.radial.prepareMagneticSweep(machine,mesh);
pairs=d.pb;
if mod(pairs,2)==0, pairs=pairs/2; end
copies=d.Poles/(2*pairs);
n=d.Qs/copies;
layout=d.WindingLayout.Phases;
if d.Phases<2 || copies~=fix(copies) || n~=fix(n) || any(~isfinite(layout(:))) ...
        || any(layout(:)==0) || ~isequal(layout,repmat(layout(1:n,:),copies,1))
    error('rnfoundry:em:InvalidInductanceDomain', ...
        'The signed winding must repeat over the legacy inductance sector.');
end
sector=layout(1:n,:);
count=d.NCoilsPerPhase/copies;
for phase=1:d.Phases
    if nnz(sector==phase)~=count || nnz(sector==-phase)~=count
        error('rnfoundry:em:InvalidInductanceDomain','Incomplete phase in the excitation sector.');
    end
end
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
