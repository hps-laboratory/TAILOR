function diagnostics = saveFinalStateAtomic(filePath, finalState, options)
%saveFinalStateAtomic Save finalState without corrupting an existing log.

    if nargin < 1 || isempty(filePath)
        error('TAILOR:InvalidSavePath', 'Output file path is empty.');
    end
    if nargin < 3 || isempty(options)
        options = struct();
    end
    if ~isstruct(finalState)
        error('TAILOR:InvalidFinalState', 'finalState must be a struct.');
    end

    filePath = char(string(filePath));
    [folderPath, fileName, ext] = fileparts(filePath);
    if isempty(folderPath)
        folderPath = pwd;
    end
    if isempty(ext)
        ext = '.mat';
        filePath = fullfile(folderPath, [fileName ext]);
    end
    if ~isfolder(folderPath)
        error('TAILOR:InvalidSavePath', 'Output folder does not exist: %s', folderPath);
    end

    tmpPath = fullfile(folderPath, [fileName '.tmp' ext]);
    bakPath = fullfile(folderPath, [fileName '.bak' ext]);
    makeBackup = localGetOption(options, 'makeBackup', false);

    cleanupObj = onCleanup(@() localDeleteIfExists(tmpPath));
    save(tmpPath, 'finalState', '-mat');

    loaded = load(tmpPath, 'finalState');
    if ~isfield(loaded, 'finalState') || ~isstruct(loaded.finalState)
        error('TAILOR:SaveVerificationFailed', 'Saved file does not contain a valid finalState.');
    end

    backupCreated = false;
    if isfile(filePath) && makeBackup
        copyfile(filePath, bakPath, 'f');
        backupCreated = true;
    end
    movefile(tmpPath, filePath, 'f');

    diagnostics = struct();
    diagnostics.filePath = filePath;
    diagnostics.backupPath = bakPath;
    diagnostics.backupCreated = backupCreated;
    diagnostics.savedAt = char(datetime('now', 'Format', 'yyyy-MM-dd HH:mm:ss.SSS'));

    clear cleanupObj
end

function localDeleteIfExists(filePath)
    if isfile(filePath)
        delete(filePath);
    end
end

function value = localGetOption(options, fieldName, defaultValue)
    value = defaultValue;
    if isstruct(options) && isfield(options, fieldName) && ~isempty(options.(fieldName))
        value = options.(fieldName);
    end
end
