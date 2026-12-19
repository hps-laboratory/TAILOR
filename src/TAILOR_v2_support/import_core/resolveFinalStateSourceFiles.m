function [absListOut, relListOut, diagnostics] = resolveFinalStateSourceFiles(absListIn, relListIn, baseDirs)
%resolveFinalStateSourceFiles Resolve saved source-file paths across machines.

    if nargin < 1 || isempty(absListIn), absListIn = {}; end
    if nargin < 2 || isempty(relListIn), relListIn = {}; end
    if nargin < 3 || isempty(baseDirs), baseDirs = {pwd}; end

    absListIn = localToCell(absListIn);
    relListIn = localToCell(relListIn);
    baseDirs = localToCell(baseDirs);

    N = max(numel(absListIn), numel(relListIn));
    absListOut = cell(N, 1);
    relListOut = cell(N, 1);
    resolved = false(N, 1);
    changed = false(N, 1);

    for i = 1:N
        absSaved = '';
        relSaved = '';
        if i <= numel(absListIn) && ~isempty(absListIn{i}), absSaved = char(string(absListIn{i})); end
        if i <= numel(relListIn) && ~isempty(relListIn{i}), relSaved = char(string(relListIn{i})); end

        if ~isempty(absSaved) && isfile(absSaved)
            absListOut{i} = absSaved;
            relListOut{i} = relSaved;
            resolved(i) = true;
            continue;
        end

        cands = localBuildCandidates(absSaved, relSaved, baseDirs);
        found = '';
        for k = 1:numel(cands)
            if isfile(cands{k})
                found = cands{k};
                break;
            end
        end

        if ~isempty(found)
            absListOut{i} = found;
            relListOut{i} = localMakeRelativePath(found, baseDirs, relSaved);
            resolved(i) = true;
            changed(i) = ~strcmp(found, absSaved);
        else
            absListOut{i} = absSaved;
            relListOut{i} = relSaved;
        end
    end

    diagnostics = struct();
    diagnostics.numInputFiles = N;
    diagnostics.numResolvedFiles = sum(resolved);
    diagnostics.numMissingFiles = sum(~resolved);
    diagnostics.resolvedMask = resolved;
    diagnostics.changedMask = changed;
    diagnostics.missingFiles = absListOut(~resolved);
end

function cands = localBuildCandidates(absSaved, relSaved, baseDirs)
    cands = {};
    if ~isempty(relSaved)
        for b = 1:numel(baseDirs)
            cands{end+1} = fullfile(baseDirs{b}, relSaved); %#ok<AGROW>
        end
    end

    if ~isempty(absSaved)
        [leaf, lastFolder] = localSplitSavedPath(absSaved);
        if ~isempty(leaf)
            for b = 1:numel(baseDirs)
                cands{end+1} = fullfile(baseDirs{b}, leaf); %#ok<AGROW>
                if ~isempty(lastFolder)
                    cands{end+1} = fullfile(baseDirs{b}, lastFolder, leaf); %#ok<AGROW>
                end
            end
        end
    end

    if ~isempty(cands)
        cands = unique(cands, 'stable');
    end
end

function [leaf, lastFolder] = localSplitSavedPath(savedPath)
    savedPath = char(string(savedPath));
    savedPath = strrep(savedPath, '\', '/');
    parts = regexp(savedPath, '/', 'split');
    parts = parts(~cellfun('isempty', parts));

    leaf = '';
    lastFolder = '';
    if isempty(parts)
        return;
    end

    leaf = parts{end};
    if numel(parts) >= 2
        lastFolder = parts{end-1};
    end
end

function relPath = localMakeRelativePath(absPath, baseDirs, fallbackRel)
    relPath = fallbackRel;
    for b = 1:numel(baseDirs)
        bd = char(string(baseDirs{b}));
        prefix = [bd filesep];
        if strncmpi(absPath, prefix, numel(prefix))
            relPath = absPath(numel(prefix)+1:end);
            return;
        end
    end
end

function value = localToCell(value)
    if isstring(value)
        value = cellstr(value);
    elseif ischar(value)
        value = {value};
    elseif ~iscell(value)
        value = num2cell(value);
    end
    value = value(:);
end

