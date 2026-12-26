function run_construction_tests()
%RUN_CONSTRUCTION_TESTS Legacy parity requires a C++ compiler for winding layout.
root=fileparts(fileparts(mfilename('fullpath')));
common=fileparts(fileparts(fileparts(root)));
addpath(genpath(root));
addpath(genpath(fullfile(common,'matlab-octave')));
addpath(fullfile(common,'electrical','matlab-octave','general_electromagnetics'));
rnfoundry.em.test.run_milestone1b_tests();
rnfoundry.em.test.test_magnetic_sweep_options();
end
