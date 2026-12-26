classdef WindingExternalFieldEddyCurrentLossModel
    % Squared field derivative model. Excludes DC, skin and proximity losses.
    properties (SetAccess=private)
        Fit
        FitMethod
        PhaseOffsets
        Scale
    end
    methods
        function obj=WindingExternalFieldEddyCurrentLossModel(fit,machine)
            w=machine.Armature.Winding;
            obj.Fit=fit;
            obj.FitMethod='SLM';
            obj.PhaseOffsets=coilpos(w.PhaseCount)*machine.PoleSpan;
            obj.Scale=w.CoilsPerPhase*machine.NStages;
        end
        function power=evaluate(obj,position,speed)
            % Match lossforces_AM including its phase-shift convention.
            [x,v]=rnfoundry.em.lossInputs(position,speed);
            power=zeros(size(x));
            for k=1:numel(obj.PhaseOffsets)
                power=power+periodicslmeval(x+obj.PhaseOffsets(k),obj.Fit,0,false);
            end
            power=power.*v.^2*obj.Scale;
        end
    end
end
