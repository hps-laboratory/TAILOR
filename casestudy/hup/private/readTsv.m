function t = readTsv(file)
%READTSV Read a BIDS TSV file with every column as text.
opts = detectImportOptions(file, 'FileType', 'text', 'Delimiter', '\t', ...
    'TextType', 'string', 'Encoding', 'UTF-8', 'VariableNamingRule', 'preserve');
opts = setvartype(opts, opts.VariableNames, 'string');
t = readtable(file, opts);
t.Properties.VariableNames = matlab.lang.makeValidName(strip(erase(t.Properties.VariableNames, char(65279))));
end
