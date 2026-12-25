function machine = makeTiledSweepMachine(position)
%MAKETILEDSWEEPMACHINE Full-pitch three-phase winding on the parity geometry.
base = makeFEASlottedMachine(position);
s = base.toStruct();
w = s.Armature.Winding;
% One slot per pole per phase. The return side lies three slots ahead
% in the second layer, with both ends wrapping around the full machine.
phase = repmat([1;-3;2;-1;3;-2],6,1);
w.Layout.Phases = [phase,-circshift(phase,w.CoilPitchSlots)];
for k = 1:w.PhaseCount
    start = find(abs(phase)==k);
    finish = mod(start-1+w.CoilPitchSlots,w.SlotCount)+1;
    sides = [start finish];
    reverse = phase(start)<0;
    sides(reverse,:) = sides(reverse,[2 1]);
    w.Layout.Coils(:,2*k-1:2*k) = sides;
end
s.Armature.Winding = w;
machine = rnfoundry.em.rotary.radial.SlottedPMMachine.fromStruct(s);
end
