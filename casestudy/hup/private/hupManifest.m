function manifest = hupManifest(root)
%HUPMANIFEST Read manifest/hup_manifest.csv (OpenNeuro ds004100 v1.1.3).
file = fullfile(root, 'manifest', 'hup_manifest.csv');
opts = detectImportOptions(file, 'Delimiter', ',', 'TextType', 'string');
opts = setvartype(opts, {'subject','path','md5'}, 'string');
opts = setvartype(opts, 'bytes', 'double');
manifest = readtable(file, opts);
manifest.subject(ismissing(manifest.subject)) = "";
end
