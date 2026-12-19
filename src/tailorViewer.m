% Internal viewer script. Launch from the package root with launchTAILOR.
addpath(fullfile(fileparts(mfilename('fullpath')), 'TAILOR_v2_support', 'import_core'));
% Evaluation defaults. The public launcher applies the selected profile.
fig = uifigure('Name', 'TAILOR', 'Position', [100 100 730 750]);
fig.CloseRequestFcn = @(~,~) closeTAILORMainApp(fig);
%----- Channel settings -----
par.selectedChannelNum = 6;
par.bipolarChannelPairNum = 5;

%----- Energy ratio parameters -----

par.mode_ENFactor_ratio = 'bgta';
par.mode_ENFactor_threshold = 'threshbeta';
par.baseDuration_ENFactor = 10; % sec

%----- PHstat parameters -----
par.peakThreshold = 0.5;
par.detectOriginThreshold = 0.01;
par.minusPenalty = 3; % Scale only negative deviations after subtracting the running mean and drift.
%----- SOLI calculation settings -----
par.lowcut        = 0.1;
par.highcut       = 200;
par.spikeDeletion = false;
par.spikeDeletionSD = 5;
par.EICalculationMethod = 'combined'; % {'ratio','threshold','combined'}
par.seizureWindow = 1;
par.omitLowPHmax_mode = 'as episode';
par.omitLowPHmax_EI = 10;
par.timeDiffsSD   = 2;
par.ampSD         = 2;
par.numPeaks      = 5;
par.detectPeakLow = 0.1;
par.detectPeakHigh= 0.2;
par.includeOpenEndedPeak = true;
par.combinedAlpha = 0.5;
par.showPHStatOverview = false;
par.powerSupplyNoiseF = 60;
par.numChannels = 12;
par = applyEvaluationParameterLocks(par);

fileMenu = uimenu(fig, 'Text', 'File');
    uimenu(fileMenu, 'Text', 'Open EDF Files...', 'MenuSelectedFcn', ...
        @(~,~) safeMenuCallback(fig, 'File > Open EDF Files', @() openEdfCase(fig)));
    uimenu(fileMenu, 'Text', 'Save Log', 'Enable', 'off', 'MenuSelectedFcn', @(~,~) safeMenuCallback(fig, 'File > Save Log', @() saveLogAs(fig)));
    uimenu(fileMenu, 'Text', 'Open Log', 'MenuSelectedFcn', @(~,~) safeMenuCallback(fig, 'File > Open Log', @() openLog(fig, par)));
    uimenu(fileMenu, 'Text', 'Create Report',  'MenuSelectedFcn', @(~,~) safeMenuCallback(fig, 'File > Create Report', @() createReportFromCacheCSVIfReady(fig)));
episodeMenu = uimenu(fig, 'Text', 'Episode');
    eliminateEpisodeMenuItem = uimenu(episodeMenu, 'Text', 'Exclude Episodes', 'MenuSelectedFcn', @(~,~) safeMenuCallback(fig, 'Episode > Exclude Episodes', @() showEliminateEpisodeDialog(fig)));
analysisMenu = uimenu(fig, 'Text', 'Analysis');
    EIMenu = uimenu(analysisMenu, 'Text', 'SOLI Across Episodes');
        calcEIMenu = uimenu(EIMenu, 'Text', 'Calculate SOLI', 'MenuSelectedFcn', @(~,~) safeMenuCallback(fig, 'Analysis > SOLI Across Episodes > Calculate SOLI', @() showAllEpisodeEIAnalysis(fig)));
settingMenu = uimenu(fig, 'Text', 'Settings');
    parameterSettingMenuItem = uimenu(settingMenu, 'Text', 'Set Parameters', 'MenuSelectedFcn', @(~,~) safeMenuCallback(fig, 'Settings > Set Parameters', @() showParameterSettingDialog(fig)));
lbl = uilabel(fig, 'Position', [20 670 100 22], 'Text', 'Select Channel:');
dd  = uidropdown(fig, 'Position', [120 670 100 22], 'Items', {});
btnAs  = uibutton(fig, 'push', 'Position', [240 670 100 22], 'Text', 'Waveforms', 'ButtonPushedFcn', @(~,~) safeMenuCallback(fig, 'Button > Waveforms', @() selectEpisode(fig, false)));
btnTFA = uibutton(fig, 'push', 'Position', [350 670 200 22], 'Text', 'Time-Frequency Analysis', 'ButtonPushedFcn', @(~,~) safeMenuCallback(fig, 'Button > Time-Frequency Analysis', @() selectEpisode(fig, true)));
dd.Enable   = 'off';
btnAs.Enable  = 'off';
btnTFA.Enable = 'off';

panelHeight = 120;
ax = cell(1, 1);
panel = uipanel(fig, 'Position', [50 530 600 panelHeight], 'Title', 'Episode 1');
ax{1} = uiaxes(panel, 'Position', [10 10 580 panelHeight-40]);

fig.UserData.ax = ax;
fig.UserData.par = par;
fig.UserData.recoveryMode = false;

% The same import and SOLI calculation are available for scripted verification.
attachViewerActions(fig);

function attachViewerActions(fig)
    fig.UserData.openSavedLog = @(path) openLog(fig,fig.UserData.par,path);
    fig.UserData.openEDF = @(files) openEdfCase(fig,files);
    fig.UserData.calculateSOLI = @() showAllEpisodeEIAnalysis(fig);
    fig.UserData.reviewEpisode = @(episode,energy) reviewEpisode(fig,episode,energy);
    fig.UserData.exportReport = @(file) createReportFromCacheCSV(fig,file);
end

function parOut = applyEvaluationParameterLocks(parIn)
    parOut = parIn;
    parOut.onLowcut = true;
    parOut.onHighcut = true;
end

function safeMenuCallback(fig, actionName, callbackFcn)
    try
        callbackFcn();
    catch ME
        if ~isempty(fig) && isvalid(fig)
            fig.UserData.lastErrorAction = actionName;
            fig.UserData.lastErrorReport = mainAppErrorText(ME);
        end
        showMainAppAlert(fig, sprintf('%s failed.\n\n%s', actionName, ...
            mainAppErrorText(ME)), 'TAILOR Error');
    end
end

function textOut = mainAppErrorText(ME)
    try
        textOut = getReport(ME, 'basic', 'hyperlinks', 'off');
    catch
        try
            textOut = char(string(ME.message));
        catch
            textOut = 'Unknown error.';
        end
    end
end

function showMainAppAlert(parent, message, titleText)
    if nargin < 3 || isempty(titleText)
        titleText = 'TAILOR';
    end
    try
        if ~isempty(parent) && isvalid(parent)
            uialert(parent, message, titleText);
        else
            warndlg(message, titleText);
        end
    catch
        try
            warndlg(message, titleText);
        catch
            warning('%s: %s', titleText, message);
        end
    end
end

function tf = validateAppDataLoaded(fig, requiredFields, actionName)
    if nargin < 2 || isempty(requiredFields)
        requiredFields = {'fs','time','allActiveData','remainingChannels', ...
            'episodeNames','segmentStartPoints','segmentEndPoints','numEpisodes'};
    end
    if nargin < 3 || isempty(actionName)
        actionName = 'This action';
    end
    tf = false;
    if isempty(fig) || ~isvalid(fig) || ~isstruct(fig.UserData)
        showMainAppAlert(fig, [actionName ' requires a recording.'], 'Recording Required');
        return;
    end
    missing = {};
    for k = 1:numel(requiredFields)
        fieldName = requiredFields{k};
        if ~isfield(fig.UserData, fieldName) || isempty(fig.UserData.(fieldName))
            missing{end+1} = fieldName; %#ok<AGROW>
        end
    end
    if ~isempty(missing)
        showMainAppAlert(fig, sprintf('%s requires a recording.\nMissing: %s', ...
            actionName, strjoin(missing, ', ')), 'Recording Required');
        return;
    end
    [ok, msg] = validateUserDataConsistency(fig);
    if ~ok
        showMainAppAlert(fig, sprintf('%s cannot continue because app data is inconsistent.\n\n%s', ...
            actionName, msg), 'Inconsistent Data');
        return;
    end
    tf = true;
end

function tf = validateReportCache(fig, requiredFields, actionName)
    if nargin < 2 || isempty(requiredFields)
        requiredFields = {'channelNames'};
    end
    if nargin < 3 || isempty(actionName)
        actionName = 'This action';
    end
    tf = false;
    if isempty(fig) || ~isvalid(fig) || ~isfield(fig.UserData, 'reportCache') || ...
            isempty(fig.UserData.reportCache)
        showMainAppAlert(fig, [actionName ' requires results. Run "Calculate SOLI" first.'], ...
            'Report data required');
        return;
    end
    cache = fig.UserData.reportCache;
    missing = {};
    for k = 1:numel(requiredFields)
        fieldName = requiredFields{k};
        if ~isfield(cache, fieldName) || isempty(cache.(fieldName))
            missing{end+1} = fieldName; %#ok<AGROW>
        end
    end
    if ~isempty(missing)
        showMainAppAlert(fig, sprintf('%s requires report fields: %s', ...
            actionName, strjoin(missing, ', ')), 'Report data required');
        return;
    end
    tf = true;
end

function [ok, msg] = validateUserDataConsistency(fig)
    ok = false;
    msg = '';
    if isempty(fig) || ~isvalid(fig) || ~isstruct(fig.UserData)
        msg = 'fig.UserData is unavailable.';
        return;
    end
    ud = fig.UserData;
    if isfield(ud, 'numEpisodes') && isfield(ud, 'episodeNames') && ...
            numel(ud.episodeNames) ~= ud.numEpisodes
        msg = 'numEpisodes and episodeNames length mismatch.';
        return;
    end
    if isfield(ud, 'segmentStartPoints') && isfield(ud, 'segmentEndPoints')
        if numel(ud.segmentStartPoints) ~= numel(ud.segmentEndPoints)
            msg = 'segmentStartPoints and segmentEndPoints length mismatch.';
            return;
        end
        if any(ud.segmentStartPoints < 1) || any(ud.segmentEndPoints < ud.segmentStartPoints)
            msg = 'Invalid segment start/end points.';
            return;
        end
    end
    if isfield(ud, 'allActiveData') && isfield(ud, 'episodeNames') && ...
            size(ud.allActiveData, 2) ~= numel(ud.episodeNames)
        msg = 'allActiveData episode dimension does not match episodeNames.';
        return;
    end
    if isfield(ud, 'remainingChannels') && isfield(ud, 'allActiveData') && ...
            size(ud.allActiveData, 1) ~= numel(ud.remainingChannels)
        msg = 'allActiveData channel dimension does not match remainingChannels.';
        return;
    end
    if isfield(ud, 'time') && isfield(ud, 'segmentEndPoints') && ...
            ~isempty(ud.segmentEndPoints) && ud.segmentEndPoints(end) > numel(ud.time)
        msg = 'segmentEndPoints exceeds the time vector length.';
        return;
    end
    ok = true;
end

function closeTAILORMainApp(fig)
    if isempty(fig) || ~isvalid(fig), return; end
    data = fig.UserData;
    cacheFields = {'reportCache'};
    for k = 1:numel(cacheFields)
        if isstruct(data) && isfield(data, cacheFields{k})
            data.(cacheFields{k}) = [];
        end
    end
    fig.UserData = data;
    delete(fig);
end

function openEdfCase(fig, files)
    assert(~isfield(fig.UserData,'numEpisodes') || ~fig.UserData.numEpisodes, ...
        'Open a new TAILOR window to load another case.');
    names = [];
    if nargin < 2
        [files,folder] = uigetfile('*.edf','Select all EDF files for one patient','MultiSelect','on');
        if isequal(files,0), return; end
        files = fullfile(folder,string(files));
        [folder,stem] = fileparts(files(1));
        if ~isfile(fullfile(folder,regexprep(stem,'_ieeg$','')+"_tailor_contacts.tsv"))
            h = edfinfo(files(1));
            labels = strip(regexprep(h.SignalLabels,'(?i)^EEG\s+|\s*-REF$',''));
            [idx,ok] = listdlg('ListString',cellstr(labels),'InitialValue',[], ...
                'PromptString','Select monopolar SEEG contacts (shaft name followed by contact number).');
            if ~ok, return; end
            names = labels(idx);
        end
    end
    state = tailorReadEdfCase(files,fig.UserData.par.powerSupplyNoiseF,names);
    ud = fig.UserData;
    fields = fieldnames(state);
    for k=1:numel(fields), ud.(fields{k})=state.(fields{k}); end
    fig.UserData = ud;
    refreshImportedPreview(fig);
end

function refreshImportedPreview(fig)
    dd = findobj(fig, 'Type', 'uidropdown');
    if ~isempty(dd)
        dd.Items = fig.UserData.pairChannels;
        dd.Value = fig.UserData.pairChannels{1};
        dd.Enable = 'on';
    end
    btnAs  = findobj(fig, 'Text', 'Waveforms');              if ~isempty(btnAs),  btnAs.Enable  = 'on'; end
    btnTFA = findobj(fig, 'Text', 'Time-Frequency Analysis'); if ~isempty(btnTFA), btnTFA.Enable = 'on'; end

    if isfield(fig.UserData, 'ax')
        for epi = 1:length(fig.UserData.ax)
            if isvalid(fig.UserData.ax{epi}), delete(fig.UserData.ax{epi}.Parent); end
        end
    end
    panelHeight = 120; maxVisibleEpisodes = 5;
    scrollPanelHeight = maxVisibleEpisodes * panelHeight;
    scrollPanel = uipanel(fig, 'Position', [50 30 600 scrollPanelHeight+20], 'Title', 'Episodes', 'Scrollable', 'on');
    ax = cell(1, fig.UserData.numEpisodes);
    for epi = 1:fig.UserData.numEpisodes
        panel = uipanel(scrollPanel, 'Position', [10 (fig.UserData.numEpisodes-epi)*panelHeight 580 panelHeight], 'Title', ['Episode ' num2str(epi)]);
        ax{epi} = uiaxes(panel, 'Position', [10 10 560 panelHeight-40]);
    end
    fig.UserData.ax = ax;

    initialChannel = 1;
    selectedChannel = fig.UserData.pairChannels{initialChannel};
    for epi = 1:fig.UserData.numEpisodes
        startPoint = fig.UserData.segmentStartPoints(epi);
        endPoint   = fig.UserData.segmentEndPoints(epi);
        episodeData= fig.UserData.allActiveData{initialChannel, epi};
        plot(ax{epi}, fig.UserData.time(startPoint:endPoint), episodeData);
        xlabel(ax{epi}, 'Time'); ylabel(ax{epi}, 'Amplitude');
        title(ax{epi}, ['Channel: ' selectedChannel ' Episode: ' fig.UserData.episodeNames{epi}]);
        grid(ax{epi}, 'on');
    end

    if ~isempty(dd), dd.ValueChangedFcn = @(src, event) updatePlot(fig); end
end

%% spike removal
%
%
% Use the moving SD of the absolute high-pass signal to identify transients.
function EEG_denoised = spikeRemovalLP(EEG_in, fs, thresholdSD)
    EEG_in = EEG_in(:);
    N = length(EEG_in);
    EEG_denoised = EEG_in;
    movWinSec = 1;

    cutoff = 1;     % 1 Hz
    order  = 4;
    Wn = cutoff / (fs/2);
    [b,a] = butter(order, Wn, 'high');
    EEG_hp = filtfilt(b, a, EEG_in);

    EEG_abs = abs(EEG_hp);

    movWinSamples = round(movWinSec * fs);
    localStd = movstd(EEG_abs, movWinSamples, 'Endpoints','fill');

    localThresh = thresholdSD * localStd;

    localThresh(isnan(localThresh)) = Inf;

    spikeMask = (EEG_abs > localThresh);

    spikeIdxAll = find(spikeMask);
    if isempty(spikeIdxAll), return; end

    gapPos = find(diff(spikeIdxAll) > 1);
    segStarts = [spikeIdxAll(1); spikeIdxAll(gapPos + 1)];
    segEnds   = [spikeIdxAll(gapPos);   spikeIdxAll(end)];

    FIXED_CLIP_VALUE = mean(localStd(~isnan(localStd))) + std(localStd(~isnan(localStd)));

    for iSeg = 1:length(segStarts)
        left_ = segStarts(iSeg);
        right_ = segEnds(iSeg);

        while (left_ > 1) && (EEG_abs(left_-1) > FIXED_CLIP_VALUE)
            left_ = left_ - 1;
        end
        while (right_ < N) && (EEG_abs(right_+1) > FIXED_CLIP_VALUE)
            right_ = right_ + 1;
        end

        xKnown = [left_-1; right_+1];
        xKnown = xKnown(xKnown >= 1 & xKnown <= N);
        if length(xKnown) < 2
            continue;
        end
        yKnown = EEG_denoised(xKnown);

        xInterp = (left_:right_)';
        yInterp = interp1(xKnown, yKnown, xInterp, 'pchip');

        EEG_denoised(xInterp) = yInterp;
    end
end

function updatePlot(fig)
    time = fig.UserData.time;
    allActiveData = fig.UserData.allActiveData;
    segmentStartPoints = fig.UserData.segmentStartPoints;
    segmentEndPoints = fig.UserData.segmentEndPoints;
    numEpisodes = fig.UserData.numEpisodes;
    ax = fig.UserData.ax;

    dd = findobj(fig, 'Type', 'uidropdown');
    selectedChannel = dd.Value;
    pairIdx = strcmp(fig.UserData.remainingChannels, selectedChannel);

    for epi = 1:numEpisodes
        startPoint = segmentStartPoints(epi);
        endPoint = segmentEndPoints(epi);
        episodeData = allActiveData{pairIdx, epi};
        plot(ax{epi}, time(startPoint:endPoint), episodeData);
        xlabel(ax{epi}, 'Time');
        ylabel(ax{epi}, 'Amplitude');
        title(ax{epi}, ['Channel: ' selectedChannel ' Episode: ' fig.UserData.episodeNames{epi}]);
        grid(ax{epi}, 'on');
    end
end
function showEliminateEpisodeDialog(fig)

    if isfield(fig.UserData, 'recoveryMode') && fig.UserData.recoveryMode && ...
       isfield(fig.UserData.finalState, 'deletedEpisodes') && ~isempty(fig.UserData.finalState.deletedEpisodes)
        deletedEpisodesList = fig.UserData.finalState.deletedEpisodes;
        applyEpisodeDeletion(fig, deletedEpisodesList);
        return;
    else
        dd = findobj(fig, 'Type', 'uidropdown');
        if isempty(dd) || isempty(dd.Items)
            uialert(fig, 'Load a recording before excluding episodes.', 'Error');
            return;
        end

        dlg = uifigure('Name', 'Exclude Episodes', 'Position', [100 100 350 240]);
        uilabel(dlg, 'Position', [20 205 295 22], 'Text', 'Select episodes to exclude:');
        scrollPanel = uipanel(dlg, 'Position', [20 50 310 150], 'Scrollable', 'on');
        cbItems = cell(fig.UserData.numEpisodes, 1);
        for i = 1:fig.UserData.numEpisodes
            cbItems{i} = uicheckbox(scrollPanel, 'Position', [10 fig.UserData.numEpisodes*25-(i*25) 290 22], 'Text', fig.UserData.episodeNames{i});
        end

        btnEliminate = uibutton(dlg, 'push', 'Position', [100 10 100 22], 'Text', 'Exclude');
        btnEliminate.ButtonPushedFcn = @(btn, event) eliminateSelectedEpisodes(cbItems, fig, dlg);
        btnCancel = uibutton(dlg, 'push', 'Position', [210 10 100 22], 'Text', 'Cancel');
        btnCancel.ButtonPushedFcn = @(btn, event) close(dlg);
    end
end

function eliminateSelectedEpisodes(cbItems, fig, dlg)
    if nargin < 3
        dlg = [];
    end

    selectedEpisodes = find(cellfun(@(x) x.Value, cbItems));

    if isempty(selectedEpisodes)
        if ~isempty(dlg) && isvalid(dlg)
            close(dlg);
        end
        return;
    end

    if numel(selectedEpisodes) == fig.UserData.numEpisodes
        uialert(dlg,'At least one episode must remain in the session.','Episode selection');
        return
    end
    fig.UserData.reportCache = [];
    if ~isfield(fig.UserData,'finalState') || ~isfield(fig.UserData.finalState,'deletedEpisodes')
        fig.UserData.finalState.deletedEpisodes = {};
    end
    for i = 1:length(selectedEpisodes)
        epiIdx = selectedEpisodes(i);
        episodeName = fig.UserData.episodeNames{epiIdx};
        fig.UserData.finalState.deletedEpisodes{end+1} = episodeName;
    end

    for i = length(selectedEpisodes):-1:1
        startPoint = fig.UserData.segmentStartPoints(selectedEpisodes(i));
        endPoint = fig.UserData.segmentEndPoints(selectedEpisodes(i));
        fig.UserData.time(startPoint:endPoint) = [];
    end

    segmentLengths = fig.UserData.segmentEndPoints - fig.UserData.segmentStartPoints + 1;
    shiftOffsets = zeros(1, fig.UserData.numEpisodes);
    shiftOffsets(selectedEpisodes) = segmentLengths(selectedEpisodes);
    cumulativeShifts = cumsum(shiftOffsets);
    fig.UserData.segmentStartPoints = fig.UserData.segmentStartPoints - cumulativeShifts;
    fig.UserData.segmentEndPoints = fig.UserData.segmentEndPoints - cumulativeShifts;
    fig.UserData.segmentStartPoints(selectedEpisodes) = [];
    fig.UserData.segmentEndPoints(selectedEpisodes) = [];
    fig.UserData.allActiveData(:, selectedEpisodes) = [];
    if isfield(fig.UserData,'rawData')
        fig.UserData.rawData(:, selectedEpisodes) = [];
    end
    fig.UserData.episodeNames(selectedEpisodes) = [];
    if isfield(fig.UserData,'episodeFileMap')
        fig.UserData.episodeFileMap(selectedEpisodes) = [];
    end
    if isfield(fig.UserData,'edfFiles')
        fig.UserData.edfFiles(selectedEpisodes) = [];
        fig.UserData.edfPairCounts(selectedEpisodes) = [];
    end
    fig.UserData.numEpisodes = fig.UserData.numEpisodes - length(selectedEpisodes);

    for i = length(selectedEpisodes):-1:1
        delete(fig.UserData.ax{selectedEpisodes(i)}.Parent);
    end
    fig.UserData.ax(selectedEpisodes) = [];

    panelHeight = 120;
    for epi = 1:fig.UserData.numEpisodes
        set(fig.UserData.ax{epi}.Parent, 'Position', [10 (fig.UserData.numEpisodes-epi)*panelHeight 580 panelHeight]);
    end

    if isfield(fig.UserData.finalState,'loadedFileNames') && isfield(fig.UserData,'episodeFileMap')
        allFileIndices = 1:length(fig.UserData.finalState.loadedFileNames);
        if ~isfield(fig.UserData.finalState, 'deletedFiles')
            fig.UserData.finalState.deletedFiles = {};
        end

        if fig.UserData.numEpisodes > 0
            remainingFileIndices = unique(fig.UserData.episodeFileMap(1:fig.UserData.numEpisodes));
        else
            remainingFileIndices = [];
        end

        for fIndex = allFileIndices
            if ~ismember(fIndex, remainingFileIndices)
                fileName = fig.UserData.finalState.loadedFileNames{fIndex};
                if ~ismember(fileName, fig.UserData.finalState.deletedFiles)
                    fig.UserData.finalState.deletedFiles{end+1} = fileName;
                end
            end
        end
    end
    if ~isempty(dlg) && isvalid(dlg)
        close(dlg);
    end
end
function saveLogAs(fig)
    if ~isfield(fig.UserData, 'finalState')
        showMainAppAlert(fig, 'There is no log to save.', 'Info');
        return;
    end

    [file, p] = uiputfile('*.mat', 'Save Log As');
    if isequal(file,0)
        disp('Save canceled.');
        return;
    end

    finalState = fig.UserData.finalState;
    if isfield(fig.UserData, 'par') && ~isempty(fig.UserData.par) && isstruct(fig.UserData.par)
        finalState.par = fig.UserData.par;
    end

    try
        finalState = prepareFinalStateForSave(finalState, fig.UserData, ...
            struct('tailorVersion', 'TAILOR 1.0.0'));
        saveFinalStateAtomic(fullfile(p,file), finalState);
        disp(['Log saved: ', fullfile(p,file)]);
        fig.UserData.currentLogFile = fullfile(p,file);
    catch ME
        try
            showMainAppAlert(fig, ['Could not save the log.' newline mainAppErrorText(ME)], 'Save Error');
        catch
            warning('Save Error: %s', mainAppErrorText(ME));
        end
    end
end

% Load State
function openLog(fig, par, logFullPath)
    if isfield(fig.UserData, 'currentLogFile') && ~isempty(fig.UserData.currentLogFile)
        choice = uiconfirm(fig, ...
            ['The log file "' fig.UserData.currentLogFile '" is currently loaded. ' ...
             'Overwrite it with the current session before opening another log?'], ...
            'Overwrite Current Log?', ...
            'Options', {'Yes','No','Cancel'}, ...
            'DefaultOption', 1, 'CancelOption', 3);

        switch choice
            case 'Yes'
                if isfield(fig.UserData, 'finalState')
                    try
                        finalState = fig.UserData.finalState;
                        if isfield(fig.UserData, 'par') && isstruct(fig.UserData.par)
                            finalState.par = fig.UserData.par;
                        end
                        finalState = prepareFinalStateForSave(finalState, fig.UserData, ...
                            struct('tailorVersion', 'TAILOR 1.0.0'));
                        saveFinalStateAtomic(fig.UserData.currentLogFile, finalState);
                        disp(['Log updated: ', fig.UserData.currentLogFile]);
                    catch ME
                        safeAlert(fig, ['Could not update the current log.' newline msgText(ME)], 'Save Error');
                        return;
                    end
                else
                    safeAlert(fig, 'There is no log to save.', 'Save Error');
                    return;
                end
            case 'No'
                % Keep the current GUI intact until the new log has been validated.
            case 'Cancel'
                disp('Opening the log was canceled.');
                return;
        end
    end

    if nargin < 3
    [logFile, logPath] = uigetfile('*.mat', 'Open TAILOR Log');
    if isequal(logFile,0)
        disp('Log selection canceled.');
        return;
    end
    logFullPath = fullfile(logPath, logFile);
    else
        logPath = fileparts(logFullPath);
    end

    try
        S = load(logFullPath, 'finalState');
    catch ME
        safeAlert(fig, ['Failed to read the selected log.' newline msgText(ME)], 'Cannot Open Log');
        return;
    end
    if ~isfield(S, 'finalState')
        errordlg('The selected file does not contain a TAILOR session.', 'Error');
        return;
    end
    if ~isstruct(S.finalState)
        safeAlert(fig, 'The saved session has an invalid format.', 'Cannot Open Log');
        return;
    end
    persistenceOptions = struct('schemaVersion', 1, ...
        'tailorVersion', 'TAILOR 1.0.0');
    [FS, migrationDiagnostics] = migrateFinalState(S.finalState, persistenceOptions);
    restoreDiagnostics = struct();
    restoreDiagnostics.migration = migrationDiagnostics;

    if isfield(fig.UserData,'par') && isstruct(fig.UserData.par)
        basePar = fig.UserData.par;
    elseif nargin >= 2 && ~isempty(par) && isstruct(par)
        basePar = par;
    else
        safeAlert(fig, 'The session cannot be restored because the parameter settings are missing.', 'Cannot Open Log');
        return;
    end

    logPar = struct();
    if isfield(FS,'par') && isstruct(FS.par)
        logPar = normalizeLegacyParFields(FS.par);
    end

    % Restore only supported settings from the saved log.
    allowed = [fieldnames(basePar); {'AF_baselineSec'; 'importReaderBackend'}];
    logPar = rmfield(logPar, setdiff(fieldnames(logPar),allowed));
    parToUse = overlayFromLog(basePar, logPar);
    parToUse = applyEvaluationParameterLocks(parToUse);

    FS.par = parToUse;

    exePath = fileparts(mfilename('fullpath'));
    baseDirs = { ...
        exePath, ...
        fullfile(exePath,'patientdata'), ...
        logPath, ...
        pwd ...
    };
    if isfield(FS,'loadedFileNames') && ~isempty(FS.loadedFileNames)
        savedAbs = FS.loadedFileNames;
    else
        savedAbs = {};
    end
    if isfield(FS,'loadedFileNamesRel') && ~isempty(FS.loadedFileNamesRel)
        savedRel = FS.loadedFileNamesRel;
    else
        savedRel = {};
    end

    [resolvedAbs, resolvedRel, pathDiagnostics] = ...
        resolveFinalStateSourceFiles(savedAbs, savedRel, baseDirs);
    restoreDiagnostics.pathResolution = pathDiagnostics;

    missingMask = cellfun(@(p) isempty(p) || ~isfile(p), resolvedAbs);
    if any(missingMask)
        missingList = resolvedAbs(missingMask);
        missingList(cellfun('isempty', missingList)) = {'(empty source path)'};
        warnList = strjoin(missingList, newline);
        safeAlert(fig, ['Cannot restore this log because source files were not found.' ...
            newline newline warnList newline newline ...
            'Place the original recordings beside the log or in the application patientdata folder.'], ...
            'Cannot Open Log');
        return;
    end
    if isempty(resolvedAbs)
        safeAlert(fig, 'The selected log does not contain source recording paths.', 'Cannot Open Log');
        return;
    end

    FS.loadedFileNames    = resolvedAbs;
    FS.loadedFileNamesRel = resolvedRel;
    FS.par                = parToUse;

    restoreDiagnostics.validation = validateFinalStateForRestore(FS, ...
        struct('requireExistingSourceFiles', true));
    if ~restoreDiagnostics.validation.valid
        fig.UserData.restoreDiagnostics = restoreDiagnostics;
        safeAlert(fig, strjoin(cellstr(restoreDiagnostics.validation.errors), newline), ...
            'Cannot Open Log');
        return;
    end

    % Keep resolved paths in memory until the user explicitly saves.
    isEdf = all(endsWith(string(resolvedAbs),'.edf','IgnoreCase',true));
    if ~isEdf
        % The public release reads EDF only. Legacy Nicolet sessions are not restored.
        safeAlert(fig, ['This log refers to recordings that are not EDF files.' newline ...
            'This release restores sessions based on EDF recordings only.'], 'Cannot Open Log');
        return;
    end
    if isEdf
        edfState = tailorReadEdfCase(resolvedAbs,parToUse.powerSupplyNoiseF,[]);
        if isfield(FS,'edfPairNames')
            assert(isequal(string(FS.edfPairNames(:)),string(edfState.pairChannels(:))), ...
                'Saved channel names do not match the EDF montage.');
        end
    end
    resetGUI(fig);
    fig.UserData.par = parToUse;
    fig.UserData.finalState   = FS;
    fig.UserData.restoreDiagnostics = restoreDiagnostics;
    if isfield(FS, 'readerBackend') && ~isempty(FS.readerBackend) && ...
            ~strcmpi(char(string(FS.readerBackend)), 'unknown')
        fig.UserData.importReaderBackend = char(string(FS.readerBackend));
    end
    fig.UserData.recoveryMode = true;
    fig.UserData.currentLogFile = logFullPath;

    try
        if isEdf
            ud = fig.UserData;
            for field = string(fieldnames(edfState)).'
                ud.(field) = edfState.(field);
            end
            ud.par = parToUse;
            fig.UserData = ud;
            refreshImportedPreview(fig);
            fig.UserData.episodeFileMap = 1:edfState.numEpisodes;
            set(findobj(fig,'Text','Save Log'),'Enable','on');
        end
    catch ME
        safeAlert(fig, ['Failed to reopen source files.' newline msgText(ME)], 'Log Restore Warning');
        fig.UserData.recoveryMode = false;
        return;
    end
    [restoreOk, restoreMsg] = validateUserDataConsistency(fig);
    if ~restoreOk || (~isEdf && (~isfield(fig.UserData, 'data') || isempty(fig.UserData.data)))
        if isempty(restoreMsg), restoreMsg = 'No EEG data were restored.'; end
        safeAlert(fig, ['The log could not be restored completely.' newline restoreMsg], 'Cannot Open Log');
        fig.UserData.recoveryMode = false;
        return;
    end

    try
        if isfield(FS, 'deletedEpisodes') && ~isempty(FS.deletedEpisodes)
            applyEpisodeDeletion(fig, FS.deletedEpisodes);
        end
        if isfield(FS, 'deletedChannels') && ~isempty(FS.deletedChannels)
            applyChannelDeletion(fig, FS.deletedChannels);
        end
        if isfield(FS, 'editedChannels') && ~isempty(FS.editedChannels)
            applyChannelNameEditing(fig, FS.editedChannels);
        end
        if isfield(FS, 'deletedAsEpisodeChannels') && ~isempty(FS.deletedAsEpisodeChannels)
            applyChannelDataElimination(fig, FS.deletedAsEpisodeChannels);
        end
        if isfield(FS, 'usedChannels'),  fig.UserData.usedChannels = FS.usedChannels; end

        if isfield(FS, 'savedAppState') && isstruct(FS.savedAppState)
            snapshotDiagnostics = applySavedAppStateMenuSnapshot(fig, FS.savedAppState);
            restoreDiagnostics.savedAppState = snapshotDiagnostics;
            restoreDiagnostics.savedAppStateComparison = ...
                compareSavedAppStateToUserData(FS.savedAppState, fig.UserData);
            fig.UserData.restoreDiagnostics = restoreDiagnostics;
            if ~isempty(restoreDiagnostics.savedAppStateComparison.mismatchedFields)
                warning('TAILOR:RestoreSnapshotMismatch', ...
                    'Restored state differs in: %s', strjoin(cellstr( ...
                    restoreDiagnostics.savedAppStateComparison.mismatchedFields), ', '));
            end
        end
    catch ME
        warning('Could not apply all saved settings: %s', msgText(ME));
    end

    fig.UserData.currentLogFile = logFullPath;
    safeAlert(fig, 'Session restored from the log.', 'Info');
    fig.UserData.recoveryMode = false;

    function txt = msgText(ex)
        try
            if isa(ex,'MException')
                txt = getReport(ex,'basic','hyperlinks','off');
            else
                txt = char(string(ex));
            end
        catch
            txt = 'Unknown error.';
        end
    end

    function safeAlert(parent, msg, title)
        try
            uialert(parent, msg, title);
        catch
            try
                warndlg(msg, title);
            catch
                warning('%s: %s', title, msg);
            end
        end
    end
end

function resetGUI(fig)
    if isfield(fig.UserData, 'ax') && ~isempty(fig.UserData.ax)
        for epi = 1:length(fig.UserData.ax)
            if isvalid(fig.UserData.ax{epi}) && isvalid(fig.UserData.ax{epi}.Parent)
                delete(fig.UserData.ax{epi}.Parent);
            end
        end
    end
    fig.UserData = struct('par',fig.UserData.par);
    attachViewerActions(fig);

    panelHeight = 120;
    ax = cell(1, 1);
    panel = uipanel(fig, 'Position', [50 530 600 panelHeight], 'Title', 'Episode 1');
    ax{1} = uiaxes(panel, 'Position', [10 10 580 panelHeight-40]);
    fig.UserData.ax = ax;

    dd = findobj(fig, 'Type', 'uidropdown');
    if ~isempty(dd)
        dd.Items = {};
        
        dd.Enable = 'off';
    end

    btnAs = findobj(fig, 'Text', 'Waveforms');
    if ~isempty(btnAs), btnAs.Enable = 'off'; end
    btnTFA = findobj(fig, 'Text', 'Time-Frequency Analysis');
    if ~isempty(btnTFA), btnTFA.Enable = 'off'; end
end

function applyEpisodeDeletion(fig, deletedEpisodesList)
    for i = 1:length(deletedEpisodesList)
        episodeName = deletedEpisodesList{i};
        epi = resolveEpisodeIndexForRestore(fig.UserData.episodeNames, episodeName);
        if ~isempty(epi)
            removeSingleEpisode(fig, epi);
        end
    end
end

function applyChannelDeletion(fig, deletedChannelsList)
    keepIndices = ~ismember(fig.UserData.remainingChannels, deletedChannelsList);
    fig.UserData.allActiveData    = fig.UserData.allActiveData(keepIndices, :);
    fig.UserData.remainingChannels= fig.UserData.remainingChannels(keepIndices);
    fig.UserData.pairChannels     = fig.UserData.remainingChannels;

    dd = findobj(fig, 'Type', 'uidropdown');
    if ~isempty(dd)
        dd.Items = fig.UserData.remainingChannels;
        if ~isempty(fig.UserData.remainingChannels)
            dd.Value = fig.UserData.remainingChannels{1};
        else
            dd.Value = '';
            dd.Enable = 'off';
        end
    end
end

function applyChannelDataElimination(fig, deletedAsEpisodeChannelsList)
    for i = 1:length(deletedAsEpisodeChannelsList)
        cinfo  = deletedAsEpisodeChannelsList{i};
        chanIdx = [];
        epiIdx = [];
        if isfield(cinfo, 'channelIndexAtSave') && ...
                isscalar(cinfo.channelIndexAtSave) && ...
                cinfo.channelIndexAtSave >= 1 && ...
                cinfo.channelIndexAtSave <= numel(fig.UserData.remainingChannels)
            chanIdx = cinfo.channelIndexAtSave;
        end
        if isfield(cinfo, 'episodeIndexAtSave') && ...
                isscalar(cinfo.episodeIndexAtSave) && ...
                cinfo.episodeIndexAtSave >= 1 && ...
                cinfo.episodeIndexAtSave <= numel(fig.UserData.episodeNames)
            epiIdx = cinfo.episodeIndexAtSave;
        end
        if isempty(chanIdx) && isfield(cinfo, 'channel')
            chanIdx = find(strcmp(fig.UserData.remainingChannels, cinfo.channel), 1);
        end
        if isempty(epiIdx) && isfield(cinfo, 'episode')
            epiIdx = resolveEpisodeIndexForRestore(fig.UserData.episodeNames, cinfo.episode);
        end
        if ~isempty(chanIdx) && ~isempty(epiIdx)
            fig.UserData.allActiveData{chanIdx, epiIdx} = zeros(size(fig.UserData.allActiveData{chanIdx, epiIdx}));
        end
    end
end

function epiIdx = resolveEpisodeIndexForRestore(currentEpisodeNames, savedEpisodeName)
    epiIdx = find(strcmp(currentEpisodeNames, savedEpisodeName), 1, 'first');
    if ~isempty(epiIdx)
        return;
    end

    savedToken = regexp(char(string(savedEpisodeName)), '^SZ0*(\d+)', 'tokens', 'once');
    if isempty(savedToken)
        return;
    end
    savedNumber = str2double(savedToken{1});
    currentNumbers = NaN(size(currentEpisodeNames));
    for k = 1:numel(currentEpisodeNames)
        token = regexp(char(string(currentEpisodeNames{k})), '^SZ0*(\d+)', 'tokens', 'once');
        if ~isempty(token)
            currentNumbers(k) = str2double(token{1});
        end
    end
    candidates = find(currentNumbers == savedNumber);
    if numel(candidates) == 1
        epiIdx = candidates;
        warning('TAILOR:LegacyEpisodeNameMatchedByNumber', ...
            'Restored legacy episode "%s" as "%s" using SZ number %d.', ...
            char(string(savedEpisodeName)), currentEpisodeNames{epiIdx}, savedNumber);
    end
end

function applyChannelNameEditing(fig, editedChannelsList)
    for i = 1:length(editedChannelsList)
        oldName = editedChannelsList{i}.oldName;
        newName = editedChannelsList{i}.newName;
        idx = find(strcmp(fig.UserData.remainingChannels, oldName));
        if ~isempty(idx)
            fig.UserData.remainingChannels{idx} = newName;
        end
    end
    fig.UserData.pairChannels = fig.UserData.remainingChannels;

    dd = findobj(fig, 'Type', 'uidropdown');
    if ~isempty(dd)
        dd.Items = fig.UserData.pairChannels;
        if ~isempty(fig.UserData.pairChannels)
            dd.Value = fig.UserData.pairChannels{1};
        else
            dd.Value = '';
        end
    end
end

function removeSingleEpisode(fig, epiIdx)
    startPoint = fig.UserData.segmentStartPoints(epiIdx);
    endPoint   = fig.UserData.segmentEndPoints(epiIdx);
    fig.UserData.time(startPoint:endPoint) = [];

    segmentLengths = fig.UserData.segmentEndPoints - fig.UserData.segmentStartPoints + 1;
    shiftOffsets = zeros(1, fig.UserData.numEpisodes);
    shiftOffsets(epiIdx) = segmentLengths(epiIdx);
    cumulativeShifts = cumsum(shiftOffsets);
    fig.UserData.segmentStartPoints = fig.UserData.segmentStartPoints - cumulativeShifts;
    fig.UserData.segmentEndPoints   = fig.UserData.segmentEndPoints   - cumulativeShifts;
    fig.UserData.segmentStartPoints(epiIdx) = [];
    fig.UserData.segmentEndPoints(epiIdx)   = [];
    fig.UserData.allActiveData(:, epiIdx)   = [];
    fig.UserData.episodeNames(epiIdx)       = [];
    fig.UserData.episodeFileMap(epiIdx)     = [];
    fig.UserData.numEpisodes = fig.UserData.numEpisodes - 1;

    delete(fig.UserData.ax{epiIdx}.Parent);
    fig.UserData.ax(epiIdx) = [];

    panelHeight = 120;
    for epi = 1:fig.UserData.numEpisodes
        set(fig.UserData.ax{epi}.Parent, 'Position', [10 (fig.UserData.numEpisodes-epi)*panelHeight 580 panelHeight]);
    end

    allFileIndices = 1:length(fig.UserData.finalState.loadedFileNames);
    if ~isfield(fig.UserData.finalState, 'deletedFiles')
        fig.UserData.finalState.deletedFiles = {};
    end
    if fig.UserData.numEpisodes > 0
        remainingFileIndices = unique(fig.UserData.episodeFileMap(1:fig.UserData.numEpisodes));
    else
        remainingFileIndices = [];
    end
    for fIndex = allFileIndices
        if ~ismember(fIndex, remainingFileIndices)
            fileName = fig.UserData.finalState.loadedFileNames{fIndex};
            if ~ismember(fileName, fig.UserData.finalState.deletedFiles)
                fig.UserData.finalState.deletedFiles{end+1} = fileName;
            end
        end
    end
end

function out = normalizeLegacyParFields(in)
    out = in;
    if isfield(out,'omitLowPHmaxEI_mode') && ~isfield(out,'omitLowPHmax_mode')
        out.omitLowPHmax_mode = out.omitLowPHmaxEI_mode;
    end
end

function dst = overlayFromLog(dst, src)
    if ~isstruct(src), return; end
    fn = fieldnames(src);
    for i = 1:numel(fn)
        k = fn{i};
        if isstruct(src.(k))
            if ~isfield(dst,k) || ~isstruct(dst.(k))
                dst.(k) = src.(k);
            else
                dst.(k) = overlayFromLog(dst.(k), src.(k));
            end
        else
            dst.(k) = src.(k);
        end
    end
end

%% report
%
function createReportFromCacheCSVIfReady(fig)
    if validateReportCache(fig, {'channelNames'}, 'File > Create Report')
        createReportFromCacheCSV(fig);
    end
end

function createReportFromCacheCSV(fig,outCsv)
% Channel summaries include TF, AF and SOLI.
% Compute absolute onset times at export when start times are available.
%
% Output: single CSV chosen by user.

    %===================== Sanity checks =====================
    if ~isfield(fig.UserData,'reportCache') || isempty(fig.UserData.reportCache)
        try uialert(fig,'Please run "Calculate SOLI" first.','Create Report'); catch, end
        return;
    end
    R  = fig.UserData.reportCache;
    FS = struct();
    if isfield(fig.UserData,'finalState') && ~isempty(fig.UserData.finalState)
        FS = fig.UserData.finalState;
    end

    %===================== Dialog ============================
    interactive = nargin < 2;
    if interactive
        [fname, fpath] = uiputfile('*.csv','Save Report as CSV','Report.csv');
        if isequal(fname,0), disp('Create Report canceled.'); return; end
        outCsv = fullfile(fpath,fname);
    end

    %===================== Basic handles =====================
    episodeNames = cellstr(getOr(R,'episodeNames',{}));
    channelNames = cellstr(getOr(R,'channelNames',{}));
    onsetSecMat  = getOr(R,'onsetTimesSec',[]);      % [E x C] onset (sec from episode start)
    epiOnsetSec  = getOr(R,'episodeOnsetSec',[]);    % [1 x E] minimum onset per episode (sec)
    medianTD     = getOr(R,'medianTimeDiff',[]);
    TF           = getOr(R,'TF',[]);
    medianAF     = getOr(R,'medianAF',[]);
    EI_values    = getOr(R,'SOLI_values',getOr(R,'EI_values',[]));
    patientSOLI = getOr(R,'SOLI_normalized',getOr(R,'EI_normalized',[]));
    PE      = getOr(R, 'perEpisode', struct());
    TD_used = getOr(PE, 'TimeDiffs_used', []);   % [E x C]
    AF_used = getOr(PE, 'AF_used',   []);   % [E x C]
    EI_norm = getOr(PE, 'SOLI_norm', getOr(PE, 'EI_norm', []));   % [E x C]
    fsVal        = getOr(R,'fs',NaN);
    par          = getOr(R,'par',struct());
    %===================== Compute absolute episode onset datetimes =====================
    % Try to compute absolute clock times of episode starts, then add epiOnsetSec
    % Base per-episode datetime:
    absEpisodeBase = NaT(1, numel(episodeNames));     % episode start absolute datetime
    absOnsetList   = NaT(1, numel(episodeNames));     % episode onset (absolute)

    tvec = getOr(fig.UserData,'time',[]);
    ssp  = getOr(fig.UserData,'segmentStartPoints',[]);
    if ~isempty(tvec) && ~isempty(ssp)
        % Find a plausible recording start datetime (if needed)
        recStart = NaT;
        cand = {};
        cand{end+1} = getOr(fig.UserData,'startDateTime',[]);
        cand{end+1} = getOr(fig.UserData,'recordingStartTime',[]);
        cand{end+1} = getOr(FS,'startDateTime',[]);
        cand{end+1} = getOr(FS,'recordingStartTime',[]);
        for ii=1:numel(cand)
            v = cand{ii};
            if isdatetime(v) && ~isnat(v), recStart = v; break; end
            if ischar(v) || (isstring(v)&&isscalar(v))
                try
                    recStart = datetime(char(string(v)),'InputFormat','yyyy-MM-dd HH:mm:ss.SSS');
                catch
                    try recStart = datetime(char(string(v))); catch, end
                end
                if ~isnat(recStart), break; end
            elseif isnumeric(v) && isscalar(v)
                try recStart = datetime(v,'ConvertFrom','datenum'); catch, end
                if ~isnat(recStart), break; end
            end
        end

        for e = 1:numel(episodeNames)
            base = NaT;
            if isdatetime(tvec)
                base = tvec(ssp(e));
            elseif isduration(tvec)
                if ~isnat(recStart)
                    base = recStart + tvec(ssp(e));
                end
            elseif isnumeric(tvec)
                if ~isnat(recStart)
                    base = recStart + seconds(tvec(ssp(e)));
                end
            end
            absEpisodeBase(e) = base;

            v = NaN;
            if e<=numel(epiOnsetSec), v = epiOnsetSec(e); end
            if isfinite(v) && ~isnat(base)
                absOnsetList(e) = base + seconds(v);
            end
        end
    end

    %===================== Build CSV =========================
    C = {};
    % Timestamps
    C = addRow(C, {'Report Exported',''});
    C = addRow(C, {'Reported time',      getText(getOr(R,'generatedAt',''))});
    C = addRow(C, {'Sampling Rate (Hz)',     fmt3(fsVal)});
    C = addGap(C);

    %-------------------------------- Parameters (subset: 1-level + major substructs)
    C = addRow(C, {'Parameters (subset)',''});
    fn = fieldnames(par);
    for i=1:numel(fn)
        f = fn{i}; v = par.(f);
        if isstruct(v)
            subfn = fieldnames(v);
            for j=1:numel(subfn)
                sf = subfn{j};
                C = addRow(C, {sprintf('par.%s.%s',f,sf), getText(v.(sf))});
            end
        else
            C = addRow(C, {sprintf('par.%s',f), getText(v)});
        end
    end
    C = addGap(C);

    %-------------------------------- Episodes (elapsed + absolute)
    C = addRow(C, {'Onset Times',''});
    C = addRow(C, {'Episode','Absolute (HH:MM:SS.FFF)','Elapsed (s)'});
    for e=1:numel(episodeNames)
        el = NaN; if e<=numel(epiOnsetSec), el=epiOnsetSec(e); end
        absstr = '';
        if ~isnat(absOnsetList(e))
            absstr = datestr(absOnsetList(e),'HH:MM:SS.FFF');
        end
        C = addRow(C, {char(episodeNames{e}), absstr, fmt3(el)});
    end
    C = addGap(C);

    %-------------------------------- Per-episode × channel onset (elapsed)
    if ~isempty(onsetSecMat)
        C = addRow(C, {'OnsetTimes per Episode × Channel (Elapsed MM:SS.FFF)',''});
        C = addRow(C, [{'Episode'}, channelNames(:)']);
        for e=1:size(onsetSecMat,1)
            row = cell(1, numel(channelNames)+1); row{1} = char(episodeNames{e});
            for c=1:numel(channelNames)
                v = onsetSecMat(e,c);
                row{1+c} = sec2mmssfff(v);
            end
            C = addRow(C, row);
        end
        C = addGap(C);
    end

    %-------------------------------- Per-episode × channel onset (absolute)
    if ~isempty(onsetSecMat)
        C = addRow(C, {'OnsetTimes per Episode × Channel (Absolute HH:MM:SS.FFF)',''});
        C = addRow(C, [{'Episode'}, channelNames(:)']);
        for e = 1:size(onsetSecMat,1)
            row = cell(1, numel(channelNames)+1);
            row{1} = char(episodeNames{e});
            baseDT = NaT;
            if e <= numel(absEpisodeBase)
                baseDT = absEpisodeBase(e);
            end
            for c = 1:numel(channelNames)
                v = onsetSecMat(e,c);
                if isfinite(v) && ~isnat(baseDT)
                    row{1+c} = datestr(baseDT + seconds(v), 'HH:MM:SS.FFF');
                else
                    row{1+c} = NaN;
                end
            end
            C = addRow(C, row);
        end
        C = addGap(C);
    end

    %-------------------------------- Channels: TF / AF / SOLI
    C = addRow(C, {'Channel-wide Analysis (median)',''});
    C = addRow(C, {'Channel','Median_TimeDiff_sec','TimeFactor_TF','Median_AmplitudeFactor_AF','SeizureOnsetLikelihoodIndex_SOLI','SOLI_normalized'});
    nCh = numel(channelNames);
    for i=1:nCh
        td = get1(medianTD,i);
        tf = get1(TF,i);
        af = get1(medianAF,i);
        ei = get1(EI_values,i);
        en = get1(patientSOLI,i);
        C = addRow(C, {char(channelNames{i}), fmt3(td), fmt3(tf), fmt3(af), fmt3(ei), fmt3(en)});
    end
    C = addGap(C);

    %-------------------------------- Per-episode delays and AF values. Only SOLI is normalized to 0–1 within each episode.
    if ~isempty(TD_used) && ~isempty(AF_used) && ~isempty(EI_norm)
        [Erows, Ccols] = size(TD_used);
        ok = (Erows == numel(episodeNames)) && (Ccols == numel(channelNames)) ...
             && isequal(size(AF_used), [Erows, Ccols]) ...
             && isequal(size(EI_norm), [Erows, Ccols]);

        C = addRow(C, {'Per-episode TimeDiffs/AF/SOLI (adopted; SOLI normalized per episode to 0–1)',''});

        if ok
            hdr = cell(1, 1 + 3*numel(episodeNames)); hdr{1} = 'Channel';
            for ie = 1:numel(episodeNames)
                ep = char(episodeNames{ie});
                ep = regexprep(ep,'\s+','_'); ep = regexprep(ep,'[^A-Za-z0-9_]+','');
                base = 1 + (ie-1)*3;
                hdr{base+1} = sprintf('%s_TimeDiff(s)', ep);
                hdr{base+2} = sprintf('%s_AF',         ep);
                hdr{base+3} = sprintf('%s_SOLI(0-1)',  ep);
            end
            C = addRow(C, hdr);

            for ic = 1:numel(channelNames)
                row = cell(1, 1 + 3*numel(episodeNames));
                row{1} = char(channelNames{ic});
                for ie = 1:numel(episodeNames)
                    base = 1 + (ie-1)*3;
                    row{base+1} = fmt3(TD_used(ie, ic));   % Δt(s)
                    row{base+2} = fmt3(AF_used(ie, ic));   % AF
                    row{base+3} = fmt3(EI_norm(ie, ic));   % SOLI (0–1)
                end
                C = addRow(C, row);
            end
            C = addGap(C);
        else
            C = addRow(C, {'none',''}); C = addGap(C);
        end
    else
        C = addRow(C, {'Per-episode TimeDiffs/AF/SOLI (adopted; SOLI normalized per episode to 0–1)',''});
        C = addRow(C, {'none',''}); C = addGap(C);
    end

    C = addRow(C, {'Log (finalState dump)',''});

    % Report the final folder and file name for each recording.
    if isfield(FS,'loadedFileNames') && ~isempty(FS.loadedFileNames)
        C = addRow(C, {'Loaded Files',''});
        L = FS.loadedFileNames; if ~iscell(L), L = {L}; end
        C = addRow(C, {'#','trim(lastFolder/file)'});
        for i=1:numel(L)
            p = getText(L{i});
            [pp,fn,ex] = fileparts(p); [~,lastFolder] = fileparts(pp);
            trimmed = strjoin({lastFolder,[fn ex]}, filesep);
            C = addRow(C, {sprintf('#%d',i), trimmed});
        end
        C = addGap(C);
    end

    % Used channels: cell-of-logical OR logical array
    usedChannels = getOr(FS,'usedChannels',getOr(fig.UserData,'usedChannels',[]));

    if ~isempty(usedChannels)
        C = addRow(C, {'Used Channels',''});
        nPhys = getNumPhys(par);

        hdr = cell(1, 2+nPhys); hdr{1}='Electrode'; hdr{2}='SelectedNum';
        for k=1:nPhys, hdr{2+k}=sprintf('Ch%d',k); end
        C = addRow(C, hdr);

        if iscell(usedChannels)
            % Read one channel mask per cell.
            nElec = numel(usedChannels);
            for e = 1:nElec
                row = false(1,nPhys);
                v = usedChannels{e};
                if ~isempty(v)
                    v = logical(v(:).');
                    m = min(numel(v), nPhys);
                    row(1,1:m) = v(1:m);
                end
                cnt = sum(row);
                out = cell(1, 2+nPhys); out{1}=sprintf('E%d',e); out{2}=fmt3(cnt);
                for k=1:nPhys, out{2+k}=sprintf('%d', row(k)); end
                C = addRow(C, out);
            end

        elseif islogical(usedChannels)
            % Read channel masks from a logical array.
            U = usedChannels;
            if isvector(U)
                M = U(:).';
            else
                if size(U,2) == nPhys
                    M = U;
                elseif size(U,1) == nPhys
                    M = U.';
                else
                    M = U;
                    if size(M,2) > nPhys, M = M(:,1:nPhys); end
                    if size(M,2) < nPhys, M = [M, false(size(M,1), nPhys-size(M,2))]; end
                end
            end

            nElec = size(M,1);
            for e = 1:nElec
                row = false(1,nPhys);
                v = M(e,:);
                m = min(numel(v), nPhys);
                row(1,1:m) = v(1:m);
                cnt = sum(row);
                out = cell(1, 2+nPhys); out{1}=sprintf('E%d',e); out{2}=fmt3(cnt);
                for k=1:nPhys, out{2+k}=sprintf('%d', row(k)); end
                C = addRow(C, out);
            end

        else
            error('usedChannels must be a cell array or a logical array.');
        end

        C = addGap(C);
    end

    %-------------------------------- Common edit/delete fields (always show; 'none' when empty)
    namedLists = {'deletedEpisodes','deletedChannels','deletedAsEpisodeChannels','editedChannels','pairChannels'};
    for k = 1:numel(namedLists)
        fld = namedLists{k};
        C = addRow(C, {fld, ''});

        if ~isfield(FS, fld) || isempty(FS.(fld))
            C = addRow(C, {'none', ''});
            C = addGap(C);
            continue;
        end

        val = FS.(fld);

        if iscell(val)
            if isempty(val)
                C = addRow(C, {'none',''});

            elseif all(cellfun(@(x) isstruct(x) && numel(x)==1, val))
                fns = {};
                for i = 1:numel(val)
                    ff = fieldnames(val{i});
                    for j = 1:numel(ff)
                        if ~ismember(ff{j}, fns)
                            fns{end+1} = ff{j}; %#ok<AGROW>
                        end
                    end
                end
                C = addRow(C, [{'#'}, fns]);

                for i = 1:numel(val)
                    rr = cell(1, numel(fns)+1);
                    rr{1} = sprintf('#%d', i);
                    for j = 1:numel(fns)
                        if isfield(val{i}, fns{j})
                            rr{1+j} = getText(val{i}.(fns{j}));
                        else
                            rr{1+j} = '';
                        end
                    end
                    C = addRow(C, rr);
                end

            else
                for i = 1:numel(val)
                    C = addRow(C, {sprintf('#%d', i), getText(val{i})});
                end
            end

        elseif isstruct(val)
            if isempty(val)
                C = addRow(C, {'none',''});
            else
                fns = fieldnames(val);
                C = addRow(C, fns');
                for r = 1:numel(val)
                    rr = cell(1, numel(fns));
                    for j = 1:numel(fns)
                        rr{j} = getText(val(r).(fns{j}));
                    end
                    C = addRow(C, rr);
                end
            end

        else
            C = addRow(C, {getText(val), ''});
        end

        C = addGap(C);
    end

    %===================== Save ==============================
    try
        writecell(C, outCsv);
        if ~interactive, return; end
        try uialert(fig, sprintf('Report saved:\n%s', outCsv), 'Create Report'); catch, end
        disp(['Report saved: ' outCsv]);
    catch ME
        if ~interactive, rethrow(ME); end
        msg = getReport(ME,'basic','hyperlinks','off');
        try uialert(fig, ['Could not save the report.' newline msg], 'Cannot Save Report'); catch, warning('%s',msg); end
    end

    %===================== Local utility functions =================
    function v = getOr(S,fld,def)
        v = def;
        try
            if isstruct(S) && isfield(S,fld)
                v = S.(fld);
            end
        end
    end

    function C = addRow(C, row)
        % auto pad columns
        if isempty(C), C = row; return; end
        nC = size(C,2); nR = size(row,2); n = max(nC,nR);
        if nC<n, C(:,end+1:n) = {''}; end
        if nR<n, row(:,end+1:n) = {''}; end
        C = [C; row];
    end

    function C = addGap(C), C = addRow(C,{''}); end

    function s = fmt3(x)
        % number -> up to 3 decimals (rounded). NaN -> 'NaN'
        if ~isnumeric(x) || isempty(x), s=''; return; end
        if ~isscalar(x), s = fmtArray3(x); return; end
        if ~isfinite(x), s='NaN'; return; end
        y = round(x,3);
        s = sprintf('%.3f', y);
        s = regexprep(s,'(\.\d*?)0+$','$1'); % strip trailing zeros
        s = regexprep(s,'\.$','');          % strip trailing dot
    end

    function s = fmtArray3(A)
        if isempty(A), s='[]'; return; end
        A = double(A);
        parts = arrayfun(@(z) fmt3(z), A(:).', 'UniformOutput', false);
        % present as [a b c; d e f]
        if isvector(A)
            s = ['[' strjoin(parts,' ') ']'];
        else
            rows = cell(size(A,1),1);
            for rr=1:size(A,1)
                seg = arrayfun(@(z) fmt3(z), A(rr,:), 'UniformOutput', false);
                rows{rr} = strjoin(seg,' ');
            end
            s = ['[' strjoin(rows,'; ') ']'];
        end
    end

    function s = sec2mmssfff(secval)
        % elapsed seconds -> 'MM:SS.FFF' (NaN -> 'NaN')
        if ~isnumeric(secval) || ~isscalar(secval) || ~isfinite(secval)
            s = 'NaN'; return;
        end
        if secval < 0, secval = 0; end
        mm = floor(secval/60);
        ss = secval - 60*mm;  % 0–59.fff
        ss = round(ss,3);
        if ss >= 60
            mm = mm + 1;
            ss = ss - 60;
        end
        ssec = sprintf('%06.3f', ss);
        ssec = regexprep(ssec,'(\.\d*?)0+$','$1');
        ssec = regexprep(ssec,'\.$','');
        if ~contains(ssec,'.')
            ssec = sprintf('%02d', str2double(ssec));
        end
        s = sprintf('%02d:%s', mm, ssec);
    end

    function t = getText(v)
        % Convert a parameter value to text for CSV export.
        if ischar(v), t = v; return; end
        if isstring(v), t = char(v); return; end
        if isnumeric(v)
            if isscalar(v), t = fmt3(v); else, t = fmtArray3(v); end
            return;
        end
        if islogical(v)
            if isscalar(v), t = char(string(v)); else, t = fmtArray3(double(v)); end
            return;
        end
        if isdatetime(v)
            if isscalar(v)
                if isnat(v), t=''; else, t = datestr(v,'yyyy-mm-dd HH:MM:SS.FFF'); end
            else
                t = sprintf('[datetime %dx%d]', size(v,1), size(v,2));
            end
            return;
        end
        if isduration(v)
            if isscalar(v)
                t = sec2mmssfff(seconds(v));
            else
                t = sprintf('[duration %dx%d]', size(v,1), size(v,2));
            end
            return;
        end
        if iscell(v)
            if isempty(v), t = '{}'; return; end
            parts = cellfun(@getText, v, 'UniformOutput', false);
            t = ['{' strjoin(parts, ', ') '}'];
            return;
        end
        if isstruct(v)
            fns = fieldnames(v);
            if numel(v)==1
                pairs = cell(1,numel(fns));
                for kk=1:numel(fns)
                    pairs{kk} = sprintf('%s=%s', fns{kk}, clip(getText(v.(fns{kk}))));
                end
                t = ['struct(' strjoin(pairs, ', ') ')'];
            else
                t = sprintf('[struct %dx%d]', size(v,1), size(v,2));
            end
            return;
        end
        t = strtrim(evalc('disp(v)'));
        t = regexprep(t, '\s+', ' ');
    end

    function y = get1(vec, i)
        y = NaN;
        if ~isempty(vec) && i<=numel(vec), y = vec(i); end
    end

    function s = clip(s)
        if numel(s)>80, s = [s(1:77) '...']; end
    end

    function n = getNumPhys(p)
        n = 0;
        if isstruct(p) && isfield(p,'numChannels') && isnumeric(p.numChannels) && isfinite(p.numChannels)
            n = p.numChannels;
        end
        if n<=0, n = 12; end % fallback
    end
end
function [y, fsNew, tNew] = resampleToFs(x, fsOld, tOld, targetFs)
    xcol = x(:);
    try
        [p,q] = rat(targetFs / fsOld, 1e-12);
        ycol  = resample(double(xcol), p, q);
        fsNew = fsOld * (p/q);
    catch
        fsNew = targetFs;
        t0 = tOld(1);
        durSec = seconds(tOld(end) - t0);
        Nnew = max(1, round(durSec * fsNew) + 1);
        tNewSec = (0:Nnew-1) / fsNew;
        tOldSec = seconds(tOld - t0);
        ycol = interp1(tOldSec(:), double(xcol), tNewSec(:), 'linear', 'extrap');
    end

    if ~exist('tNewSec','var')
        t0 = tOld(1);
        N  = numel(ycol);
        tNewSec = (0:N-1)/fsNew;
    end
    tNew = tOld(1) + seconds(tNewSec);

    if isrow(x), y = ycol.'; else, y = ycol; end
end

function [y, fsNew, tNew] = downsampleByHalf(x, fsOld, tOld)
    ds = 2;
    xcol = x(:);
    try
        ycol = decimate(double(xcol), ds);
    catch
        d = designfilt('lowpassiir','FilterOrder',8, ...
            'HalfPowerFrequency', 0.45*(fsOld/ds)/(fsOld/2), ...
            'DesignMethod','butter');
        xf = filtfilt(d, double(xcol));
        ycol = downsample(xf, ds);
    end
    fsNew = fsOld / ds;

    t0 = tOld(1);
    N  = numel(ycol);
    tNew = t0 + seconds((0:N-1)/fsNew);

    if isrow(x), y = ycol.'; else, y = ycol; end
end

%% ==================== calculateENFactor ===============================
%   [ENFactor_ratio_normalized, ENFactor_normalized_combine, ENFactor_thresh_normalized] = ...
%       calculateENFactor(par, r, fs, wt_opt, f_opt)
% Supply CWT coefficients and frequencies together to reuse the analysis bank.
% The three-argument form computes the CWT from the signal r at sampling rate fs.
%
function [ENFactor_ratio_normalized, ENFactor_normalized_combine, ENFactor_thresh_normalized] = ...
          calculateENFactor(par, r, fs, wt_opt, f_opt)

    if nargin >= 5 && ~isempty(wt_opt) && ~isempty(f_opt)
        wt = wt_opt; f = f_opt;
    else
        duration = length(r)/fs;
        lowlim   = max([0.1 1/duration]);
        [wt, f]  = cwt(r, 'amor', fs, 'FrequencyLimits', [lowlim fs/2-1]);
    end

    alpha = min(max(par.combinedAlpha,0),1);
    % Use the interior interval for baseline and scaling. PH uses the full signal.
    edgeTrimSec = 2;
    T_total     = size(wt, 2);
    edgeTrim    = max(0, min(round(edgeTrimSec*fs), floor(T_total/2)-1));
    validIdx    = (1+edgeTrim) : (T_total-edgeTrim);
    if isempty(validIdx)
        error('calculateENFactor:TrimTooLarge','No samples remain after trimming.');
    end

    thetaBand = [3.5 7.4]; alphaBand = [7.5 12.4]; betaBand  = [12.5 24]; gammaBand = [25 97];
    low5 = [0.1 4.9]; higher5 = [5.0 24];

    switch lower(par.mode_ENFactor_ratio)
        case 'bgta'
            lfreqIdx_ratio = (f >= thetaBand(1) & f <= alphaBand(2));
            hfreqIdx_ratio = (f >= betaBand(1)  & f <= gammaBand(2));
        case 'over40'
            lfreqIdx_ratio = (f >= thetaBand(1) & f <= 39);
            hfreqIdx_ratio = (f >= 41 & f <= gammaBand(2));
        case 'over60'
            lfreqIdx_ratio = (f >= thetaBand(1) & f <= 59);
            hfreqIdx_ratio = (f >= 61 & f <= 120);
        case 'l5h'
            lfreqIdx_ratio = (f >= low5(1) & f <= low5(2));
            hfreqIdx_ratio = (f >= higher5(1)  & f <= higher5(2));
        otherwise
            error('calculateENFactor:InvalidModeRatio','Unknown ratio mode: %s', string(par.mode_ENFactor_ratio));
    end

    switch lower(par.mode_ENFactor_threshold)
        case 'thresh40',   hfreqIdx_thresh = (f >= 40 & f <= gammaBand(2));
        case 'threshbeta', hfreqIdx_thresh = (f >= betaBand(1) & f <= gammaBand(2));
        case 'threshall',  hfreqIdx_thresh = (f >= 0.1 & f <= gammaBand(2));
        otherwise
            error('calculateENFactor:InvalidModeThresh','Unknown threshold mode: %s', string(par.mode_ENFactor_threshold));
    end

    if ~isvector(f) || size(wt,1) ~= numel(f)
        error('calculateENFactor:ShapeMismatch','The number of wavelet rows must match the frequency vector.');
    end
    if ~any(hfreqIdx_ratio),  error('calculateENFactor:EmptyIdx','The high band contains no frequency bins.'); end
    if ~any(lfreqIdx_ratio),  error('calculateENFactor:EmptyIdx','The low band contains no frequency bins.'); end
    if ~any(hfreqIdx_thresh), error('calculateENFactor:EmptyIdx','The threshold band contains no frequency bins.'); end

    correctedPower = abs(wt).^2 .* f(:);

    T_valid          = numel(validIdx);
    N_base_by_ratio  = floor(0.1 * T_valid);
    N_base_by_time   = floor(fs * par.baseDuration_ENFactor);
    N_baseline       = min(N_base_by_ratio, N_base_by_time);
    if N_baseline < 1
        error('calculateENFactor:NoBaseline','The trimmed segment is too short for a baseline.');
    end
    baseIdx = validIdx(1:N_baseline);
    correctedPower_baseline = correctedPower(:, baseIdx);

    h_base_mat  = correctedPower_baseline(hfreqIdx_thresh, :);
    h_mean_base = mean(h_base_mat(:), 'omitnan'); h_mean_base = max(h_mean_base, eps);
    hPower_all  = mean(correctedPower(hfreqIdx_thresh, :), 1);
    ENFactor_thresh_normalized = hPower_all ./ h_mean_base;

    h_base_r  = correctedPower_baseline(hfreqIdx_ratio, :);
    l_base_r  = correctedPower_baseline(lfreqIdx_ratio, :);
    h_mean_r  = mean(h_base_r(:), 'omitnan');
    l_mean_r  = mean(l_base_r(:), 'omitnan'); l_mean_r = max(l_mean_r, eps);
    ratioBaseline = max(h_mean_r / l_mean_r, eps);

    hRatio_all = mean(correctedPower(hfreqIdx_ratio, :), 1);
    lRatio_all = mean(correctedPower(lfreqIdx_ratio, :), 1); lRatio_all = max(lRatio_all, eps);
    rawRatio   = hRatio_all ./ lRatio_all;
    ENFactor_ratio_normalized = rawRatio ./ ratioBaseline;

    max_ratio  = max(ENFactor_ratio_normalized(validIdx), [], 'omitnan');  max_ratio  = max(max_ratio,  eps);
    max_thresh = max(ENFactor_thresh_normalized(validIdx), [], 'omitnan'); max_thresh = max(max_thresh, eps);
    scaleFactor = max_ratio / max_thresh;

    ENFactor_normalized_combine = (1 - alpha) * ENFactor_ratio_normalized + ...
                                  alpha * (ENFactor_thresh_normalized * scaleFactor);

end

function phStat = calculatePH(par, ENFactor)
    % Accumulate deviations from the running mean and penalize negative steps.
    delta = 0.01;
    n     = length(ENFactor);

    phStat   = zeros(n,1);
    meanVal = 0;
    M       = 0;
    minM    = 0;

    for i=1:n
        meanVal = meanVal + (ENFactor(i)-meanVal)/i;
        diffVal = ENFactor(i) - meanVal - delta;
        if diffVal<0
            diffVal = par.minusPenalty * diffVal;
        end
        M = M + diffVal;
        minM    = min(minM, M);
        phStat(i) = M - minM;

    end
end
% Trace the first high crossing back to the preceding lower threshold.
function [origIdx, maxIdx, maxValue] = detectOrigIdx(par, PHstat)
    origIdx   = NaN;
    zeroIndices = find(PHstat == 0);
    [maxValue, ~] = max(PHstat);

    if length(zeroIndices)<2
        maxIdx = NaN;
        return;
    end
    firstZero = zeroIndices(1);
    lastZero = zeroIndices(end);
    includeOpenEndedPeak = ~isfield(par,'includeOpenEndedPeak') || ...
        isempty(par.includeOpenEndedPeak) || logical(par.includeOpenEndedPeak);
    if includeOpenEndedPeak
        segment = PHstat(firstZero:end);
    else
        segment = PHstat(firstZero:lastZero);
    end
    [~, locMaxIdx] = max(segment);
    maxIdx = firstZero -1 + locMaxIdx;

    overTh = find(segment(1:locMaxIdx) > maxValue*par.peakThreshold,1,'first');
    if isempty(overTh), overTh=1; end
    localMaxVal  = segment(locMaxIdx);
    origLocalIdx = find(segment(1:overTh) < localMaxVal*par.detectOriginThreshold,1,'last');
    if ~isempty(origLocalIdx) && origLocalIdx>1
        origIdx = firstZero -1 + origLocalIdx;
    end
end

% Rows are episodes, columns are bipolar pairs. Keep the original QC and aggregation order.
function report = showAllEpisodeEIAnalysis(fig)
    report = [];
    if ~validateAppDataLoaded(fig, {}, 'Calculate SOLI')
        return;
    end

    par = fig.UserData.par;

    time = fig.UserData.time;
    fs   = fig.UserData.fs;

    numChannels = length(fig.UserData.remainingChannels);
    chanNameList = fig.UserData.remainingChannels;
    numEpisodes = length(fig.UserData.episodeNames);

    segmentStartPoints = fig.UserData.segmentStartPoints;
    segmentEndPoints   = fig.UserData.segmentEndPoints;

    onsetTimesSec = NaN(numEpisodes, numChannels);

    totalSteps  = numEpisodes * numChannels;
    currentStep = 0;
    hWaitbar = [];
    if nargout==0
        hWaitbar = waitbar(0, 'Calculating Seizure Onset Likelihood Index...');
    end
    waitbarCleanup = onCleanup(@() closeGraphicsIfValid(hWaitbar)); %#ok<NASGU>

    AF_values    = NaN(numEpisodes, numChannels);  % episode×channel
    PHMAX_values = NaN(numEpisodes, numChannels);

    PHstat_all = cell(numChannels, numEpisodes);

    fsEpisodes = NaN(numEpisodes,1);

    seizure_duration_sec = par.seizureWindow;

    for epiIdx = 1:numEpisodes

        startPoint       = segmentStartPoints(epiIdx);
        endPoint         = segmentEndPoints(epiIdx);
        episodeTime_raw  = time(startPoint:endPoint);

        episodeDataCells = fig.UserData.allActiveData(:, epiIdx);

        [episodeData, episodeTime, fsLocal] = preprocessEpisodeEpisode(episodeDataCells, episodeTime_raw, fs);
        fsEpisodes(epiIdx) = fsLocal;
        cwtBank = createAnalysisCWTFilterBank(size(episodeData,2), fsLocal, par);

        % Use existing parallel workers when available.
        workers = 0;
        if exist('gcp','file') && license('test','Distrib_Computing_Toolbox')
            pool = gcp('nocreate');
            if ~isempty(pool), workers = pool.NumWorkers; end
        end
        phByChannel = cell(numChannels,1);
        peakByChannel = nan(1,numChannels);
        onsetByChannel = nan(1,numChannels);
        afByChannel = nan(1,numChannels);
        parfor (pairIdx = 1:numChannels, workers)
            [phByChannel{pairIdx},peakByChannel(pairIdx),onsetByChannel(pairIdx),afByChannel(pairIdx)] = ...
                soliChannel(episodeData(pairIdx,:),fsLocal,episodeTime,par,cwtBank,seizure_duration_sec);
        end
        PHstat_all(:,epiIdx) = phByChannel;
        PHMAX_values(epiIdx,:) = peakByChannel;
        onsetTimesSec(epiIdx,:) = onsetByChannel;
        AF_values(epiIdx,:) = afByChannel;
        currentStep = epiIdx * numChannels;
        if ~isempty(hWaitbar) && isgraphics(hWaitbar)
            waitbar(currentStep / totalSteps, hWaitbar, ...
                sprintf('Processed episode %d of %d.', epiIdx, numEpisodes));
            drawnow limitrate;
        end
    end

    closeGraphicsIfValid(hWaitbar);
    clear waitbarCleanup

    %   PHMAX_values      [numEpisodes x numChannels]
    %   onsetTimesSec     [numEpisodes x numChannels]

    % Count completed hysteresis cycles independently for each pair and episode.
    peakMask = false(numEpisodes, numChannels);
    for e = 1:numEpisodes
        for ch = 1:numChannels
            PHstat = PHstat_all{ch, e};
            if isempty(PHstat), continue; end

            maxPH = PHMAX_values(e, ch);
            if ~isfinite(maxPH) || maxPH == 0, continue; end

            upperThreshold = par.detectPeakHigh * maxPH;
            lowerThreshold = par.detectPeakLow  * maxPH;

            numPeaks = 0; state = 0; % 0:below, 1:above
            for v = PHstat(:).'
                if state == 0
                    if v > upperThreshold, state = 1; end
                else % state == 1
                    if v < lowerThreshold
                        numPeaks = numPeaks + 1;
                        state = 0;
                    end
                end
            end

            if numPeaks >= par.numPeaks
                peakMask(e, ch) = true;
            end
        end
    end

    phmaxLowMask = false(numEpisodes, numChannels);
    modeStr = '';
    if isfield(par,'omitLowPHmax_mode') && ischar(par.omitLowPHmax_mode)
        modeStr = lower(par.omitLowPHmax_mode);
    end
    switch modeStr
        case 'as episode'
            for e = 1:numEpisodes
                rowVals    = PHMAX_values(e, :);
                finiteVals = rowVals(isfinite(rowVals));
                if ~isempty(finiteVals)
                    th_e = prctile(finiteVals, par.omitLowPHmax_EI);
                    phmaxLowMask(e, :) = (rowVals < th_e);
                end
            end
        otherwise
            allValues = PHMAX_values(isfinite(PHMAX_values));
            if ~isempty(allValues)
                th = prctile(allValues, par.omitLowPHmax_EI);
                phmaxLowMask = (PHMAX_values < th);
            end
    end

    % Mask onset times only. Amplitude factors are filtered separately below.
    dropMask = peakMask | phmaxLowMask;

    cleanedPHMAX = PHMAX_values;       % [E x C]
    cleanedPHMAX(dropMask) = NaN;
    onsetTimesSec(dropMask) = NaN;     % [E x C]

    timeDiffs = zeros(size(onsetTimesSec));
    for epiIdx = 1:numEpisodes
        validThresholds = onsetTimesSec(epiIdx, ~isnan(onsetTimesSec(epiIdx, :)));
        if isempty(validThresholds)
            minTime = NaN;
        else
            minTime = min(validThresholds);
        end
        timeDiffs(epiIdx, :) = onsetTimesSec(epiIdx, :) - minTime;
    end

    cleanedTimeDiffs = timeDiffs;
    for i = 1:numChannels
        dataChannel = timeDiffs(~isnan(timeDiffs(:, i)), i);
        if isempty(dataChannel), continue; end
        mean_val   = mean(dataChannel);
        std_val    = std(dataChannel);
        lowerBound = mean_val - par.timeDiffsSD * std_val;
        upperBound = mean_val + par.timeDiffsSD * std_val;
        cleanedTimeDiffs(timeDiffs(:, i) < lowerBound | timeDiffs(:, i) > upperBound, i) = NaN;
    end

    medianTimeDiff = median(cleanedTimeDiffs, 1, 'omitnan'); % 1 x numChannels

    minMedianTimeDiff = min(medianTimeDiff, [], 'omitnan');
    mediantimediff    = medianTimeDiff - minMedianTimeDiff;
    mediantimediff(mediantimediff < 0) = 0;

    [~, sortIdx_timeDiff]   = sort(medianTimeDiff, 'ascend'); %#ok<ASGLU>
    sortedChannels_timeDiff = chanNameList(sortIdx_timeDiff);

    sortedMedTimeDiff = sort(mediantimediff, 'ascend');
    % Use the original input-pair count, including unranked pairs.
    n = ceil(length(sortedMedTimeDiff)*0.2);
    epsilon = min(1,0.01+mean(sortedMedTimeDiff(1:n)));
    TF = 1 ./ (mediantimediff + epsilon);

    cleanedAF_values = AF_values;
    for i = 1:numChannels
        dataChannel = AF_values(~isnan(AF_values(:, i)), i);
        if isempty(dataChannel), continue; end
        mean_val   = mean(dataChannel);
        std_val    = std(dataChannel);
        lowerBound = mean_val - par.ampSD * std_val;
        upperBound = mean_val + par.ampSD * std_val;
        cleanedAF_values(AF_values(:, i) < lowerBound | AF_values(:, i) > upperBound, i) = NaN;
    end
    medianAF = median(cleanedAF_values, 1, 'omitnan');

    validMask = isfinite(cleanedTimeDiffs) & isfinite(cleanedAF_values);

    perEpisodeTD_used = cleanedTimeDiffs;         % [E x C]
    perEpisodeTD_used(~validMask) = NaN;

    perEpisodeAF_used = cleanedAF_values;         % [E x C]
    perEpisodeAF_used(~validMask) = NaN;

    perEpisodeEI_used = NaN(numEpisodes, numChannels);
    perEpisodeEI_norm = NaN(numEpisodes, numChannels);
    for e = 1:numEpisodes
        td_e  = cleanedTimeDiffs(e, :);
        fin_e = validMask(e, :);
        if any(fin_e)
            tdf   = sort(td_e(fin_e));
            k     = max(1, ceil(0.2 * numel(tdf)));
            eps_e = min(1, 0.01+mean(tdf(1:k), 'omitnan'));
            TF_e = NaN(1, numChannels);
            TF_e(fin_e) = 1 ./ (td_e(fin_e) + eps_e);

            perEpisodeEI_used(e, fin_e) = TF_e(fin_e) .* perEpisodeAF_used(e, fin_e);

            m = max(perEpisodeEI_used(e, :), [], 'omitnan');
            if isfinite(m) && m > 0
                perEpisodeEI_norm(e, :) = perEpisodeEI_used(e, :) ./ m;
            end
        end
    end

    AF          = medianAF;
    EI_values   = AF .* TF;
    EI_normalized = EI_values ./ max(EI_values, [], 'all', 'omitnan');

    try
        report = struct();
        report.generatedAt      = datestr(now,'yyyy-mm-dd HH:MM:SS');
        report.par              = fig.UserData.par;
        report.fs               = fs;
        report.fsEpisodes       = fsEpisodes;
        report.episodeNames     = fig.UserData.episodeNames;
        report.channelNames = fig.UserData.remainingChannels;
        report.onsetTimesSec    = onsetTimesSec;
        report.cleanedTimeDiffs = cleanedTimeDiffs;
        report.medianTimeDiff   = medianTimeDiff;
        report.TF = TF;
        report.AF_values        = AF_values;        % raw episode×channel
        report.medianAF         = medianAF;
        report.EI_values        = EI_values;
        report.EI_normalized    = EI_normalized;
        report.SOLI_values      = EI_values;
        report.SOLI_normalized  = EI_normalized;

        report.perEpisode = struct();
        report.perEpisode.TimeDiffs_used = perEpisodeTD_used;  % [E x C] Δt(s)
        report.perEpisode.AF_used        = perEpisodeAF_used;  % [E x C]
        report.perEpisode.EI_used        = perEpisodeEI_used;  % [E x C]
        report.perEpisode.EI_norm        = perEpisodeEI_norm;
        report.perEpisode.SOLI_used      = perEpisodeEI_used;
        report.perEpisode.SOLI_norm      = perEpisodeEI_norm;

        episodeOnsetSec = NaN(1, numEpisodes);
        for ee = 1:numEpisodes
            v = onsetTimesSec(ee, :);
            if any(isfinite(v)), episodeOnsetSec(ee) = min(v(isfinite(v))); end
        end
        report.episodeOnsetSec  = episodeOnsetSec;

        fig.UserData.reportCache = report;
        disp('[Report] Cached SOLI analysis results for Create Report.');
    catch ME
        warning('Failed to cache report data: %s', getReport(ME,'basic','hyperlinks','off'));
    end

    if nargout>0, return; end

    channelNames   = chanNameList;
    Combined_table = table(channelNames(:), ...
        EI_normalized(:), ...
        medianTimeDiff(:), ...
        medianAF(:), ...
        'VariableNames', {'Channel', 'Normalized_SOLI', 'Median_TimeDiff', 'Median_AF'});
    Combined_cellData = [Combined_table.Channel, ...
        num2cell(Combined_table.Normalized_SOLI), ...
        num2cell(Combined_table.Median_TimeDiff), ...
        num2cell(Combined_table.Median_AF)];

    hCombinedFig = figure('Name', 'Combined Statistics (TimeDiffs, SOLI, AF)', 'Position', [100, 100, 800, 400]);
    uitable('Parent', hCombinedFig, ...
        'Data', Combined_cellData, ...
        'ColumnName', {'Channel', 'Normalized SOLI', 'Median TimeDiff (s)', 'Median AF'}, ...
        'ColumnWidth', {150, 150, 150, 150}, ...
        'RowName', [], ...
        'Units', 'Normalized', ...
        'Position', [0, 0, 1, 1], ...
        'FontSize', 12);

    onLowcutStr     = logicalToStr(par.onLowcut);
    onHighcutStr    = logicalToStr(par.onHighcut);
    spikeDeletionStr= logicalToStr(par.spikeDeletion);
    onOmitLowPHmax_modeStr = logicalToStr(isfield(par,'omitLowPHmax_mode') && ~isempty(par.omitLowPHmax_mode));
    labelString = ['PeakThreshold: ' num2str(par.peakThreshold) ...
        '  detectOriginThreshold: ' num2str(par.detectOriginThreshold) ...
        '  mode_ENFactor_ratio: ' par.mode_ENFactor_ratio ...
        '  mode_ENFactor_threshold: ' par.mode_ENFactor_threshold ...
        '  EICalculationMethod: ' par.EICalculationMethod ...
        '  minusPenalty: ' num2str(par.minusPenalty) ...
        '  seizureWindow: ' num2str(par.seizureWindow) ...
        '  baseDuration_ENFactor: ' num2str(par.baseDuration_ENFactor) ...
        '  omitLowPHmax_EI: ' num2str(par.omitLowPHmax_EI) ...
        '  omitLowPHmax_mode: ' onOmitLowPHmax_modeStr ...
        '  timeDiffsSD: ' num2str(par.timeDiffsSD) ...
        '  ampSD: ' num2str(par.ampSD) ...
        '  numPeaks< ' num2str(par.numPeaks) ...
        '  detectPeakLow: ' num2str(par.detectPeakLow) ...
        '  detectPeakHigh: ' num2str(par.detectPeakHigh) ...
        '  onLowcut: ' onLowcutStr ...
        '  lowcut: ' num2str(par.lowcut) ...
        '  onHighcut: ' onHighcutStr ...
        '  highcut: ' num2str(par.highcut) ...
        '  spikeDeletion: ' spikeDeletionStr ...
        '  spikeDeletionSD: ' num2str(par.spikeDeletionSD)];

    if numEpisodes > 1
        tffig = figure('Name', 'TimeDiffs Boxplot', 'Position', [150, 150, 900, 600]);
        ax1 = axes('Units', 'normalized', 'Position', [0.05, 0.2, 0.9, 0.75]); hold(ax1, 'on');
        validIdx_TF = isfinite(medianTimeDiff);
        sortedMedianTimeDiff = medianTimeDiff(validIdx_TF);
        sortedChannels_timeDiff = channelNames(validIdx_TF);
        [sortedMedianTimeDiff, sortIdx_timeDiff] = sort(sortedMedianTimeDiff, 'ascend');
        sortedChannels_timeDiff = sortedChannels_timeDiff(sortIdx_timeDiff);
        boxplotData_TF = cleanedTimeDiffs(:, validIdx_TF);
        boxplotData_TF = boxplotData_TF(:, sortIdx_timeDiff);
        boxplot(ax1, boxplotData_TF, 'Labels', sortedChannels_timeDiff, 'Whisker', Inf, 'Colors', [0.2 0.6 0.5]);
        hBox = findobj(gca, 'Tag', 'Box'); set(hBox, 'LineWidth', 2);
        for i = 1:length(hBox)
            patch(get(hBox(i),'XData'), get(hBox(i),'YData'), [0.9 0.9 0.9], 'FaceAlpha', 0.5, 'EdgeColor', 'none');
        end
        xlabel('Group','FontSize',10); ylabel('Value','FontSize',10); set(gca,'FontSize',10);
        uicontrol('Parent', tffig, 'Style','text','Units','normalized','Position',[0.01,0.01,0.98,0.05], ...
                  'String', labelString, 'HorizontalAlignment','left','BackgroundColor','white','FontSize',8);
        yl = ylim(ax1); ylim(ax1, [0, yl(2)]); hold(ax1,'off');
        xlabel(ax1, 'Channel'); ylabel(ax1, 'Median TimeDiff (s)'); title(ax1, 'Boxplot of TimeDiffs');
    else
        tffig = figure('Name', 'TimeDiffs (Single Episode)', 'Position', [150, 150, 900, 600]);
        ax1 = axes('Units', 'normalized', 'Position', [0.07, 0.2, 0.88, 0.75]); hold(ax1, 'on');
        validIdx_TF = isfinite(medianTimeDiff);
        sortedMedianTimeDiff = medianTimeDiff(validIdx_TF);
        sortedChannels_timeDiff = channelNames(validIdx_TF);
        [sortedMedianTimeDiff, sortIdx_timeDiff] = sort(sortedMedianTimeDiff, 'ascend');
        sortedChannels_timeDiff = sortedChannels_timeDiff(sortIdx_timeDiff);
        scatter(1:length(sortedChannels_timeDiff), sortedMedianTimeDiff, 60, 'filled', 'MarkerFaceColor',[0.2 0.6 0.5]);
        uicontrol('Parent', tffig,'Style','text','Units','normalized','Position',[0.01,0.01,0.98,0.05], ...
                  'String', labelString,'HorizontalAlignment','left','BackgroundColor','white','FontSize',8);
        set(ax1,'XTick',1:length(sortedChannels_timeDiff),'XTickLabel',sortedChannels_timeDiff,'XTickLabelRotation',45);
        grid(ax1,'on'); xlabel(ax1,'Channel'); ylabel(ax1,'Median TimeDiff (s)'); title(ax1,'TimeDiffs for Single Episode'); hold(ax1,'off');
    end

    if numEpisodes > 1
        affig = figure('Name', 'Amplitude Factor (AF) Boxplot', 'Position', [150, 800, 900, 600]);
        ax2 = axes('Units', 'normalized', 'Position', [0.05, 0.2, 0.9, 0.75]); hold(ax2, 'on');
        validIdx_AF = isfinite(medianAF);
        sortedMedianAF = medianAF(validIdx_AF);
        sortedChannels_AF = channelNames(validIdx_AF);
        [sortedMedianAF, sortIdx_AF] = sort(sortedMedianAF, 'ascend');
        sortedChannels_AF = sortedChannels_AF(sortIdx_AF);
        boxplotData_AF = cleanedAF_values(:, validIdx_AF);
        boxplotData_AF = boxplotData_AF(:, sortIdx_AF);
        boxplot(ax2, boxplotData_AF, 'Labels', sortedChannels_AF, 'Whisker', Inf, 'Colors', [0.5 0.3 0.7]);
        hBox = findobj(gca, 'Tag','Box'); set(hBox,'LineWidth',2);
        for i = 1:length(hBox)
            patch(get(hBox(i),'XData'), get(hBox(i),'YData'), [0.9 0.9 0.9], 'FaceAlpha', 0.5, 'EdgeColor', 'none');
        end
        xlabel('Group','FontSize',10); ylabel('Value','FontSize',10); set(gca,'FontSize',10);
        uicontrol('Parent',affig,'Style','text','Units','normalized','Position',[0.01,0.01,0.98,0.05], ...
                  'String',labelString,'HorizontalAlignment','left','BackgroundColor','white','FontSize',8);
        yl = ylim(ax2); ylim(ax2,[0,yl(2)]); hold(ax2,'off');
        xlabel(ax2,'Channel'); ylabel(ax2,'Amplitude Factor (AF)'); title(ax2,'Boxplot of Amplitude Factor');
    else
        affig = figure('Name','Amplitude Factor (AF) (Single Episode)', 'Position',[150,800,900,600]);
        ax2 = axes('Units','normalized','Position',[0.07,0.2,0.88,0.75]); hold(ax2,'on');
        validIdx_AF = isfinite(medianAF);
        sortedMedianAF = medianAF(validIdx_AF);
        sortedChannels_AF = channelNames(validIdx_AF);
        [sortedMedianAF, sortIdx_AF] = sort(sortedMedianAF, 'ascend');
        sortedChannels_AF = sortedChannels_AF(sortIdx_AF);
        scatter(1:length(sortedChannels_AF), sortedMedianAF, 60, 'filled', 'MarkerFaceColor',[0.5 0.3 0.7]);
        uicontrol('Parent',affig,'Style','text','Units','normalized','Position',[0.01,0.01,0.98,0.05], ...
                  'String',labelString,'HorizontalAlignment','left','BackgroundColor','white','FontSize',8);
        set(ax2,'XTick',1:length(sortedChannels_AF),'XTickLabel',sortedChannels_AF,'XTickLabelRotation',45);
        grid(ax2,'on'); xlabel(ax2,'Channel'); ylabel(ax2,'Amplitude Factor (AF)'); title(ax2,'Amplitude Factor for Single Episode'); hold(ax2,'off');
    end

    valid_normEI = isfinite(EI_normalized);
    EI_Valid     = EI_normalized(valid_normEI);
    channels     = channelNames(valid_normEI);
    eifig = figure('Name', 'Seizure Onset Likelihood Index (SOLI) - Bar Plot', 'Position', [150, 150, 900, 600]);
    ax3 = axes('Units', 'normalized', 'Position', [0.05, 0.2, 0.9, 0.75]); hold(ax3, 'on');
    [sortedNormalizedEI, sortIdx_EI] = sort(EI_Valid, 'descend');
    sortedChannels_EI = channels(sortIdx_EI);
    bar(ax3, sortedNormalizedEI, 'FaceColor', [0.6 0.4 0.2]);
    hBar = findobj(gca, 'Tag', 'Bar'); set(hBar, 'LineWidth', 2);
    xlabel('Group','FontSize',10); ylabel('Value','FontSize',10); set(gca,'FontSize',10);
    yl = ylim(ax3); ylim(ax3, [0, yl(2)]); hold(ax3,'off');
    set(ax3, 'XTick', 1:length(sortedNormalizedEI), 'XTickLabel', sortedChannels_EI, 'XTickLabelRotation', 45);
    xlabel(ax3,'Channel'); ylabel(ax3,'Seizure Onset Likelihood Index (SOLI)'); title(ax3,'Seizure Onset Likelihood Index per Channel');
    legend(ax3, 'SOLI', 'Location', 'best');

    showPHStatOverview = isfield(par, 'showPHStatOverview') && ...
        islogical(par.showPHStatOverview) && isscalar(par.showPHStatOverview) && ...
        par.showPHStatOverview;
    if showPHStatOverview
    allPHMAX    = PHMAX_values(~isnan(PHMAX_values));
    medianPHMAX = median(allPHMAX, 'omitnan');
    hPHStatFig  = uifigure('Name', 'PHStat Plots for All Channels and Episodes', 'Position', [200, 200, 1600, 900], 'Resize', 'on');
    scrollPanel = uipanel(hPHStatFig, 'Position', [0, 0, 1600, 900], 'Scrollable', 'on');
    plotsPerRow = 3;
    totalPlots  = numChannels * numEpisodes;
    numRows_subplot = ceil(totalPlots / plotsPerRow);
    plotWidth  = 250;
    plotHeight = 200;
    marginX    = 20;
    marginY    = 20;

    for pairIdx = 1:numChannels
        for epiIdx = 1:numEpisodes
            plotNumber = (pairIdx - 1) * numEpisodes + epiIdx;
            row = ceil(plotNumber / plotsPerRow);
            col = mod(plotNumber - 1, plotsPerRow) + 1;
            xPos = marginX + (col - 1) * (plotWidth + marginX);
            yPos = numRows_subplot * (plotHeight + marginY) - row * (plotHeight + marginY) + marginY;

            PHstat = PHstat_all{pairIdx, epiIdx};
            if isempty(PHstat), continue; end

            fsLocal = fsEpisodes(epiIdx);
            if ~isfinite(fsLocal) || fsLocal <= 0
                t = (0:length(PHstat)-1);  % fallback
            else
                t = (0:length(PHstat)-1) / fsLocal;
            end

            isExcluded = isnan(onsetTimesSec(epiIdx, pairIdx));

            ax = uiaxes(scrollPanel, 'Position', [xPos, yPos, plotWidth, plotHeight], 'Box', 'on');
            hold(ax, 'on'); grid(ax, 'on');
            if isExcluded
                plot(ax, t, PHstat, 'b');
            else
                plot(ax, t, PHstat, 'r');
            end
            title(ax, sprintf('%s - Episode %d', chanNameList{pairIdx}, epiIdx));
            xlabel(ax, 'Time (s)'); ylabel(ax, 'PHStat'); hold(ax, 'off');
        end
    end
    legendAxes = uiaxes(scrollPanel, 'Position', [marginX, 10, 150, 50], 'Visible', 'off');
    hold(legendAxes, 'on');
    plot(legendAxes, nan, nan, 'b', 'DisplayName', ['Excluded (≥' num2str(par.numPeaks) ' peaks with PHstatMax > ' num2str(par.detectPeakLow*100) '%)']);
    plot(legendAxes, nan, nan, 'r', 'DisplayName', ['Included (<' num2str(par.numPeaks) ' peaks with PHstatMax > ' num2str(par.detectPeakLow*100) '%)']);
    hold(legendAxes, 'off');
    legend(scrollPanel.Children(end), 'Location', 'best');
    uilabel(scrollPanel, 'Position', [marginX, numRows_subplot * (plotHeight + marginY) + 10, 1500, 30], ...
        'Text', sprintf('PHStat Plots for All Channels and Episodes - Median PHMAX: %.2f', medianPHMAX), ...
        'FontSize', 10, 'FontWeight', 'bold');
    end

end

% Compute onset and post-onset energy on the processing time grid.
function [phStat,maxValue,onsetTimeSec,af] = soliChannel(chanData,fsLocal,episodeTime,par,cwtBank,seizure_duration_sec)
    if any(~isfinite(chanData)) || all(chanData==chanData(1))
        phStat = []; maxValue = nan; onsetTimeSec = nan; af = nan;
        return
    end
    [phStat, er] = computePH_and_ER_forChannel(chanData, fsLocal, episodeTime, par, cwtBank);

    [origIdx, ~, maxValue] = detectOrigIdx(par, phStat);

    if ~isnan(origIdx)
        onsetTimeSec = seconds(episodeTime(origIdx) - episodeTime(1));
    else
        onsetTimeSec = NaN;
    end

    if ~isnan(onsetTimeSec)
        n      = numel(chanData);
        oneSec = max(1, round(fsLocal));
        seizure_start_idx = max(1, min(n, floor(onsetTimeSec*fsLocal) + 1));

        % Require a complete baseline before the one-second exclusion interval.
        baselineMinSec = 1;
        if isfield(par,'AF_baselineSec') && isnumeric(par.AF_baselineSec) && isfinite(par.AF_baselineSec)
            baselineMinSec = max(0, par.AF_baselineSec);
        elseif isfield(par,'baseDuration_ENFactor') && isnumeric(par.baseDuration_ENFactor) && isfinite(par.baseDuration_ENFactor)
            baselineMinSec = max(0, par.baseDuration_ENFactor);
        end
        baselineMinSamples = max(1, round(baselineMinSec * fsLocal));

        baseline_end = seizure_start_idx - oneSec;

        if baseline_end < baselineMinSamples
            af = NaN;
        else
            AF_baseline = mean(er(1:baseline_end), 'omitnan');

            if ~isfinite(AF_baseline) || AF_baseline <= eps
                af = NaN;
            else
                % The study used the post-onset sum divided by the baseline mean.
                analysis_start = min(n, seizure_start_idx + oneSec);
                winLen         = max(0, floor(seizure_duration_sec*fsLocal));
                analysis_end   = min(n, analysis_start + winLen - 1);

                if analysis_start > analysis_end
                    af = NaN;
                else
                    af = sum(er(analysis_start:analysis_end), 'omitnan') / AF_baseline;
                end
            end
        end
    else
        af = NaN;
    end

end

    function [episodeData_proc, episodeTime_proc, fs_proc] = preprocessEpisodeEpisode(episodeDataCells, episodeTime_raw, fs_in)
        numChannelsLocal = numel(episodeDataCells);
        fs_proc          = fs_in;
        episodeTime_proc = episodeTime_raw;

        chan0_raw = episodeDataCells{1};

        % Preserve the study resampling order and sample-count threshold.
        N_ep   = numel(episodeTime_proc);
        durSec = numel(chan0_raw) / fs_proc;
        if N_ep >= 300*512 && fs_proc > 512
            targetFs = 512;
            [chan0_r, fs_proc, episodeTime_proc] = resampleToFs(chan0_raw, fs_proc, episodeTime_proc, targetFs);
            N_new = numel(chan0_r);
            episodeData_proc = zeros(numChannelsLocal, N_new);
            episodeData_proc(1,:) = chan0_r(:).';
            for p = 2:numChannelsLocal
                [xTmp, ~, ~] = resampleToFs(episodeDataCells{p}, fs_in, episodeTime_raw, targetFs);
                episodeData_proc(p,:) = xTmp(:).';
            end
        else
            N_new = numel(chan0_raw);
            episodeData_proc = zeros(numChannelsLocal, N_new);
            episodeData_proc(1,:) = chan0_raw(:).';
            for p = 2:numChannelsLocal
                episodeData_proc(p,:) = episodeDataCells{p}(:).';
            end
        end

        durSec = size(episodeData_proc,2) / fs_proc;
        if durSec >= 300
            fs_before   = fs_proc;
            time_before = episodeTime_proc;
            data_before = episodeData_proc;

            [chan0_ds, fs_proc, episodeTime_proc] = downsampleByHalf(data_before(1,:), fs_before, time_before);
            N_ds = numel(chan0_ds);
            episodeData_proc = zeros(numChannelsLocal, N_ds);
            episodeData_proc(1,:) = chan0_ds(:).';

            for p = 2:numChannelsLocal
                [xTmp, ~, ~] = downsampleByHalf(data_before(p,:), fs_before, time_before);
                episodeData_proc(p,:) = xTmp(:).';
            end
        end
    end

    % Use the same preprocessing and energy components for inspection and scoring.
    function [phStat, erOut, detail] = computePH_and_ER_forChannel(chanData, fsLocal, ~, par, cwtBankLocal)
        bpLow  = max(par.lowcut, 0.1);
        bpHigh = min(par.highcut, fsLocal/2 - 1);
        if bpLow >= bpHigh
            bpHigh = bpLow + eps;
        end

        processedBP = bandPass_manual(chanData, fsLocal, bpLow, bpHigh);
        if par.spikeDeletion
            processedData = spikeRemovalLP(processedBP, fsLocal, par.spikeDeletionSD);
        else
            processedData = processedBP;
        end

        % ---- CWT ----
        [wtBP, fBP] = wt(cwtBankLocal, processedData);

        % ---- Energy components (ratio and threshold)----
        [er_ratio, er_combined, er_thresh] = calculateENFactor(par, processedData, fsLocal, wtBP, fBP);
        switch lower(par.EICalculationMethod)
            case 'ratio'
                erOut = er_ratio;
            case 'threshold'
                erOut = er_thresh;
            otherwise
                erOut = er_combined;
        end
        phStat = calculatePH(par, erOut);
        if nargout > 2
            detail = struct('signal',processedData,'frequency',fBP, ...
                'power',abs(wtBP).^2 .* fBP(:),'ratio',er_ratio,'threshold',er_thresh);
        end
    end
function str = logicalToStr(val)
    if islogical(val)
        if val
            str = 'on';
        else
            str = 'off';
        end
    else
        if isempty(val)
            str = 'off';
        else
            str = 'on';
        end
    end
end
function closeGraphicsIfValid(h)
    if isempty(h), return; end
    try
        if isgraphics(h)
            delete(h);
        elseif isvalid(h)
            close(h);
        end
    catch
    end
end
function cwtBank = createAnalysisCWTFilterBank(signalLength, fs, par)
    bpLow  = max(par.lowcut, 0.1);
    bpHigh = min(par.highcut, fs/2 - 1);
    if bpLow >= bpHigh
        bpHigh = bpLow + eps;
    end
    cwtBank = cwtfilterbank( ...
        'SignalLength', signalLength, ...
        'SamplingFrequency', fs, ...
        'Wavelet', 'amor', ...
        'FrequencyLimits', [bpLow bpHigh]);
end
% Apply the original normalized cutoff bounds before zero-phase filtering.
function y = bandPass_manual(x, fs, f1, f2)
    if nargin < 4 || isempty(x) || isempty(fs)
        y = x; return;
    end
    wasRow = isrow(x);
    x = x(:);

    if ~isfinite(f1) || ~isfinite(f2) || f1 >= f2
        y = reshape(x, size(x));
        if wasRow, y = y.'; end
        return;
    end
    Wn1 = max(1e-3, f1/(fs/2));
    Wn2 = min(0.999, f2/(fs/2));
    if Wn1 >= Wn2
        y = reshape(x, size(x));
        if wasRow, y = y.'; end
        return;
    end

    [b,a] = butter(4, [Wn1 Wn2], 'bandpass');
    y = filtfilt(b, a, x);

    if wasRow, y = y.'; end
end

function selectEpisode(fig, inspectEnergy)
    if ~validateAppDataLoaded(fig, {}, 'Review episode'), return; end
    [episode,confirmed] = listdlg('ListString',fig.UserData.episodeNames, ...
        'SelectionMode','single','PromptString','Select an episode');
    if confirmed
        reviewEpisode(fig,episode,inspectEnergy);
    end
end

function reviewEpisode(fig,episode,inspectEnergy)
    % Display the same processing grid, filters and PH input used by SOLI.
    data = fig.UserData;
    selector = findobj(fig,'Type','uidropdown');
    pair = find(strcmp(data.remainingChannels,selector.Value),1);
    assert(~isempty(pair),'Select an available bipolar pair.');
    samples = data.segmentStartPoints(episode):data.segmentEndPoints(episode);
    time = data.time(samples);
    name = sprintf('%s | %s',selector.Value,data.episodeNames{episode});
    if ~inspectEnergy
        % Robust scaling keeps high-amplitude pairs from hiding nearby traces.
        signals = vertcat(data.allActiveData{:,episode});
        scale = max(prctile(abs(signals),95,2),eps);
        offsets = (size(signals,1):-1:1)';
        panel = figure('Name',name,'NumberTitle','off');
        ax = axes(panel);
        plot(ax,seconds(time-time(1)),(signals./scale*0.4 + offsets).');
        yticks(ax,flipud(offsets));
        yticklabels(ax,flip(data.remainingChannels));
        ax.TickLabelInterpreter = 'none';
        xlabel(ax,'Time from episode start (s)');
        ylabel(ax,'Bipolar pairs (individually scaled)');
        ylim(ax,[max(0,offsets(pair)-9) min(numel(offsets)+1,offsets(pair)+9)]);
        title(ax,'Episode waveforms | Pan up or down to view other pairs');
        return
    end
    raw = data.allActiveData{pair,episode};
    assert(all(isfinite(raw)) && any(raw ~= raw(1)), ...
        'This pair is missing or constant in the selected episode.');
    [signal,~,fs] = preprocessEpisodeEpisode({raw},time,data.fs);
    bank = createAnalysisCWTFilterBank(numel(signal),fs,data.par);
    [ph,energy,detail] = computePH_and_ER_forChannel(signal,fs,time,data.par,bank);
    onset = detectOrigIdx(data.par,ph);
    t = (0:numel(signal)-1)/fs;
    panel = figure('Name',name,'NumberTitle','off','Position',[100 100 1050 780]);
    layout = tiledlayout(panel,4,1,'TileSpacing','compact');
    ax(1) = nexttile(layout);
    plot(ax(1),t,detail.signal);
    ylabel(ax(1),'Filtered signal (µV)');
    title(ax(1),name,'Interpreter','none');
    ax(2) = nexttile(layout);
    % Subsample only the display. The energy computation uses every sample.
    indices = 1:max(1,ceil(numel(t)/3500)):numel(t);
    surf(ax(2),t(indices),detail.frequency,10*log10(max(detail.power(:,indices),eps)), ...
        'EdgeColor','none');
    view(ax(2),2);
    axis(ax(2),'tight');
    ax(2).YScale = 'log';
    ylabel(ax(2),'Frequency (Hz)');
    title(ax(2),'Frequency-weighted Morlet power (dB)');
    ax(3) = nexttile(layout);
    plot(ax(3),t,detail.ratio,t,detail.threshold,t,energy);
    legend(ax(3),{'Ratio','Threshold','PH input'},'Location','best');
    ylabel(ax(3),'Energy index');
    ax(4) = nexttile(layout);
    plot(ax(4),t,ph);
    ylabel(ax(4),'PH statistic');
    xlabel(ax(4),'Time from episode start (s)');
    if isfinite(onset)
        xline(ax(4),t(onset),'r--',sprintf('Before QC: %.3f s',t(onset)));
    else
        title(ax(4),'No onset detected before quality control');
    end
    linkaxes(ax,'x');
    xlim(ax(4),[0 t(end)]);
end

function showParameterSettingDialog(fig)
    % Edit all sixteen study settings together and commit only a valid set.
    p = fig.UserData.par;
    fields = {
        'lowcut', 'Lower cutoff (Hz)', [0.1 15]
        'highcut', 'Upper cutoff (Hz)', [40 250]
        'spikeDeletion', 'Remove spikes', []
        'spikeDeletionSD', 'Spike threshold (SD)', [1 5]
        'mode_ENFactor_ratio', 'Ratio frequency band', {'bgta','over40','over60','l5h'}
        'mode_ENFactor_threshold', 'Threshold frequency band', {'threshbeta','thresh40','threshall'}
        'combinedAlpha', 'Hybrid weight', [0 1]
        'baseDuration_ENFactor', 'Baseline (s)', [10 30]
        'minusPenalty', 'Negative-deviation penalty', [1 50]
        'peakThreshold', 'Relative peak threshold', [0.2 0.9]
        'detectOriginThreshold', 'Relative onset threshold', [0.0001 0.1]
        'detectPeakLow', 'Lower hysteresis threshold', [0.01 0.8]
        'detectPeakHigh', 'Upper hysteresis threshold', [0.1 0.9]
        'numPeaks', 'Exclude at this peak count', [2 10]
        'omitLowPHmax_EI', 'Low PH maximum percentile', [0 75]
        'seizureWindow', 'Post-onset window (s)', [1 10]
    };
    dlg = uifigure('Name','TAILOR Settings','Position',[150 100 490 645], ...
        'WindowStyle','modal');
    grid = uigridlayout(dlg,[size(fields,1)+2,2]);
    grid.ColumnWidth = {'1x',155};
    grid.RowHeight = repmat({26},1,size(fields,1)+2);
    grid.RowSpacing = 8;
    caption = uilabel(grid,'Text',['Energy calculation: ' p.EICalculationMethod], ...
        'FontWeight','bold');
    caption.Layout.Column = [1 2];
    controls = struct();
    for k = 1:size(fields,1)
        key = fields{k,1};
        options = fields{k,3};
        uilabel(grid,'Text',fields{k,2});
        if iscell(options)
            input = uidropdown(grid,'Items',options,'Value',lower(p.(key)));
        elseif isempty(options)
            input = uicheckbox(grid,'Text','Enabled','Value',p.(key));
        else
            input = uieditfield(grid,'numeric','Limits',options,'Value',p.(key));
        end
        input.Tag = key;
        controls.(key) = input;
    end
    controls.numPeaks.RoundFractionalValues = 'on';
    if strcmpi(p.EICalculationMethod,'ratio')
        controls.combinedAlpha.Enable = 'off';
        controls.mode_ENFactor_threshold.Enable = 'off';
    end
    uibutton(grid,'Text','Cancel','ButtonPushedFcn',@(~,~) delete(dlg));
    uibutton(grid,'Text','Apply','ButtonPushedFcn',@applySettings);

    function applySettings(~,~)
        next = p;
        for j = 1:size(fields,1)
            field = fields{j,1};
            next.(field) = controls.(field).Value;
        end
        if next.detectPeakLow >= next.detectPeakHigh
            uialert(dlg,'Set the lower threshold below the upper threshold.', ...
                'Hysteresis Thresholds');
            return
        end
        fig.UserData.par = next;
        fig.UserData.reportCache = [];
        delete(dlg)
    end
end
