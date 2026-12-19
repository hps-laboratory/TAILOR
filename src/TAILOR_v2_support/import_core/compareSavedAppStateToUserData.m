function comparison = compareSavedAppStateToUserData(savedAppState, userData, options)
%compareSavedAppStateToUserData Compare saved menu/data state to UserData.

    if nargin < 1 || isempty(savedAppState)
        savedAppState = struct();
    end
    if nargin < 2 || isempty(userData)
        userData = struct();
    end
    if nargin < 3 || isempty(options)
        options = struct(); %#ok<NASGU>
    end

    comparison = struct();
    comparison.valid = true;
    comparison.hasSavedAppState = isstruct(savedAppState) && ...
        ~isempty(fieldnames(savedAppState));
    comparison.matchedFields = strings(0, 1);
    comparison.mismatchedFields = strings(0, 1);
    comparison.correctedFields = strings(0, 1);
    comparison.uncorrectedFields = strings(0, 1);
    comparison.warnings = strings(0, 1);
    comparison.errors = strings(0, 1);

    if ~comparison.hasSavedAppState
        comparison.warnings(end + 1, 1) = ...
            "savedAppState is missing; restore used legacy operation-history replay only.";
        return;
    end
    if ~isstruct(userData)
        comparison.valid = false;
        comparison.errors(end + 1, 1) = "userData is not a struct.";
        return;
    end

    comparison = localCompareCellstr(comparison, savedAppState, userData, ...
        'remainingChannels');
    comparison = localCompareCellstr(comparison, savedAppState, userData, ...
        'pairChannels');
    comparison = localCompareCellstr(comparison, savedAppState, userData, ...
        'episodeNames');
    comparison = localCompareNumeric(comparison, savedAppState, userData, ...
        'numEpisodes');
    comparison = localCompareNumeric(comparison, savedAppState, userData, ...
        'segmentStartPoints');
    comparison = localCompareNumeric(comparison, savedAppState, userData, ...
        'segmentEndPoints');
    comparison = localCompareNumeric(comparison, savedAppState, userData, ...
        'episodeFileMap');
    comparison = localCompareSize(comparison, savedAppState, userData, ...
        'allActiveDataSize', 'allActiveData');
    comparison = localCompareSize(comparison, savedAppState, userData, ...
        'rawDataSize', 'rawData');
    comparison = localCompareZeroMask(comparison, savedAppState, userData);

    comparison.valid = isempty(comparison.errors) && isempty(comparison.mismatchedFields);
end

function comparison = localCompareCellstr(comparison, savedAppState, userData, fieldName)
    if ~isfield(savedAppState, fieldName) || isempty(savedAppState.(fieldName))
        comparison.warnings(end + 1, 1) = fieldName + " missing in savedAppState.";
        return;
    end
    savedValue = localToCellstr(savedAppState.(fieldName));
    currentValue = {};
    if isfield(userData, fieldName) && ~isempty(userData.(fieldName))
        currentValue = localToCellstr(userData.(fieldName));
    end
    comparison = localRecordComparison(comparison, fieldName, ...
        isequal(savedValue(:), currentValue(:)));
end

function comparison = localCompareNumeric(comparison, savedAppState, userData, fieldName)
    if ~isfield(savedAppState, fieldName) || isempty(savedAppState.(fieldName))
        return;
    end
    currentValue = [];
    if isfield(userData, fieldName) && ~isempty(userData.(fieldName))
        currentValue = userData.(fieldName);
    end
    comparison = localRecordComparison(comparison, fieldName, ...
        isequaln(savedAppState.(fieldName), currentValue));
end

function comparison = localCompareSize(comparison, savedAppState, userData, ...
        savedFieldName, userDataFieldName)
    if ~isfield(savedAppState, savedFieldName) || isempty(savedAppState.(savedFieldName))
        return;
    end
    currentSize = [];
    if isfield(userData, userDataFieldName) && ~isempty(userData.(userDataFieldName))
        currentSize = size(userData.(userDataFieldName));
    end
    comparison = localRecordComparison(comparison, savedFieldName, ...
        isequal(savedAppState.(savedFieldName), currentSize));
end

function comparison = localCompareZeroMask(comparison, savedAppState, userData)
    if ~isfield(savedAppState, 'zeroedEpisodeChannelMask') || ...
            isempty(savedAppState.zeroedEpisodeChannelMask)
        return;
    end
    currentMask = localZeroedEpisodeChannelMask(userData);
    comparison = localRecordComparison(comparison, 'zeroedEpisodeChannelMask', ...
        isequal(savedAppState.zeroedEpisodeChannelMask, currentMask));
end

function comparison = localRecordComparison(comparison, fieldName, isMatch)
    if isMatch
        comparison.matchedFields(end + 1, 1) = string(fieldName);
    else
        comparison.mismatchedFields(end + 1, 1) = string(fieldName);
    end
end

function value = localToCellstr(value)
    if isstring(value)
        value = cellstr(value(:));
    elseif ischar(value)
        value = {value};
    elseif iscell(value)
        value = cellstr(string(value(:)));
    else
        value = cellstr(string(value(:)));
    end
end

function mask = localZeroedEpisodeChannelMask(userData)
    mask = false(0, 0);
    if ~isstruct(userData) || ~isfield(userData, 'allActiveData') || ...
            isempty(userData.allActiveData) || ~iscell(userData.allActiveData)
        return;
    end
    data = userData.allActiveData;
    [nChannels, nEpisodes] = size(data);
    mask = false(nEpisodes, nChannels);
    for iChannel = 1:nChannels
        for iEpisode = 1:nEpisodes
            x = data{iChannel, iEpisode};
            mask(iEpisode, iChannel) = isnumeric(x) && ~isempty(x) && ...
                all(isfinite(x(:))) && all(x(:) == 0);
        end
    end
end
