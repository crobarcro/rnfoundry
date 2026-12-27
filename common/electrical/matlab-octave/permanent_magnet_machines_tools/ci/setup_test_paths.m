function paths = setup_test_paths(moxunitRoot)
%SETUP_TEST_PATHS Configure the compiler- and solver-free unit-test tier.
toolboxRoot=fileparts(fileparts(mfilename('fullpath')));
repoRoot=fileparts(fileparts(fileparts(fileparts(toolboxRoot))));
if nargin < 1 || isempty(moxunitRoot)
    moxunitRoot=getenv('MOXUNIT_PATH');
end
if isempty(moxunitRoot)
    moxunitRoot=fullfile(repoRoot,'.ci-tools','MOxUnit');
end
if exist(fullfile(moxunitRoot,'MOxUnit','moxunit_set_path.m'),'file') ~= 2
    error('rnfoundry:test:MissingMOxUnit', ...
        ['MOxUnit was not found. Set MOXUNIT_PATH to a checkout, or place ' ...
         'the pinned checkout at .ci-tools/MOxUnit.']);
end
addpath(fullfile(moxunitRoot,'MOxUnit'));
moxunit_set_path();
addpath(genpath(toolboxRoot));
addpath(fullfile(fileparts(toolboxRoot),'general_electromagnetics'));
addpath(fullfile(repoRoot,'common','financial','matlab-octave'));
addpath(fullfile(repoRoot,'common','matlab-octave','misc'));
addpath(fullfile(repoRoot,'common','matlab-octave','curve_fitting_and_evaluation'));
addpath(fullfile(repoRoot,'common','matlab-octave','curve_fitting_and_evaluation','tb-lev-mar_nonlinear_fitting'));
addpath(fullfile(repoRoot,'common','matlab-octave','math'));
addpath(fullfile(repoRoot,'common','matlab-octave','math','tb-mlsei'));
addpath(fullfile(repoRoot,'common','matlab-octave','struct_manipulation'));
addpath(fullfile(repoRoot,'common','matlab-octave','math','vector_algebra'));
addpath(fullfile(repoRoot,'common','matlab-octave','math','geometry'));
addpath(fullfile(repoRoot,'common','matlab-octave','constants_and_conversions'));
addpath(fullfile(repoRoot,'common','matlab-octave','curve_fitting_and_evaluation', ...
    'tb-shape_language_modelling'));
addpath(fullfile(repoRoot,'common','matlab-octave','curve_fitting_and_evaluation', ...
    'tb-polyfitn'));
paths=struct('RepositoryRoot',repoRoot,'ToolboxRoot',toolboxRoot, ...
    'UnitTestRoot',fullfile(toolboxRoot,'tests','unit'), ...
    'FEATestRoot',fullfile(toolboxRoot,'tests','fea'),'MOxUnitRoot',moxunitRoot);
end
