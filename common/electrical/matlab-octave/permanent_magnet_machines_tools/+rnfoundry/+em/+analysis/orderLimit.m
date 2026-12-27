function k=orderLimit(step)
%ORDERLIMIT Highest positive integer order strictly below Nyquist.
% STEP is the largest gap as a fraction of a cycle.
validateattributes(step,{'numeric'},{'real','finite','positive','scalar'});
limit=0.5/double(step);
k=max(0,ceil(limit-64*eps(limit)*max(1,limit))-1);
end
