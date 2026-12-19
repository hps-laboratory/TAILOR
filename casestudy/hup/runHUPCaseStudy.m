function summary = runHUPCaseStudy(options)
%RUNHUPCASESTUDY Download, prepare, analyse and score the HUP case study.
%
%   summary = runHUPCaseStudy() runs all four steps for the 17 patients and
%   70 seizures of the HUP iEEG Epilepsy Dataset (OpenNeuro ds004100,
%   version 1.1.3) used in the manuscript:
%
%     1. hupDownload  Download the recordings and verify their MD5 checksums.
%     2. hupPrepare   Write TAILOR contact lists and check the pair labels.
%     3. hupRun       Run TAILOR for each patient and configuration.
%     4. hupEvaluate  Score the rankings against the treated pairs.
%
%   Completed downloads and analyses are reused, so the function can be run
%   again after an interruption.
%
%   Name-value options
%     Subjects    Patients to include, e.g. "sub-HUP133". Default: all 17.
%     Configs     Configurations to run. Default: "fixed", "ei" and, when
%                 settings/hup_selected_settings.csv exists, "tuned".
%     Steps       Subset of ["download","prepare","run","evaluate"].
%     DataDir     Download folder. Default: casestudy/hup/data.
%     ResultsDir  Output folder. Default: casestudy/hup/results.
%     Overwrite   Recompute existing analyses. Default: false.
%
%   Quick check with one patient (about 0.1 GB of data):
%     runHUPCaseStudy("Subjects","sub-HUP133","Configs","fixed")
%
%   Data: Bernabei JM, Li A, et al. HUP iEEG Epilepsy Dataset. OpenNeuro,
%   ds004100 v1.1.3, doi:10.18112/openneuro.ds004100.v1.1.3 (CC0).

arguments
    options.Subjects string = string.empty
    options.Configs string = string.empty
    options.Steps string {mustBeMember(options.Steps,["download","prepare","run","evaluate"])} = ...
        ["download","prepare","run","evaluate"]
    options.DataDir string = ""
    options.ResultsDir string = ""
    options.Overwrite (1,1) logical = false
end

here = fileparts(mfilename('fullpath'));
if options.DataDir == "",    options.DataDir    = fullfile(here,'data');    end
if options.ResultsDir == "", options.ResultsDir = fullfile(here,'results'); end

cohort = hupCohort(here);
if isempty(options.Subjects)
    options.Subjects = cohort.subject;
end
unknown = setdiff(options.Subjects, cohort.subject);
assert(isempty(unknown), 'Unknown subject(s): %s. Valid subjects are listed in manifest/hup_cohort.csv.', ...
    strjoin(unknown, ', '));

settingsFile = fullfile(here,'settings','hup_selected_settings.csv');
if isempty(options.Configs)
    options.Configs = ["fixed","ei"];
    if isfile(settingsFile), options.Configs(end+1) = "tuned"; end
end

fprintf('TAILOR HUP case study | %d patient(s) | configurations: %s\n', ...
    numel(options.Subjects), strjoin(options.Configs, ', '));
fprintf('Data:    %s\nResults: %s\n\n', options.DataDir, options.ResultsDir);

if any(options.Steps == "download")
    hupDownload(options.DataDir, options.Subjects);
end
if any(options.Steps == "prepare")
    hupPrepare(options.DataDir, options.Subjects);
end
if any(options.Steps == "run")
    for config = options.Configs
        hupRun(options.DataDir, options.ResultsDir, config, options.Subjects, options.Overwrite);
    end
end
summary = [];
if any(options.Steps == "evaluate")
    summary = hupEvaluate(options.ResultsDir, options.Configs, options.Subjects);
end
end
