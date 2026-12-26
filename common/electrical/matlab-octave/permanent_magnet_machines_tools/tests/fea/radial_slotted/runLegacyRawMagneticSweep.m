function result=runLegacyRawMagneticSweep(machine,options)
%RUNLEGACYRAWMAGNETICSWEEP Established feasim femmsession oracle for tests.
if ~isfield(options,'DrawCoilInsulation'), options.DrawCoilInsulation=false; end
% The area oracle needs one solved position, but the public sweep option
% contract deliberately requires NPositions >= 2. AreaOnly is a test-helper
% concern applied after resolving that public contract.
if ~isfield(options,'AreaOnly'), options.AreaOnly=false; end
drawCoilInsulation=options.DrawCoilInsulation; areaOnly=options.AreaOnly;
options=rmfield(options,{'DrawCoilInsulation','AreaOnly'});
o=rnfoundry.em.rotary.radial.resolveMagneticSweepOptions(machine,options);
d=machine.toLegacyStruct(); d.MagFEASimMaterials.AirGap=o.AirGapMaterial;
% Explicit insulation is a drawing-mode fixture concern and is not retained
% by the current canonical material model.
if drawCoilInsulation, d.MagFEASimMaterials.CoilInsulation='Air'; end
d.FirstSlotCenter=0; d.MagFEASimPositions=linspace(0,1,o.NPositions);
if areaOnly, d.MagFEASimPositions=d.MagFEASimPositions(1); end
simoptions=struct('DoBackIronCoreLoss',false,'MagFEASim',struct( ...
    'MagnetRegionMeshSize',o.MagnetRegionMeshSize, ...
    'BackIronRegionMeshSize',o.BackIronRegionMeshSize, ...
    'AirGapMeshSize',o.AirGapMeshSize,'OuterRegionsMeshSize',o.OuterRegionsMeshSize, ...
    'YokeRegionMeshSize',o.YokeRegionMeshSize,'CoilRegionMeshSize',o.CoilRegionMeshSize, ...
    'ShoeGapRegionMeshSize',o.ShoeGapRegionMeshSize));
core=[];
if o.CollectCoreField, d.CoreLoss=struct(); end
np=max(1,ceil(d.pb/2)); n=o.NPositions; if areaOnly, n=1; end; session=[];
for k=1:n
    extra={}; if k>1, extra={'FemmSession',session}; end
    [torque(k,1),bx,by,tooth(k,1),flux,apos,aint,bpos,bint,d,session]= ...
        feasim_RADIAL_SLOTTED(d,simoptions,machine.thetap*d.MagFEASimPositions(k), ...
        'NPolePairs',np,'RotationMethod','SlidingMesh','SolveMethod','femmsession', ...
        'IsInitialisation',o.CollectCoreField && k==1, ...
        'GatherIronLossData',o.CollectCoreField,'DrawCoilInsulation',drawCoilInsulation,'PhaseCurrents',zeros(machine.Armature.Winding.PhaseCount,1), ...
        extra{:}); %#ok<AGROW>
    if o.CollectCoreField
        core=d.CoreLoss;
        core.Bx(:,k)=bx{1}; core.By(:,k)=by{1};
        d.CoreLoss=core;
    end
    direct(k,:)=flux; aPosition(k,:)=apos(:).'; bPosition(k,:)=bpos(:).'; %#ok<AGROW>
    % Octave can insert a singleton slot dimension on an unallocated slice.
    if k==1
        aIntegral=zeros(n,size(aint,1),size(aint,2),size(aint,3));
        bIntegral=zeros(n,size(bint,1),size(bint,2),size(bint,3));
    end
    aIntegral(k,:,:,:)=reshape(aint,[1,size(aint,1),size(aint,2),size(aint,3)]);
    bIntegral(k,:,:,:)=reshape(bint,[1,size(bint,1),size(bint,2),size(bint,3)]);
    airGap(k,:)=d.FluxDensityMagnitudeAirGap; %#ok<AGROW>
    if k==1
        labels=d.StatorDrawingInfo.CoilLabelLocations;
        coilAreas=zeros(d.CoilLayers,1);
        for layer=1:d.CoilLayers
            coilAreas(layer)=session.blockintegral(5,labels(layer,1),labels(layer,2));
        end
        coilArea=coilAreas(1);
        session.clearblock(); session.groupselectblock(d.FemmProblem.Groups.ArmatureBackIron);
        ironArea=session.blockintegral(5)/d.StatorDrawingInfo.NDrawnSlots*d.Qs;
        session.clearblock(); session.groupselectblock( ...
            [d.FemmProblem.Groups.Magnet,d.FemmProblem.Groups.RotorBackIron]);
        poleAngle=d.RotorDrawingInfo.NDrawnPoles*d.thetap/2;
        radialForce=dot([session.blockintegral(18),session.blockintegral(19)] ...
            /d.RotorDrawingInfo.NDrawnPoles,[cos(poleAngle),sin(poleAngle)]);
    end
end
delete(session);
result=struct('CoreField',core,'Positions',d.MagFEASimPositions(:),'PhysicalAngles', ...
    machine.thetap*d.MagFEASimPositions(:),'CoggingTorque',torque, ...
    'DirectFluxLinkage',direct,'ToothFluxDensity',tooth, ...
    'SlotVectorPotential',struct('Position',aPosition,'Integral',aIntegral), ...
    'SlotFlux',struct('Position',bPosition,'Integral',bIntegral), ...
    'AirGapField',struct('Magnitude',airGap),'CoilArea',coilArea,'CoilAreas',coilAreas, ...
    'DrawCoilInsulation',drawCoilInsulation,'ArmatureIronArea',ironArea,'PerPoleRadialForce',radialForce);
end
