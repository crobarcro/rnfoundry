function losses=prepareRadialSlottedLosses(machine,raw,magnetic)
%PREPARERADIALSLOTTEDLOSSES Fit sampled armature and external-field losses.
if ~isa(raw,'rnfoundry.em.fea.MagneticSweepResult') || isempty(raw.CoreField) ...
        || ~isa(magnetic,'rnfoundry.em.PreparedMagneticModel')
    error('rnfoundry:em:MissingLossObservations','Collect core fields in the magnetic sweep first.');
end
field=raw.CoreField;
if any(abs(diff(field.Position)*machine.PoleSpan-field.AngularStep)>1e-12) ...
        || abs(field.Position(1))>1e-12 || abs(field.Position(end)-1)>1e-12
    error('rnfoundry:em:IncompatibleCoreField','Expected a uniform one-pole sweep.');
end
w=machine.Armature.Winding;
iron=machine.Armature.IronMaterial;
if isstruct(iron) && isfield(iron,'CoreLoss')
    coeff=iron.CoreLoss;
else
    % Default legacy simfun_RADIAL_SLOTTED grade and processing.
    [kh,kc,ke,beta]=corelosscoeffs('M-36','26','InterpolateMissing',false);
    coeff=struct('kh',kh,'kc',kc,'ke',ke,'beta',beta,'Source','M-36 26 as sheared');
end
losses.Core=rnfoundry.em.CoreLossModel(field,coeff,w.CoilsPerPhase*machine.NStages);
peak=magnetic.FluxLinkageModel.PeakFluxLinkageFEAPosition;
insulated=isfield(raw.Provenance,'DrawCoilInsulation') && raw.Provenance.DrawCoilInsulation;
areas=rnfoundry.em.rotary.radial.coilRegionAreas(machine,insulated);
[x,first,second]=coilSides(raw.SlotFlux,machine,peak);
conductor=w.Conductor;
lengths=w.CoilGeometry.ActiveSegmentLengths;
% Radial builders store the combined active length, or one per side.
if isempty(lengths) || sum(lengths(:))<=0
    error('rnfoundry:em:InvalidActiveLength','The two active coil sides require a positive length.');
end
fit=makesfdeddyslm(conductor.resistivity(),sum(lengths(:))/2, ...
    conductor.EquivalentCopperDiameter,w.TurnsPerCoil,x*machine.PoleSpan, ...
    first/areas(1),second/areas(end),conductor.StrandCount);
losses.WindingExternalFieldEddyCurrentLossModel= ...
    rnfoundry.em.WindingExternalFieldEddyCurrentLossModel(fit,machine);
end

function [x,b1,b2]=coilSides(slot,machine,peak)
w=machine.Armature.Winding;
if ~isequal(size(slot.Integral),[size(slot.Position),2*w.LayerCount]) ...
        || any(~isfinite(slot.Position(:))) || any(~isfinite(slot.Integral(:)))
    error('rnfoundry:em:InvalidSlotFlux','Expected two integrated B components for each side.');
end
pos=slot.Position.'; pos=pos(:);
values=reshape(permute(slot.Integral,[2 1 3]),numel(pos),[]);
[pos,order]=sort(pos); values=values(order,:);
[pos,index]=unique(pos); values=values(index,:);
stop=pos(1)+2;
take=pos<=stop; x=pos(take); b=values(take,:);
% Legacy shifts the single-layer grid before testing the end point.
if w.LayerCount==1, x=x+peak; end
if x(end)<stop
    x(end+1,1)=stop;
    b(end+1,:)=interp1(pos,values,stop);
end
if any(~isfinite(b(:))) || numel(x)<4
    error('rnfoundry:em:InsufficientSlotFlux','Insufficient samples across a two-pole interval.');
end
b1=b(:,1:2);
pitch=machine.Armature.thetas*w.CoilPitchSlots/machine.PoleSpan;
b2=zeros(size(b1));
for k=1:2
    fit=slmengine(x,b(:,end-2+k),'EndCon','periodic','knots',ceil(numel(x)/2),'Plot','off');
    b2(:,k)=periodicslmeval(x+pitch,fit,0,false);
end
if w.LayerCount==2, x=x+peak; end
end
