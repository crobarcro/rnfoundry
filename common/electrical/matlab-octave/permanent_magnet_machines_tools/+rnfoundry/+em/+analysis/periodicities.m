function p=periodicities(m)
%PERIODICITIES Named spatial cycles for an assembled machine.
p=struct('Electrical',m.ElectricalPeriodicity,'Pole',m.PolePeriodicity);
if isa(m,'rnfoundry.em.RotaryMachine')
    p.Mechanical=rnfoundry.em.SpatialPeriodicity(2*pi);
end
if isprop(m,'SlotPeriodicity'), p.Slot=m.SlotPeriodicity; end
if isprop(m,'CoggingPeriodicity'), p.Cogging=m.CoggingPeriodicity; end
end
