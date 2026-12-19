function hupDownload(dataDir, subjects)
%HUPDOWNLOAD Download the HUP recordings used in the case study.
%
%   hupDownload(dataDir, subjects) downloads the ictal SEEG recordings and
%   their BIDS sidecar files listed in manifest/hup_manifest.csv from the
%   OpenNeuro bucket and checks the size and MD5 checksum of every file.
%   The manifest pins OpenNeuro ds004100 version 1.1.3. Verified files are
%   skipped, so an interrupted download can be resumed by calling the
%   function again.

arguments
    dataDir (1,1) string
    subjects string = string.empty
end

baseUrl = "https://s3.amazonaws.com/openneuro.org/ds004100/";
manifest = hupManifest(fileparts(mfilename('fullpath')));
if ~isempty(subjects)
    manifest = manifest(manifest.subject == "" | ismember(manifest.subject, subjects), :);
end

total = sum(manifest.bytes);
fprintf('[1/4] Download | %d files, %.2f GB\n', height(manifest), total/1e9);
options = weboptions('Timeout', 300);
done = 0;
for k = 1:height(manifest)
    target = fullfile(dataDir, manifest.path(k));
    expected = manifest.md5(k);
    if isfile(target) && fileSize(target) == manifest.bytes(k) && md5File(target) == expected
        done = done + manifest.bytes(k);
        continue
    end
    folder = fileparts(target);
    if ~isfolder(folder), mkdir(folder); end
    partial = target + ".part";
    url = baseUrl + manifest.path(k);
    for attempt = 1:3
        try
            websave(partial, url, options);
            assert(fileSize(partial) == manifest.bytes(k), 'TAILOR:HUP:Size', ...
                'Unexpected size for %s.', manifest.path(k));
            assert(md5File(partial) == expected, 'TAILOR:HUP:Checksum', ...
                'Checksum mismatch for %s.', manifest.path(k));
            movefile(partial, target, 'f');
            break
        catch ME
            if isfile(partial), delete(partial); end
            if attempt == 3
                error('TAILOR:HUP:Download', 'Could not download %s after three attempts.\n%s', ...
                    url, ME.message);
            end
            pause(5*attempt);
        end
    end
    done = done + manifest.bytes(k);
    fprintf('  %5.1f%%  %s\n', 100*done/total, manifest.path(k));
end
fprintf('  All %d files are present and verified.\n\n', height(manifest));
end

function n = fileSize(path)
info = dir(path);
n = info.bytes;
end
