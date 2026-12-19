function hupRun(dataDir, resultsDir, config, subjects, overwrite)
%HUPRUN Run TAILOR on each HUP patient for one configuration.
%
%   hupRun(dataDir, resultsDir, config, subjects, overwrite) loads all
%   seizures of a patient into a fresh TAILOR viewer, calculates SOLI and
%   saves the report structure to results/<config>/<subject>.mat together
%   with a CSV of pair scores.
%
%   Configurations
%     "fixed"  launchTAILOR("fixed"): reference settings, Supplementary
%              Table S2.
%     "ei"     launchTAILOR("ei"): EI-based comparator within the TAILOR
%              pipeline.
%     "tuned"  launchTAILOR("fixed") followed by the patient-specific
%              settings in settings/hup_selected_settings.csv. Each column
%              other than "subject" must name a field of viewer.UserData.par.

arguments
    dataDir (1,1) string
    resultsDir (1,1) string
    config (1,1) string {mustBeMember(config, ["fixed","ei","tuned"])}
    subjects string
    overwrite (1,1) logical = false
end

here = fileparts(mfilename('fullpath'));
repoRoot = fileparts(fileparts(here));
addpath(repoRoot);
manifest = hupManifest(here);

profile = config;
settings = table();
if config == "tuned"
    profile = "fixed";
    settingsFile = fullfile(here, 'settings', 'hup_selected_settings.csv');
    assert(isfile(settingsFile), 'TAILOR:HUP:NoSettings', ...
        'The tuned configuration needs %s.', settingsFile);
    opts = detectImportOptions(settingsFile, 'Delimiter', ',', 'TextType', 'string');
    opts = setvartype(opts, 'subject', 'string');
    settings = readtable(settingsFile, opts);
end

outDir = fullfile(resultsDir, config);
if ~isfolder(outDir), mkdir(outDir); end
fprintf('[3/4] Run TAILOR | configuration "%s" | %d patient(s)\n', config, numel(subjects));
for subject = subjects(:).'
    outFile = fullfile(outDir, subject + ".mat");
    if isfile(outFile) && ~overwrite
        fprintf('  %s: existing result kept\n', subject);
        continue
    end
    files = fullfile(dataDir, manifest.path(manifest.subject == subject & endsWith(manifest.path, "_ieeg.edf")));
    assert(~isempty(files) && all(isfile(files)), 'Missing recordings for %s. Run hupDownload.', subject);
    lists = replace(files, "_ieeg.edf", "_tailor_contacts.tsv");
    assert(all(isfile(lists)), 'Missing contact lists for %s. Run hupPrepare.', subject);

    started = tic;
    viewer = launchTAILOR(profile);
    closeViewer = onCleanup(@() delete(viewer));
    viewer.Visible = 'off';
    if config == "tuned"
        viewer.UserData.par = applySettings(viewer.UserData.par, settings, subject);
    end
    viewer.UserData.openEDF(files);
    r = viewer.UserData.calculateSOLI();
    assert(~isempty(r), 'TAILOR returned no result for %s.', subject);
    r.subject = subject;
    r.config = config;
    r.sourceFiles = files;
    save(outFile, 'r');

    scores = table(string(r.channelNames(:)), r.medianTimeDiff(:), r.medianAF(:), r.SOLI_normalized(:), ...
        'VariableNames', {'pair','delay_s','median_af','soli'});
    writetable(scores, fullfile(outDir, subject + "_scores.csv"), 'Encoding', 'UTF-8');
    clear closeViewer
    fprintf('  %s: %d seizure(s), %d pairs, %d ranked by SOLI, %.0f s\n', subject, ...
        numel(files), height(scores), nnz(isfinite(scores.soli)), toc(started));
end
fprintf('\n');
end

function par = applySettings(par, settings, subject)
row = settings(settings.subject == subject, :);
assert(height(row) == 1, 'TAILOR:HUP:Settings', ...
    'settings/hup_selected_settings.csv needs exactly one row for %s.', subject);
for name = string(setdiff(row.Properties.VariableNames, {'subject'}, 'stable'))
    assert(isfield(par, name), 'TAILOR:HUP:Settings', 'Unknown TAILOR setting "%s".', name);
    value = row.(name);
    if iscell(value), value = value{1}; end
    if ischar(par.(name)) || isstring(par.(name))
        par.(name) = char(string(value));
    elseif islogical(par.(name))
        if isstring(value) || ischar(value)
            value = any(lower(strip(string(value))) == ["true","on","1","yes"]);
        end
        par.(name) = logical(value);
    else
        par.(name) = double(value);
    end
end
assert(par.detectPeakLow < par.detectPeakHigh, 'TAILOR:HUP:Settings', ...
    'detectPeakLow must be smaller than detectPeakHigh for %s.', subject);
end
