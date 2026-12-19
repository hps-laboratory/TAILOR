function pairs = hupPrepare(dataDir, subjects)
%HUPPREPARE Write TAILOR contact lists and derive the pair labels.
%
%   pairs = hupPrepare(dataDir, subjects) reads the BIDS channels.tsv file
%   of every seizure and writes the matching TAILOR contact list
%   (<recording>_tailor_contacts.tsv) beside each EDF file. The downloaded
%   recordings themselves are not modified.
%
%   Rules, identical to the manuscript:
%     Contacts  SEEG channels with status "good" whose name ends in a contact
%               number. EKG and ECG channels are excluded.
%     Pairs     Adjacent contacts on the same electrode (contact k minus k+1).
%     Labels    "treated" if both contacts carry "resect" in
%               status_description, "boundary" if one does, "untreated"
%               otherwise. In this dataset "resect" marks contacts within the
%               resection or ablation zone.
%
%   The derived pairs are compared with manifest/hup_pairs.csv. Any
%   difference stops the case study.

arguments
    dataDir (1,1) string
    subjects string = string.empty
end

here = fileparts(mfilename('fullpath'));
manifest = hupManifest(here);
reference = hupPairs(here);
order = unique(reference.subject, 'stable');
if isempty(subjects), subjects = order; end
subjects = intersect(order, subjects, 'stable');

fprintf('[2/4] Prepare | %d patient(s)\n', numel(subjects));
pairs = table();
for subject = subjects(:).'
    channelFiles = manifest.path(manifest.subject == subject & endsWith(manifest.path, "_channels.tsv"));
    assert(~isempty(channelFiles), 'No recordings for %s in the manifest.', subject);
    first = [];
    for f = channelFiles(:).'
        source = fullfile(dataDir, f);
        assert(isfile(source), 'Missing %s. Run hupDownload first.', source);
        channels = readTsv(source);
        numbered = ~cellfun('isempty', regexp(cellstr(channels.name), '^.+?[0-9]+$', 'once'));
        good = channels.status == "good" & numbered & ...
            ~startsWith(upper(channels.name), ["EKG","ECG"]);
        contacts = channels(good, :);
        if isempty(first)
            first = contacts;
        else
            assert(isequal(first.name, contacts.name) && isequal(first.status_description, contacts.status_description), ...
                'Channel annotations differ between seizures of %s.', subject);
        end
        list = replace(source, "_channels.tsv", "_tailor_contacts.tsv");
        writelines(["name"; contacts.name], list);
    end
    pairs = [pairs; derivePairs(subject, first)]; %#ok<AGROW>
end

expected = reference(ismember(reference.subject, subjects), :);
assert(height(pairs) == height(expected) && ...
    isequal(pairs.pair, expected.pair) && isequal(pairs.label, expected.label), ...
    'TAILOR:HUP:PairMismatch', ...
    'Derived pairs differ from manifest/hup_pairs.csv. Check the downloaded metadata.');
counts = groupcounts(pairs, 'label');
fprintf('  %d candidate pairs: %s\n\n', height(pairs), ...
    strjoin(compose('%s %d', string(counts.label), counts.GroupCount), ', '));
end

function pairs = derivePairs(subject, contacts)
tokens = regexp(cellstr(contacts.name), '^(.+?)([0-9]+)$', 'tokens', 'once');
shaft = string(cellfun(@(t) t{1}, tokens, 'UniformOutput', false));
number = cellfun(@(t) str2double(t{2}), tokens);
treated = contains(contacts.status_description, "resect");
soz = contains(contacts.status_description, "soz");
contacts = addvars(contacts, shaft, number, treated, soz);
contacts = sortrows(contacts, {'shaft','number'});
a = find(contacts.shaft(1:end-1) == contacts.shaft(2:end) & diff(contacts.number) == 1);
b = a + 1;
nTreated = contacts.treated(a) + contacts.treated(b);
label = repmat("untreated", numel(a), 1);
label(nTreated == 1) = "boundary";
label(nTreated == 2) = "treated";
nSoz = contacts.soz(a) + contacts.soz(b);
sozLabel = repmat("none", numel(a), 1);
sozLabel(nSoz == 1) = "one";
sozLabel(nSoz == 2) = "both";
pairs = table(repmat(subject, numel(a), 1), contacts.name(a) + char(8211) + contacts.name(b), ...
    contacts.name(a), contacts.name(b), label, sozLabel, ...
    'VariableNames', {'subject','pair','contact1','contact2','label','soz'});
end
