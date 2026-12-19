function pairs = hupPairs(root)
%HUPPAIRS Read the reference pair labels in manifest/hup_pairs.csv.
file = fullfile(root, 'manifest', 'hup_pairs.csv');
opts = detectImportOptions(file, 'Delimiter', ',', 'TextType', 'string', 'Encoding', 'UTF-8');
opts = setvartype(opts, opts.VariableNames, 'string');
pairs = readtable(file, opts);
end
