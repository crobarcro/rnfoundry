classdef XFemmSessionAnalysis < handle
    %XFEMMSESSIONANALYSIS Own one xfemm session and its FEM or tiled JSON file.
    %   This class deliberately contains no machine-topology or positioning
    %   policy. Topology-specific code operates on the owned Session.
    properties (SetAccess = private)
        FemmProblem
        FemFileName
        Session
    end
    methods
        function obj = XFemmSessionAnalysis(femmProblem, femFileName)
            tiled = isfield(femmProblem,'xfemm') && ...
                strcmp(femmProblem.xfemm.format,'tiled-magnetic');
            if nargin < 2 || isempty(femFileName)
                extension = '.fem';
                if tiled, extension = '.json'; end
                femFileName = [tempname(), '_rnfoundry_em', extension];
            end
            % EXIST does not reliably resolve package-qualified classes in
            % GNU Octave and can also report false before MATLAB loads the
            % class. WHICH is the same portable availability check used by
            % the Tier-2 runner.
            if isempty(which('xfemm.femmsession'))
                error('rnfoundry:em:XFemmUnavailable', ...
                      'xfemm.femmsession is not available on the current path.');
            end
            obj.FemmProblem = femmProblem;
            obj.FemFileName = femFileName;
            try
                if tiled
                    writeModel(obj.FemFileName,obj.FemmProblem);
                else
                    writefemmfile(obj.FemFileName, obj.FemmProblem);
                end
                obj.Session = xfemm.femmsession(obj.FemFileName);
            catch err
                obj.cleanupFile();
                rethrow(err);
            end
        end
        function status = solve(obj)
            obj.requireSession();
            status = obj.Session.solve();
            if ~status.success
                error('rnfoundry:em:XFemmSolveFailed','XFEMM did not converge.');
            end
        end
        function delete(obj)
            if ~isempty(obj.Session)
                try
                    delete(obj.Session);
                catch
                    % Destructors must still release the owned temporary file.
                end
                obj.Session = [];
            end
            obj.cleanupFile();
        end
    end
    methods (Access = private)
        function requireSession(obj)
            if isempty(obj.Session)
                error('rnfoundry:em:ClosedXFemmSession','The xfemm session is closed.');
            end
        end
        function cleanupFile(obj)
            if ~isempty(obj.FemFileName) && exist(obj.FemFileName,'file') == 2
                delete(obj.FemFileName);
            end
        end
    end
end

function writeModel(filename,model)
bytes = unicode2native(jsonencode(model),'UTF-8');
fid = fopen(filename,'wb');
if fid < 0, error('rnfoundry:em:ModelWriteFailed','Cannot open %s.',filename); end
closeFile = onCleanup(@() fclose(fid)); %#ok<NASGU>
if fwrite(fid,bytes,'uint8') ~= numel(bytes)
    error('rnfoundry:em:ModelWriteFailed','Incomplete write to %s.',filename);
end
end
