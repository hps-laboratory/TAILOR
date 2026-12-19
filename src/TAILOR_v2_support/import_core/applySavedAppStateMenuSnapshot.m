function diagnostics = applySavedAppStateMenuSnapshot(fig, savedAppState, options)
%applySavedAppStateMenuSnapshot Align lightweight menu state after restore.

    if nargin < 3 || isempty(options)
        options = struct(); %#ok<NASGU>
    end
    diagnostics = struct();
    diagnostics.comparisonBefore = struct();
    diagnostics.comparisonAfter = struct();
    diagnostics.correctedFields = strings(0, 1);
    diagnostics.warnings = strings(0, 1);
    diagnostics.errors = strings(0, 1);

    if nargin < 1 || isempty(fig) || ~isvalid(fig) || ~isprop(fig, 'UserData')
        diagnostics.errors(end + 1, 1) = "fig.UserData is unavailable.";
        return;
    end
    if nargin < 2 || isempty(savedAppState) || ~isstruct(savedAppState) || ...
            isempty(fieldnames(savedAppState))
        diagnostics.comparisonAfter = compareSavedAppStateToUserData(struct(), fig.UserData);
        diagnostics.warnings = diagnostics.comparisonAfter.warnings;
        return;
    end

    diagnostics.comparisonBefore = compareSavedAppStateToUserData( ...
        savedAppState, fig.UserData);
    [fig.UserData, corrections, warnings] = localApplySafeCorrections( ...
        fig.UserData, savedAppState);
    diagnostics.correctedFields = corrections;
    diagnostics.warnings = [diagnostics.warnings; warnings];
    localUpdateDropdowns(fig, savedAppState);
    diagnostics.comparisonAfter = compareSavedAppStateToUserData( ...
        savedAppState, fig.UserData);
end

function [userData, corrections, warnings] = localApplySafeCorrections(userData, savedAppState)
    corrections = strings(0, 1);
    warnings = strings(0, 1);
    if ~isstruct(userData)
        warnings(end + 1, 1) = "userData is not a struct.";
        return;
    end

    [nChannels, nEpisodes] = localActiveDataSize(userData);
    savedChannels = localCellstrField(savedAppState, 'remainingChannels');
    if ~isempty(savedChannels) && (isnan(nChannels) || numel(savedChannels) == nChannels)
        userData.remainingChannels = savedChannels;
        userData.pairChannels = localCellstrField(savedAppState, 'pairChannels');
        if isempty(userData.pairChannels)
            userData.pairChannels = savedChannels;
        end
        corrections(end + 1, 1) = "remainingChannels";
        corrections(end + 1, 1) = "pairChannels";
    elseif ~isempty(savedChannels)
        warnings(end + 1, 1) = "remainingChannels snapshot count does not match allActiveData.";
    end

    savedEpisodes = localCellstrField(savedAppState, 'episodeNames');
    if ~isempty(savedEpisodes) && (isnan(nEpisodes) || numel(savedEpisodes) == nEpisodes)
        userData.episodeNames = savedEpisodes;
        userData.numEpisodes = numel(savedEpisodes);
        corrections(end + 1, 1) = "episodeNames";
        corrections(end + 1, 1) = "numEpisodes";
    elseif ~isempty(savedEpisodes)
        warnings(end + 1, 1) = "episodeNames snapshot count does not match allActiveData.";
    end

    if isfield(savedAppState, 'zeroedEpisodeChannelMask') && ...
            ~isempty(savedAppState.zeroedEpisodeChannelMask)
        [userData, didApplyZeroMask, zeroWarnings] = localApplyZeroMask( ...
            userData, savedAppState.zeroedEpisodeChannelMask);
        warnings = [warnings; zeroWarnings];
        if didApplyZeroMask
            corrections(end + 1, 1) = "zeroedEpisodeChannelMask";
        end
    end
end

function [nChannels, nEpisodes] = localActiveDataSize(userData)
    nChannels = NaN;
    nEpisodes = NaN;
    if isstruct(userData) && isfield(userData, 'allActiveData') && ...
            ~isempty(userData.allActiveData)
        sz = size(userData.allActiveData);
        nChannels = sz(1);
        if numel(sz) >= 2
            nEpisodes = sz(2);
        end
    end
end

function [userData, didApply, warnings] = localApplyZeroMask(userData, mask)
    didApply = false;
    warnings = strings(0, 1);
    if ~isfield(userData, 'allActiveData') || ~iscell(userData.allActiveData)
        warnings(end + 1, 1) = "Cannot apply zeroedEpisodeChannelMask without allActiveData.";
        return;
    end
    [nChannels, nEpisodes] = size(userData.allActiveData);
    if ~isequal(size(mask), [nEpisodes, nChannels])
        warnings(end + 1, 1) = "zeroedEpisodeChannelMask size does not match allActiveData.";
        return;
    end
    [episodeIdx, channelIdx] = find(mask);
    for iItem = 1:numel(episodeIdx)
        e = episodeIdx(iItem);
        c = channelIdx(iItem);
        x = userData.allActiveData{c, e};
        if isnumeric(x)
            userData.allActiveData{c, e} = zeros(size(x), 'like', x);
            didApply = true;
        end
    end
end

function localUpdateDropdowns(fig, savedAppState)
    dropdowns = findobj(fig, 'Type', 'uidropdown');
    if isempty(dropdowns)
        return;
    end
    channelItems = localCellstrField(savedAppState, 'channelDropdownItems');
    if isempty(channelItems)
        channelItems = localCellstrField(savedAppState, 'remainingChannels');
    end
    channelValue = localCharField(savedAppState, 'channelDropdownValue', '');
    if isempty(channelValue) && ~isempty(channelItems)
        channelValue = channelItems{1};
    end
    for iDrop = 1:numel(dropdowns)
        try
            if ~isempty(channelItems)
                dropdowns(iDrop).Items = channelItems;
                if any(strcmp(channelItems, channelValue))
                    dropdowns(iDrop).Value = channelValue;
                else
                    dropdowns(iDrop).Value = channelItems{1};
                end
                dropdowns(iDrop).Enable = 'on';
            end
        catch
        end
    end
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

function value = localCharField(s, fieldName, defaultValue)
    value = defaultValue;
    if isstruct(s) && isfield(s, fieldName) && ~isempty(s.(fieldName))
        value = char(string(s.(fieldName)));
    end
end
