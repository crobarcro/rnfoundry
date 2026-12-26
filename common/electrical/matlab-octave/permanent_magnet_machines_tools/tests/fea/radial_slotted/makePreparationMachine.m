function machine=makePreparationMachine(kind)
%MAKEPREPARATIONMACHINE Fully occupied windings, no winding-layout MEX needed.
ref=makeTiledSweepMachine('external');
d=ref.toLegacyStruct();
input=struct('ArmatureType','external','Phases',3,'Poles',12,'Ryo',d.Ryo, ...
    'g',d.g,'ty',d.ty,'tm',d.tm,'tc',d.tc,'tsb',d.tsb,'tbi',d.tbi, ...
    'tsg',d.tsg,'ls',d.ls,'CoilTurns',d.CoilTurns,'CoilFillFactor',0.70, ...
    'NStrands',2,'Branches',2,'CoilInsulationThickness',.0002, ...
    'MagnetSkew',.05,'MagnetPolarisation','radial','NStages',1, ...
    'thetam',d.thetam,'thetacg',d.thetacg,'thetacy',d.thetacy, ...
    'thetasg',d.thetasg,'MagFEASimMaterials',d.MagFEASimMaterials);
switch kind
    case 'single'
        input.qc=.5; input.CoilLayers=1; input.yd=3;
        phase=repmat([1;-3;2;-1;3;-2],6,1);
        coils=zeros(6,6);
        for k=1:3
            first=find(phase==k);
            coils(:,2*k-1:2*k)=[first mod(first-1+3,36)+1];
        end
    case 'fractional'
        input.qc=.5; input.CoilLayers=2; input.yd=1;
        start=(1:3:18).';
        coils=[start start+1 start+1 start+2 start+2 mod(start+2,18)+1];
        phase=repmat([1 -3;2 -1;3 -2],6,1);
end
input.WindingLayout=struct('Coils',coils,'Phases',phase);
machine=rnfoundry.em.rotary.radial.SlottedPMMachine.fromThicknesses(input);
end
