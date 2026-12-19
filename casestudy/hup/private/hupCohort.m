function cohort = hupCohort(root)
%HUPCOHORT Read the patient table in manifest/hup_cohort.csv.
file = fullfile(root, 'manifest', 'hup_cohort.csv');
opts = detectImportOptions(file, 'Delimiter', ',', 'TextType', 'string');
text = {'subject','engel','engel_class','outcome','therapy','target'};
opts = setvartype(opts, text, 'string');
opts = setvartype(opts, setdiff(opts.VariableNames, text), 'double');
cohort = readtable(file, opts);
end
