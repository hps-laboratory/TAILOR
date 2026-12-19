function finalState = prepareFinalStateForSave(finalState, userData, options)
%prepareFinalStateForSave Add persistence metadata before writing log files.

    if nargin < 1 || isempty(finalState)
        finalState = struct();
    end
    if nargin < 2 || isempty(userData)
        userData = struct();
    end
    if nargin < 3 || isempty(options)
        options = struct();
    end
    if ~isstruct(finalState)
        error('TAILOR:InvalidFinalState', 'finalState must be a struct.');
    end

    finalState.schemaVersion = localGetOption(options, 'schemaVersion', 1);
    finalState.tailorVersion = localGetOption(options, 'tailorVersion', 'TAILOR_HITL_Project');
    finalState.savedAt = char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss.SSS'));
    finalState.matlabVersion = version;
    finalState.platform = computer;

    readerBackend = localFirstNonEmpty( ...
        localGetField(userData, 'importReaderBackend', []), ...
        localGetField(userData, 'lastImportReaderInfo', []), ...
        localGetField(finalState, 'readerBackend', []), ...
        localGetOption(options, 'readerBackend', 'unknown'));
    if isstruct(readerBackend) && isfield(readerBackend, 'backend')
        readerBackend = readerBackend.backend;
    end
    finalState.readerBackend = char(string(readerBackend));

    finalState.readerWarnings = localCollectReaderWarnings(userData, finalState);
    finalState.sourceFiles = localBuildSourceFiles(finalState);
    if localHasAppStateFields(userData)
        finalState.savedAppState = buildFinalStateSavedAppState(userData, options);
    elseif ~isfield(finalState, 'savedAppState')
        finalState.savedAppState = struct();
    end
end

function sourceFiles = localBuildSourceFiles(finalState)
    absList = localGetField(finalState, 'loadedFileNames', {});
    relList = localGetField(finalState, 'loadedFileNamesRel', {});
    absList = localToCell(absList);
    relList = localToCell(relList);
    n = max(numel(absList), numel(relList));

    sourceFiles = repmat(struct( ...
        'absolutePath', '', ...
        'relativePath', '', ...
        'fileName', '', ...
        'parentFolder', '', ...
        'bytes', NaN, ...
        'modifiedTime', '', ...
        'exists', false), n, 1);

    for i = 1:n
        absPath = '';
        relPath = '';
        if i <= numel(absList) && ~isempty(absList{i}), absPath = char(string(absList{i})); end
        if i <= numel(relList) && ~isempty(relList{i}), relPath = char(string(relList{i})); end
        [parentFolder, fileName, ext] = fileparts(absPath);
        sourceFiles(i).absolutePath = absPath;
        sourceFiles(i).relativePath = relPath;
        sourceFiles(i).fileName = [fileName ext];
        [~, parentName] = fileparts(parentFolder);
        sourceFiles(i).parentFolder = parentName;

        if ~isempty(absPath) && isfile(absPath)
            info = dir(absPath);
            sourceFiles(i).exists = true;
            sourceFiles(i).bytes = info.bytes;
            sourceFiles(i).modifiedTime = info.date;
        end
    end
end

function warningsOut = localCollectReaderWarnings(userData, finalState)
    warningsOut = strings(0, 1);
    if isfield(userData, 'lastImportReaderInfo') && isstruct(userData.lastImportReaderInfo) && ...
            isfield(userData.lastImportReaderInfo, 'readerWarnings')
        warningsOut = [warningsOut; string(userData.lastImportReaderInfo.readerWarnings(:))];
    end
    if isfield(finalState, 'readerWarnings') && ~isempty(finalState.readerWarnings)
        warningsOut = [warningsOut; string(finalState.readerWarnings(:))];
    end
    warningsOut = warningsOut(strlength(warningsOut) > 0);
    warningsOut = unique(warningsOut, 'stable');
end

function value = localGetOption(options, fieldName, defaultValue)
    value = defaultValue;
    if isstruct(options) && isfield(options, fieldName) && ~isempty(options.(fieldName))
        value = options.(fieldName);
    end
end

function value = localGetField(s, fieldName, defaultValue)
    value = defaultValue;
    if isstruct(s) && isfield(s, fieldName) && ~isempty(s.(fieldName))
        value = s.(fieldName);
    end
end

function value = localFirstNonEmpty(varargin)
    value = [];
    for i = 1:nargin
        if ~isempty(varargin{i})
            value = varargin{i};
            return;
        end
    end
end

function value = localToCell(value)
    if isstring(value)
        value = cellstr(value);
    elseif ischar(value)
        value = {value};
    elseif isempty(value)
        value = {};
    elseif ~iscell(value)
        value = num2cell(value);
    end
    value = value(:);
end

function tf = localHasAppStateFields(userData)
    tf = isstruct(userData) && ( ...
        isfield(userData, 'remainingChannels') || ...
        isfield(userData, 'episodeNames') || ...
        isfield(userData, 'allActiveData'));
end
