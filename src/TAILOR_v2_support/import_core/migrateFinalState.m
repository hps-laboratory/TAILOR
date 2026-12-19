function [finalState, diagnostics] = migrateFinalState(finalState, options)
%migrateFinalState Normalize old saved finalState structures.

    if nargin < 2 || isempty(options)
        options = struct();
    end
    if ~isstruct(finalState)
        error('TAILOR:InvalidFinalState', 'finalState must be a struct.');
    end

    diagnostics = struct();
    diagnostics.migrationApplied = false;
    diagnostics.fromSchemaVersion = [];
    diagnostics.toSchemaVersion = localGetOption(options, 'schemaVersion', 1);
    diagnostics.warnings = strings(0, 1);

    if isfield(finalState, 'schemaVersion') && ~isempty(finalState.schemaVersion)
        diagnostics.fromSchemaVersion = finalState.schemaVersion;
    else
        diagnostics.fromSchemaVersion = 0;
        diagnostics.migrationApplied = true;
        diagnostics.warnings(end + 1, 1) = "schemaVersion missing; treated as legacy finalState.";
    end

    if ~isfield(finalState, 'loadedFileNames') || isempty(finalState.loadedFileNames)
        finalState.loadedFileNames = {};
        diagnostics.warnings(end + 1, 1) = "loadedFileNames missing or empty.";
    end
    if ~isfield(finalState, 'loadedFileNamesRel') || isempty(finalState.loadedFileNamesRel)
        finalState.loadedFileNamesRel = localBasenameList(finalState.loadedFileNames);
        diagnostics.migrationApplied = true;
    end

    if ~isfield(finalState, 'deletedEpisodes'), finalState.deletedEpisodes = {}; end
    if ~isfield(finalState, 'deletedChannels'), finalState.deletedChannels = {}; end
    if ~isfield(finalState, 'deletedAsEpisodeChannels'), finalState.deletedAsEpisodeChannels = {}; end
    if ~isfield(finalState, 'editedChannels'), finalState.editedChannels = {}; end
    if ~isfield(finalState, 'entryList'), finalState.entryList = {}; end
    if ~isfield(finalState, 'targetList'), finalState.targetList = {}; end
    if ~isfield(finalState, 'usedChannels'), finalState.usedChannels = {}; end

    finalState.schemaVersion = diagnostics.toSchemaVersion;
    if ~isfield(finalState, 'tailorVersion') || isempty(finalState.tailorVersion)
        finalState.tailorVersion = 'TAILOR_HITL_Project';
    end
    if ~isfield(finalState, 'readerBackend') || isempty(finalState.readerBackend)
        finalState.readerBackend = 'unknown';
    end
    if ~isfield(finalState, 'readerWarnings') || isempty(finalState.readerWarnings)
        finalState.readerWarnings = strings(0, 1);
    end
    if ~isfield(finalState, 'sourceFiles') || isempty(finalState.sourceFiles)
        finalState = prepareFinalStateForSave(finalState, struct(), options);
        diagnostics.migrationApplied = true;
    end
    if ~isfield(finalState, 'savedAppState') || isempty(finalState.savedAppState) || ...
            (isstruct(finalState.savedAppState) && isempty(fieldnames(finalState.savedAppState)))
        finalState.savedAppState = struct();
        diagnostics.migrationApplied = true;
        diagnostics.warnings(end + 1, 1) = ...
            "savedAppState missing; legacy operation-history replay will be used.";
    end
end

function relList = localBasenameList(absList)
    absList = localToCell(absList);
    relList = cell(numel(absList), 1);
    for i = 1:numel(absList)
        [~, name, ext] = fileparts(char(string(absList{i})));
        relList{i} = [name ext];
    end
end

function value = localGetOption(options, fieldName, defaultValue)
    value = defaultValue;
    if isstruct(options) && isfield(options, fieldName) && ~isempty(options.(fieldName))
        value = options.(fieldName);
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
