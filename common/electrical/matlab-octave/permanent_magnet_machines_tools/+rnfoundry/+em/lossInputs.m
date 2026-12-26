function [x,v]=lossInputs(position,speed)
%LOSSINPUTS Pair position and mechanical speed, expanding scalar inputs.
validateattributes(position,{'numeric'},{'real','finite','nonempty','vector'});
validateattributes(speed,{'numeric'},{'real','finite','nonempty','vector'});
if ~isscalar(position) && ~isscalar(speed) && ~isequal(size(position),size(speed))
    error('rnfoundry:em:InvalidLossInputs','Supply a scalar or matching vectors.');
end
x=position+zeros(size(speed)); v=abs(speed)+zeros(size(position));
end
