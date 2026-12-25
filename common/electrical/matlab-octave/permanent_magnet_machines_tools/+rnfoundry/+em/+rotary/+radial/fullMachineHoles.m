function problem = fullMachineHoles(problem, gapRadius)
%FULLMACHINEHOLES Mark the bore and any closed sliding band as XFEMM holes.
%   A remeshed gap has triangles and needs no band seed. For sliding motion
%   Tangle needs the annulus seed before the bore, as in XFEMM's full-ring
%   fixture. The conventional drawing has no open radial cuts in either case.
holes = struct('Coords',{},'InGroup',{});
if nargin == 2
    holes(1) = struct('Coords',[gapRadius 0],'InGroup',0);
end
% The FEM writer counts <No Mesh> block labels but omits their records.
% Move the external-armature drawing's bore marker to the hole list. The
% internal-armature drawing leaves its central void unmarked.
markers = strcmp({problem.BlockLabels.BlockType},'<No Mesh>');
if any(markers)
    for k = find(markers(:)).'
        label = problem.BlockLabels(k);
        holes(end+1) = struct('Coords',label.Coords,'InGroup',label.InGroup);
    end
    problem.BlockLabels(markers) = [];
else
    holes(end+1) = struct('Coords',[0 0],'InGroup',0);
end
if ~isempty(problem.Holes), holes = [holes,reshape(problem.Holes,1,[])]; end
problem.Holes = holes;
end
