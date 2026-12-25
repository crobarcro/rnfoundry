function report = benchmarkTiledMagneticSweep(machine,nPositions,repeats)
%BENCHMARKTILEDMAGNETICSWEEP Compare fresh sessions on one canonical machine.
%   Run after setting up the Tier 2 paths and XFEMM. Alternates the order
%   of the runs. Each row of Times contains setup, first solve, subsequent
%   solves (total), post-processing (total) and end-to-end sweep seconds.
%   Fitting and construction of the machine are outside the timed region.
if nargin < 2, nPositions = 10; end
if nargin < 3, repeats = 1; end
validateattributes(repeats,{'numeric'},{'scalar','integer','positive','finite'});
strategies = {'conventional','tiled'};
before = machine.toStruct();
for trial = 1:repeats
    order = [1 2];
    if mod(trial,2)==0, order = [2 1]; end
    for k = order
        name = strategies{k};
        options = struct('NPositions',nPositions,'MeshStrategy',name);
        timer = tic;
        [sweep,t] = rnfoundry.em.rotary.radial.runRadialSlottedMagneticSweep(machine,options);
        elapsed = toc(timer);
        report.(name).Times(trial,:) = [t.Setup t.Solve(1) sum(t.Solve(2:end)) ...
            sum(t.Postprocess) elapsed];
        report.(name).Provenance = sweep.Provenance;
        raw{k} = sweep; %#ok<AGROW>
        assert(isequaln(machine.toStruct(),before));
        fprintf('%s run %d: %.3f s, %d nodes, %d triangles\n',name,trial, ...
            elapsed,sweep.Provenance.NodeCount,sweep.Provenance.ElementCount);
    end
end
report.Speedup = median(report.conventional.Times(:,5))/median(report.tiled.Times(:,5));
% Keep both original curves. Report errors on the last pair, without
% shifting the phase, changing signs or rescaling the torque.
for k = 1:2
    prepared = rnfoundry.em.rotary.radial.prepareRadialSlottedMagneticModel(machine,raw{k});
    flux = prepared.Magnetic.FluxLinkageModel;
    grid = linspace(0,2,201);
    data = struct('Torque',raw{k}.CoggingTorque,'DirectFlux',raw{k}.DirectFluxLinkage, ...
        'ToothB',raw{k}.ToothFluxDensity,'GapB',raw{k}.AirGapField.Magnitude, ...
        'SlotA',raw{k}.SlotVectorPotential.Integral,'SlotB',raw{k}.SlotFlux.Integral, ...
        'CoilArea',raw{k}.CoilArea,'IronArea',raw{k}.ArmatureIronArea, ...
        'RadialForce',raw{k}.PerPoleRadialForce,'PreparedFlux',flux.evaluate(grid), ...
        'PeakPosition',flux.PeakFluxLinkageFEAPosition, ...
        'PreparedTorque',prepared.Magnetic.CoggingTorqueModel.evaluate(grid));
    report.(strategies{k}).Values = data;
end
assert(isequal(raw{1}.Positions,raw{2}.Positions));
report.Positions = raw{1}.Positions;
report.PreparedPositions = grid;
report.SameSlotPositions = isequal(raw{1}.SlotVectorPotential.Position,raw{2}.SlotVectorPotential.Position) ...
    && isequal(raw{1}.SlotFlux.Position,raw{2}.SlotFlux.Position);
for field = fieldnames(data).'
    name = field{1};
    a = report.conventional.Values.(name);
    b = report.tiled.Values.(name);
    assert(all(isfinite(a(:))) && all(isfinite(b(:))));
    if ~isequal(size(a),size(b))
        error('rnfoundry:test:DifferentSweepDomains','Different sample counts for %s.',name);
    end
    difference = b(:)-a(:);
    report.Error.(name) = struct('ReferencePeak',max(abs(a(:))), ...
        'MaxAbsolute',max(abs(difference)),'RMS',sqrt(mean(difference.^2)));
end
% Retain the old report field for scripts that compare archived runs.
report.sliding = report.conventional;
end
