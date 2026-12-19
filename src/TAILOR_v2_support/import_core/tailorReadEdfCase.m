function state = tailorReadEdfCase(files, notchHz, contactNames)
% One continuous monopolar EDF/EDF+C clip per episode. A contact allowlist
% contains a single column 'name' (one physical contact per line).
files = string(files);
files = files(:);
assert(~isempty(files) && all(isfile(files)) && numel(unique(files))==numel(files), ...
    'Select existing EDF files for one patient. Select each file only once.');
if nargin < 3, contactNames = []; end
episodes = cell(numel(files),1);
caseIDs = strings(size(files));
for e = 1:numel(files)
    [folder,stem,ext] = fileparts(files(e));
    assert(strcmpi(ext,'.edf'),'Expected an EDF file: %s',files(e));
    subject = regexp(char(stem),'^sub-[^_]+','match','once');
    if ~isempty(subject), caseIDs(e) = string(subject); end
    info = edfinfo(files(e));
    assert(~contains(info.Reserved,'EDF+D','IgnoreCase',true), ...
        'Split the discontinuous EDF+D recording into continuous episode files before importing it.');
    labels = strip(info.SignalLabels);
    normalized = strip(regexprep(labels,'(?i)^EEG\s+|\s*-REF$',''));
    listFile = fullfile(folder,regexprep(stem,'_ieeg$','')+"_tailor_contacts.tsv");
    if isfile(listFile)
        names = readlines(listFile, 'EmptyLineRule','skip');
        assert(~isempty(names) && strip(names(1))=="name",'Invalid contact list: %s',listFile);
        names = strip(names(2:end));
    elseif ~isempty(contactNames)
        names = string(contactNames);
        names = names(:);
    else
        error('TAILOR:MissingEDFContacts', ...
            'Supply monopolar SEEG contact names or the contact list %s.',listFile);
    end
    assert(~isempty(names) && numel(unique(names))==numel(names),'Invalid or duplicate contact names.');
    [exists,idx] = ismember(names,normalized);
    assert(all(exists),'The following contacts are missing from %s: %s',stem,strjoin(names(~exists),', '));
    assert(nnz(ismember(normalized,names))==numel(names),'Ambiguous EDF channel labels in %s.',stem);
    token = regexp(cellstr(names),'^(.+?)([0-9]+)$','tokens','once');
    assert(all(~cellfun('isempty',token)),'Contact labels must end in a contact number.');
    shaft = string(cellfun(@(x)x{1},token,'UniformOutput',false));
    number = cellfun(@(x)str2double(x{2}),token);
    contacts = sortrows(table(shaft,number,names,idx),{'shaft','number'});
    gaps = diff(contacts.number);
    same = contacts.shaft(1:end-1)==contacts.shaft(2:end);
    assert(~any(same & gaps==0),'Duplicate shaft/contact numbers in %s.',stem);
    a = find(same & gaps==1); b = a+1;
    assert(~isempty(a),'No adjacent contacts on the same electrode in %s.',stem);
    used = unique([a;b]);
    idx = contacts.idx(used);
    rate = info.NumSamples(idx)/seconds(info.DataRecordDuration);
    assert(all(rate==rate(1)),'Selected channels have different sampling rates in %s.',stem);
    fs = rate(1);
    dims = replace(lower(strip(info.PhysicalDimensions(idx))),["µ","μ"],"u");
    [known,u] = ismember(dims,["uv","mv","v","nv"]);
    assert(all(known),'Unknown voltage units in %s.',stem);
    gain = [1 1e3 1e6 1e-3];
    data = edfread(files(e),'SelectedSignals',cellstr(labels(idx)),'TimeOutputType','datetime');
    n = info.NumSamples(idx(1))*info.NumDataRecords;
    assert(height(data)==info.NumDataRecords && width(data)==numel(idx),'Incomplete EDF records.');
    recordTime = data.Properties.RowTimes;
    assert(all(abs(seconds(diff(recordTime)-info.DataRecordDuration))<1e-6),'EDF contains a time gap.');
    assert(isequal(string(data.Properties.VariableNames(:)),string(matlab.lang.makeValidName(labels(idx)))), ...
        'EDF signal columns do not match the requested labels.');
    mono = zeros(n,numel(idx));
    for k = 1:numel(idx)
        block = data{:,k};
        mono(:,k) = vertcat(block{:})*gain(u(k));
    end
    if notchHz>0
        assert(notchHz>1 && notchHz+1<fs/2,'Power-line notch is outside the supported frequency range.');
        [nb,na] = butter(1,(notchHz+[-1 1])/(fs/2),'stop');
        mono = filtfilt(nb,na,mono);
    end
    mono = mono-mean(mono,1);
    [~,ia] = ismember(a,used); [~,ib] = ismember(b,used);
    bipolar = mono(:,ia)-mono(:,ib);
    pairNames = contacts.names(a)+"–"+contacts.names(b);
    episodes{e} = struct('pairs',pairNames,'wave',{num2cell(bipolar.',2)}, ...
        'fs',fs,'n',n,'time',recordTime(1)+seconds((0:n-1)/fs),'name',stem);
end
assert(numel(unique(caseIDs))==1,'The selected EDF files have different BIDS subject IDs. Select files for one patient.');
fs = episodes{1}.fs;
assert(all(cellfun(@(r)r.fs==fs,episodes)),'All recordings for a patient must have the same sampling rate.');
names = strings(0,1);
for e = 1:numel(episodes), names = union(names,episodes{e}.pairs,'stable'); end
waves = cell(numel(names),numel(episodes));
counts = zeros(1,numel(episodes));
for e = 1:numel(episodes)
    r = episodes{e};
    [present,loc] = ismember(names,r.pairs);
    waves(present,e) = r.wave(loc(present));
    waves(~present,e) = {nan(1,r.n)};
    counts(e) = r.n;
end
times = cellfun(@(r)r.time,episodes,'UniformOutput',false);
titles = cellfun(@(r)char(r.name),episodes,'UniformOutput',false);
state = struct('fs',fs,'time',[times{:}],'allActiveData',{waves},'episodeNames',{titles.'}, ...
    'remainingChannels',{cellstr(names.')},'pairChannels',{cellstr(names.')}, ...
    'numEpisodes',numel(files),'segmentStartPoints',1+[0 cumsum(counts(1:end-1))], ...
    'segmentEndPoints',cumsum(counts),'edfFiles',files,'edfPairCounts',cellfun(@(r)numel(r.pairs),episodes));
end
