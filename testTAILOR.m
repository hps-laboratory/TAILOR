function testTAILOR
% Exercise EDF import, adjacent bipolar derivation and patient-level scores.
root = fileparts(mfilename('fullpath'));
files = fullfile(root,"example",["synthetic_run1.edf","synthetic_run2.edf"]);
for mode = ["fixed","evaluation","ei"]
    viewer = launchTAILOR(mode);
    closeViewer = onCleanup(@() delete(viewer));
    viewer.Visible = 'off';
    viewer.UserData.openEDF(files);
    report = viewer.UserData.calculateSOLI();
    p = report.par;
    assert(p.spikeDeletion == (mode ~= "evaluation") && p.spikeDeletionSD == 5);
    assert(p.onHighcut && p.onLowcut && p.highcut == 200 && p.lowcut == 0.1);
    assert(p.peakThreshold == 0.5 && p.detectOriginThreshold == 0.01);
    assert(p.baseDuration_ENFactor == 10 && p.seizureWindow == 1);
    assert(p.detectPeakLow == 0.1 && p.detectPeakHigh == 0.2 && p.numPeaks == 5);
    assert(p.omitLowPHmax_EI == 10 && strcmp(p.omitLowPHmax_mode,'as episode'));
    assert(strcmp(p.mode_ENFactor_ratio,'bgta') && strcmp(p.mode_ENFactor_threshold,'threshbeta'));
    if mode == "ei"
        assert(p.combinedAlpha == 0 && p.minusPenalty == 1 && strcmp(p.EICalculationMethod,'ratio'));
    else
        assert(p.combinedAlpha == 0.5 && p.minusPenalty == 3 && strcmp(p.EICalculationMethod,'combined'));
    end
    assert(isequal(size(report.onsetTimesSec),[2 6]) && all(report.fsEpisodes == 512));
    assert(isequal(string(report.channelNames(:)),["A1–A2";"A2–A3";"A3–A4";"B1–B2";"B2–B3";"B3–B4"]));
    assert(all(any(isfinite(report.onsetTimesSec),2)));
    assert(all(isfinite(report.SOLI_normalized) | isnan(report.SOLI_normalized)));
    assert(abs(max(report.SOLI_normalized,[],'omitnan')-1) < 1e-10);
    % Both example recordings start at noon. Verify both CSV time sections.
    csvFile = [tempname '.csv'];
    viewer.UserData.exportReport(csvFile);
    removeCSV = onCleanup(@() delete(csvFile));
    rows = readlines(csvFile);
    episodeHeader = find(startsWith(rows,"Episode,Absolute (HH:MM:SS.FFF),Elapsed (s)"));
    channelHeader = find(contains(rows,"(Absolute HH:MM:SS.FFF)"));
    assert(isscalar(episodeHeader) && isscalar(channelHeader));
    for e = 1:2
        [delay, pair] = min(report.onsetTimesSec(e,:),[],'omitnan');
        expected = string(sprintf('12:00:%06.3f',delay));
        episodeFields = split(rows(episodeHeader+e),",");
        channelFields = split(rows(channelHeader+1+e),",");
        assert(episodeFields(2)==expected && channelFields(pair+1)==expected);
        for c = find(isfinite(report.onsetTimesSec(e,:)))
            assert(channelFields(c+1)==string(sprintf('12:00:%06.3f',report.onsetTimesSec(e,c))));
        end
    end
    clear removeCSV
    fprintf('PASS %s: 2 episodes, 6 pairs, %d finite SOLI scores.\n',mode,nnz(isfinite(report.SOLI_normalized)));
    clear closeViewer
end
end
