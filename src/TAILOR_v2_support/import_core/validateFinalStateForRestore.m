function diagnostics = validateFinalStateForRestore(finalState, options)
%validateFinalStateForRestore Check saved state before applying it to GUI.

    if nargin < 2 || isempty(options)
        options = struct();
    end

    diagnostics = struct();
    diagnostics.valid = true;
    diagnostics.errors = strings(0, 1);
    diagnostics.warnings = strings(0, 1);
    diagnostics.numSourceFiles = 0;
    diagnostics.numExistingSourceFiles = 0;

    if ~isstruct(finalState)
        diagnostics.valid = false;
        diagnostics.errors(end + 1, 1) = "finalState is not a struct.";
        return;
    end

    if ~isfield(finalState, 'schemaVersion') || isempty(finalState.schemaVersion)
        diagnostics.warnings(end + 1, 1) = "schemaVersion is missing.";
    end
    if ~isfield(finalState, 'loadedFileNames')
        diagnostics.valid = false;
        diagnostics.errors(end + 1, 1) = "loadedFileNames is missing.";
    else
        files = localToCell(finalState.loadedFileNames);
        diagnostics.numSourceFiles = numel(files);
        existsMask = cellfun(@(p) ~isempty(p) && isfile(p), files);
        diagnostics.numExistingSourceFiles = sum(existsMask);
        requireExisting = localGetOption(options, 'requireExistingSourceFiles', false);
        if requireExisting && any(~existsMask)
            diagnostics.valid = false;
            diagnostics.errors(end + 1, 1) = "One or more source files do not exist.";
        elseif any(~existsMask)
            diagnostics.warnings(end + 1, 1) = "One or more source files do not exist yet.";
        end
    end

    if isfield(finalState, 'par') && ~isstruct(finalState.par)
        diagnostics.valid = false;
        diagnostics.errors(end + 1, 1) = "finalState.par exists but is not a struct.";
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

