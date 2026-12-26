classdef CoreLossModel
    %CORELOSSMODEL One machine. Position in pole spans, speed in rad/s.
    % Outputs in W. The first output follows the lossforces_AM low-speed law.
    properties (SetAccess=private)
        Hysteresis
        ClassicalEddyCurrent
        Excess
        Coefficients
        Scale
    end
    methods
        function obj=CoreLossModel(field,coefficients,scale)
            for name={'kh','kc','ke','beta'}
                validateattributes(coefficients.(name{1}),{'numeric'},{'scalar','real','finite','nonnegative'});
            end
            if coefficients.beta<=1
                error('rnfoundry:em:InvalidCoreCoefficients','beta must exceed one.');
            end
            [h,c,e]=softferrolossrectregionvarxpartcalc(field.Bx,field.By, ...
                zeros(size(field.Bx)),coefficients.kc,coefficients.kh, ...
                coefficients.ke,coefficients.beta,field.AngularStep,field.dV);
            if any(~isfinite([h(:);c(:);e(:)]))
                error('rnfoundry:em:InvalidCoreLoss','Nonfinite core loss samples.');
            end
            % The legacy two-pole drawing divides each contribution by two.
            % Normalise repeats explicitly when solving a larger domain.
            x=field.Position(:).';
            obj.Hysteresis=fitComponent(x,h/field.ModelledPoles);
            obj.ClassicalEddyCurrent=fitComponent(x,c/field.ModelledPoles);
            obj.Excess=fitComponent(x,e/field.ModelledPoles);
            obj.Scale=scale;
            obj.Coefficients=coefficients;
        end
        function [power,h,c,e]=evaluate(obj,position,speed)
            [power,h,c,e]=obj.withThreshold(position,speed,.01);
        end
        function [power,h,c,e]=evaluateRotary(obj,position,speed)
            % losstorques_ROTARY calls corelossfcn_AM (0.001 rad/s).
            [power,h,c,e]=obj.withThreshold(position,speed,.001);
        end
    end
    methods (Access=private)
        function [power,h,c,e]=withThreshold(obj,position,speed,threshold)
            [x,v]=rnfoundry.em.lossInputs(position,speed);
            factor=obj.Scale.*min(1,(v/threshold).^2);
            h=factor.*v.*periodicslmeval(x,obj.Hysteresis,0,false);
            c=factor.*v.^2.*periodicslmeval(x,obj.ClassicalEddyCurrent,0,false);
            e=factor.*v.^1.5.*periodicslmeval(x,obj.Excess,0,false);
            power=abs(h+c+e);
        end
    end
end

function fit=fitComponent(x,y)
fit=slmengine(x,y,'knots',26,'EndCon','periodic','Plot','off');
end
