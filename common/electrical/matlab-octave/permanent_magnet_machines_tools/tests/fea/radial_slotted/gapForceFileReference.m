function force=gapForceFileReference(machine)
%GAPFORCEFILEREFERENCE Reproduce closingforce_RADIAL_SLOTTED with XFEMM's
% standalone file solver. Requires the full MFEMM build. Keep signed force
% components and correct the missing bore and displaced air markers.
d=rnfoundry.em.rotary.radial.prepareMagneticSweep(machine);
x=[0 .45 .90 .95]*machine.g;
force=zeros(numel(x),2);
for k=1:numel(x)
    problem=slottedfemmprob_radial(d,'DrawingType','Full');
    problem=translategroups_mfemm(problem, ...
        [problem.Groups.Magnet problem.Groups.RotorBackIron],-x(k),0);
    % The historical marker can lie inside the displaced outer field.
    if strcmp(d.ArmatureType,'internal') && x(k)>d.g/2
        xy=vertcat(problem.BlockLabels.Coords);
        id=find(abs(hypot(xy(:,1),xy(:,2))-d.Rgm)<1e-10);
        assert(isscalar(id));
        problem.BlockLabels(id).Coords(1)=problem.BlockLabels(id).Coords(1)-x(k)/2;
    end
    problem=rnfoundry.em.rotary.radial.fullMachineHoles(problem);
    [answer,file]=analyse_mfemm(problem,false,true);
    files=onCleanup(@()deleteFiles(answer,file));
    post=fpproc(answer);
    release=onCleanup(@()delete(post));
    post.groupselectblock([problem.Groups.Magnet problem.Groups.RotorBackIron],true);
    force(k,:)=[post.blockintegral(18),post.blockintegral(19)];
    clear release files
end
end

function deleteFiles(answer,file)
if exist(answer,'file')==2, delete(answer); end
if exist(file,'file')==2, delete(file); end
end
