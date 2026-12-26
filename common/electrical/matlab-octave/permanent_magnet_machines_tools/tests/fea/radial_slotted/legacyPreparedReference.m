function d=legacyPreparedReference(m,s)
% Feed identical raw observations to the active finfun and lossforces path.
% Hold the analytic first region area fixed to isolate model preparation.
d=m.toLegacyStruct();
areas=rnfoundry.em.rotary.radial.coilRegionAreas(m);
d.CoilArea=areas(1);
d.NSkewMagnetsPerPole=10;
d.WireResistivityBase=m.Armature.Winding.Conductor.resistivity();
d.CoilInductance=[.001 .0002]; % Unused by losses, required for circuit completion.
d.MagFEASimPositions=s.Positions.';
d.RawCoggingTorque=s.CoggingTorque.';
d.ArmatureIronArea=s.ArmatureIronArea;
d.PerPoleAirGapClosingForce=s.PerPoleRadialForce;
d.ArmatureToothFluxDensity=s.ToothFluxDensity;
p=s.SlotVectorPotential.Position.';
d.intAdata.slotPos=p(:);
d.intAdata.slotIntA=reshape(permute(s.SlotVectorPotential.Integral,[2 1 3]),numel(p),[]);
p=s.SlotFlux.Position.';
d.intBdata.slotPos=p(:);
d.intBdata.slotIntB=reshape(permute(s.SlotFlux.Integral,[2 1 3]),numel(p),[]);
c=s.CoreField;
[f.kh,f.kc,f.ke,f.beta]=corelosscoeffs('M-36','26','InterpolateMissing',false);
f.Bx=c.Bx; f.By=c.By; f.Bz=zeros(size(c.Bx)); f.dV=c.dV;
f.meshx=c.Centroids(:,1); f.meshy=c.Centroids(:,2); f.xstep=c.AngularStep;
d.CoreLoss=f;
options=struct('Evaluation',designandevaloptions_RADIAL_SLOTTED(), ...
    'SkipCheckCoilProps',true,'LoadModel','none','AddPhaseCurrentsComponents',false, ...
    'GetVariableGapForce',false);
d=finfun_RADIAL_SLOTTED(d,options);
end
