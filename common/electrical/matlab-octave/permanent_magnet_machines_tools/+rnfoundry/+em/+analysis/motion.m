function a=motion(machine,position,speed)
%MOTION Unwrapped shaft or translator histories for every available pitch.
validateattributes(position,{'numeric'},{'real','finite','vector'});
validateattributes(speed,{'numeric'},{'real','finite','vector','numel',numel(position)});
p=rnfoundry.em.analysis.periodicities(machine);
keys=fieldnames(p);
for k=1:numel(keys)
    name=keys{k}; cycle=p.(name);
    a.(name)=struct('Pitch',cycle.Pitch,'Reference',cycle.Reference, ...
        'Phase',cycle.phase(position(:)),'Rate',cycle.rate(speed(:)), ...
        'Frequency',cycle.frequency(speed(:)),'Direction',sign(speed(:)));
end
end
