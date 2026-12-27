function changes=recordRepair(changes,reason,field,before,after)
%RECORDREPAIR Record the controlled quantity at the point of adjustment.
if ~isequaln(before,after)
    changes{end+1}=struct('Reason',reason,'Field',field,'Before',before,'After',after);
end
end
