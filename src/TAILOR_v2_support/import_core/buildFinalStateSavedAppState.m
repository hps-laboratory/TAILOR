function savedAppState = buildFinalStateSavedAppState(userData, options)
%buildFinalStateSavedAppState Capture lightweight app state for log restore.

    if nargin < 1 || isempty(userData)
        userData = struct();
    end
    if nargin < 2 || isempty(options)
        options = struct(); %#ok<NASGU>
    end
    if ~isstruct(userData)
        error('TAILOR:InvalidUserData', 'userData must be a struct.');
    end

    remainingChannels = localCellstrField(userData, 'remainingChannels');
    pairChannels = localCellstrField(userData, 'pairChannels');
    if isempty(pairChannels)
        pairChannels = remainingChannels;
    end
    episodeNames = localCellstrField(userData, 'episodeNames');

    savedAppState = struct();
    savedAppState.remainingChannels = remainingChannels;
    savedAppState.pairChannels = pairChannels;
    savedAppState.episodeNames = episodeNames;
    savedAppState.numEpisodes = localNumericField(userData, 'numEpisodes', numel(episodeNames));
    savedAppState.segmentStartPoints = localNumericField(userData, 'segmentStartPoints', []);
    savedAppState.segmentEndPoints = localNumericField(userData, 'segmentEndPoints', []);
    savedAppState.episodeFileMap = localNumericField(userData, 'episodeFileMap', []);
    savedAppState.fs = localNumericField(userData, 'fs', NaN);
    savedAppState.timeLength = localLengthField(userData, 'time');
    savedAppState.allActiveDataSize = localSizeField(userData, 'allActiveData');
    savedAppState.rawDataSize = localSizeField(userData, 'rawData');
    savedAppState.allMonoChannels = localCellstrField(userData, 'allMonoChannels');
    savedAppState.channelDropdownItems = remainingChannels;
    savedAppState.channelDropdownValue = localDropdownValue(userData, remainingChannels);
    savedAppState.episodeDropdownItems = episodeNames;
    savedAppState.episodeDropdownValue = localDropdownValue(userData, episodeNames);
    savedAppState.zeroedEpisodeChannelMask = localZeroedEpisodeChannelMask(userData);
    savedAppState.zeroedEpisodeChannelLabels = localZeroedEpisodeChannelLabels( ...
        savedAppState.zeroedEpisodeChannelMask, episodeNames, remainingChannels);
    savedAppState.savedAt = char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss.SSS'));
end

function value = localCellstrField(s, fieldName)
    value = {};
    if ~isstruct(s) || ~isfield(s, fieldName) || isempty(s.(fieldName))
        return;
    end
    raw = s.(fieldName);
    if isstring(raw)
        value = cellstr(raw(:));
    elseif ischar(raw)
        value = {raw};
    elseif iscell(raw)
        value = cellstr(string(raw(:)));
    else
        value = cellstr(string(raw(:)));
    end
    value = value(:).';
end

function value = localNumericField(s, fieldName, defaultValue)
    value = defaultValue;
    if isstruct(s) && isfield(s, fieldName) && ~isempty(s.(fieldName)) && ...
            isnumeric(s.(fieldName))
        value = s.(fieldName);
    end
end

function value = localLengthField(s, fieldName)
    value = NaN;
    if isstruct(s) && isfield(s, fieldName) && ~isempty(s.(fieldName))
        value = numel(s.(fieldName));
    end
end

function value = localSizeField(s, fieldName)
    value = [];
    if isstruct(s) && isfield(s, fieldName) && ~isempty(s.(fieldName))
        value = size(s.(fieldName));
    end
end

function value = localDropdownValue(userData, items)
    value = '';
    candidateFields = {'selectedChannel', 'selectedEpisode', 'currentChannel', ...
        'currentEpisode'};
    for iField = 1:numel(candidateFields)
        name = candidateFields{iField};
        if isfield(userData, name) && ~isempty(userData.(name))
            candidate = char(string(userData.(name)));
            if isempty(items) || any(strcmp(items, candidate))
                value = candidate;
                return;
            end
        end
    end
    if ~isempty(items)
        value = items{1};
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

function labels = localZeroedEpisodeChannelLabels(mask, episodeNames, channelNames)
    labels = struct('episode', {}, 'channel', {}, 'episodeIndex', {}, 'channelIndex', {});
    if isempty(mask)
        return;
    end
    [episodeIdx, channelIdx] = find(mask);
    for iItem = 1:numel(episodeIdx)
        e = episodeIdx(iItem);
        c = channelIdx(iItem);
        item = struct();
        item.episode = localNameAt(episodeNames, e);
        item.channel = localNameAt(channelNames, c);
        item.episodeIndex = e;
        item.channelIndex = c;
        labels(end + 1, 1) = item; %#ok<AGROW>
    end
end

function name = localNameAt(names, idx)
    name = '';
    if idx >= 1 && idx <= numel(names)
        name = names{idx};
    end
end
