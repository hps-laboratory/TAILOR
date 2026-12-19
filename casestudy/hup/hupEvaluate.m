function summary = hupEvaluate(resultsDir, configs, subjects)
%HUPEVALUATE Score TAILOR rankings against the treated pairs.
%
%   summary = hupEvaluate(resultsDir, configs, subjects) reads
%   results/<config>/<subject>.mat and writes the tables below to
%   results/summary/. The definitions follow the manuscript.
%
%   Classes   Treated pairs (both contacts treated) against untreated pairs
%             (neither contact treated). Boundary pairs are excluded.
%   Rankings  SOLI: larger SOLI ranks higher.
%             onset: smaller median onset delay ranks higher.
%   AUC modes all:    every candidate pair is kept; unranked pairs (NaN)
%                     share the lowest rank.
%             ranked: only pairs with a finite score are kept; NaN when no
%                     treated or no untreated pair is ranked.
%   Top-K     Whether a treated pair is among the K highest-ranked pairs,
%             counting ranked treated and untreated pairs only.
%   Tests     Exact two-sided Wilcoxon signed-rank test on patient-wise AUC
%             between configurations, and exact two-sided rank-sum test
%             between Engel classes within a configuration.
%
%   Output
%     auc_by_patient.csv   AUC for each patient, configuration, ranking and mode
%     auc_summary.csv      Median and interquartile range by Engel class
%     topk.csv             Top-K inclusion by patient
%     comparisons.csv      Paired comparisons between configurations
%     engel_groups.csv     Engel I against Engel II-III
%     reference_*.csv      Agreement with the manuscript values in reference/

arguments
    resultsDir (1,1) string
    configs string
    subjects string
end

here = fileparts(mfilename('fullpath'));
labels = hupPairs(here);
cohort = hupCohort(here);
outDir = fullfile(resultsDir, 'summary');
if ~isfolder(outDir), mkdir(outDir); end
topK = [1 3 5 10];
fprintf('[4/4] Evaluate\n');

rows = {};
hits = {};
scoreRows = {};
for config = configs(:).'
    for subject = subjects(:).'
        file = fullfile(resultsDir, config, subject + ".mat");
        if ~isfile(file)
            warning('TAILOR:HUP:MissingResult', 'No result for %s (%s).', subject, config);
            continue
        end
        loaded = load(file, 'r');
        r = loaded.r;
        lab = labels(labels.subject == subject, :);
        [found, loc] = ismember(lab.pair, string(r.channelNames(:)));
        assert(all(found), 'Pairs in %s do not match the labels for %s.', file, subject);
        engel = cohort.engel_class(cohort.subject == subject);
        delay = r.medianTimeDiff(:);
        soli = r.SOLI_normalized(:);
        scoreRows = [scoreRows; [cellstr(repmat(subject, height(lab), 1)), ...
            cellstr(repmat(config, height(lab), 1)), cellstr(lab.pair), ...
            num2cell(delay(loc)), num2cell(soli(loc))]]; %#ok<AGROW>
        pos = lab.label == "treated";
        neg = lab.label == "untreated";
        for ranking = ["SOLI","onset"]
            if ranking == "SOLI"
                score = soli(loc);
            else
                score = -delay(loc);
            end
            ranked = isfinite(score);
            allScore = score;
            allScore(~ranked) = -Inf;
            aucAll = aucRank(allScore(pos), allScore(neg));
            aucRanked = aucRank(score(pos & ranked), score(neg & ranked));
            rows(end+1, :) = {subject, engel, config, ranking, "all", aucAll, nnz(pos), nnz(neg)}; %#ok<AGROW>
            rows(end+1, :) = {subject, engel, config, ranking, "ranked", aucRanked, nnz(pos & ranked), nnz(neg & ranked)}; %#ok<AGROW>

            candidates = find((pos | neg) & ranked);
            [~, order] = sort(score(candidates), 'descend');
            ordered = candidates(order);
            hitK = arrayfun(@(k) any(pos(ordered(1:min(k, numel(ordered))))), topK);
            hits(end+1, :) = [{subject, engel, config, ranking, nnz(pos & ranked), nnz(neg & ranked)}, num2cell(hitK)]; %#ok<AGROW>
        end
    end
end
assert(~isempty(rows), 'No results found in %s. Run hupRun first.', resultsDir);

auc = cell2table(rows, 'VariableNames', ...
    {'subject','engel_class','config','ranking','mode','auc','n_treated','n_untreated'});
auc = convertvars(auc, {'subject','engel_class','config','ranking','mode'}, 'string');
writetable(auc, fullfile(outDir, 'auc_by_patient.csv'));

topk = cell2table(hits, 'VariableNames', ...
    [{'subject','engel_class','config','ranking','n_treated_ranked','n_untreated_ranked'}, compose('top%d', topK)]);
topk = convertvars(topk, {'subject','engel_class','config','ranking'}, 'string');
writetable(topk, fullfile(outDir, 'topk.csv'));

scores = cell2table(scoreRows, 'VariableNames', {'subject','config','pair','delay_s','soli'});
scores = convertvars(scores, {'subject','config','pair'}, 'string');

summaryRows = {};
for g = ["all","I","II-III"]
    sel = auc;
    if g ~= "all", sel = auc(auc.engel_class == g, :); end
    [G, config, ranking, mode] = findgroups(sel.config, sel.ranking, sel.mode);
    for k = 1:max(G)
        v = sel.auc(G == k);
        v = v(isfinite(v));
        if isempty(v), q = NaN(1,3); else, q = quantile(v, [0.25 0.5 0.75]); end
        summaryRows(end+1, :) = {g, config(k), ranking(k), mode(k), numel(v), median(v), q(1), q(3)}; %#ok<AGROW>
    end
end
summary = cell2table(summaryRows, 'VariableNames', ...
    {'engel_class','config','ranking','mode','n_patients','median_auc','q1','q3'});
summary = convertvars(summary, {'engel_class','config','ranking','mode'}, 'string');
writetable(summary, fullfile(outDir, 'auc_summary.csv'));

comparisons = compareConfigs(auc, configs);
writetable(comparisons, fullfile(outDir, 'comparisons.csv'));
groups = compareEngel(auc);
writetable(groups, fullfile(outDir, 'engel_groups.csv'));

fprintf('\n  Median AUC, treated vs untreated pairs\n');
disp(summary(summary.engel_class == "all", :));
fprintf('  Patients with a treated pair in the top K ranked pairs\n');
[G, config, ranking] = findgroups(topk.config, topk.ranking);
for k = 1:max(G)
    fprintf('    %-6s %-6s', config(k), ranking(k));
    for j = 1:numel(topK)
        fprintf('  top%-2d %2d/%d', topK(j), nnz(topk.(sprintf('top%d', topK(j)))(G == k)), nnz(G == k));
    end
    fprintf('\n');
end
if ~isempty(comparisons)
    fprintf('\n  Paired comparisons (exact Wilcoxon signed-rank test)\n');
    disp(comparisons(comparisons.engel_class == "all", :));
end

checkReferences(here, outDir, auc, topk, scores);
fprintf('  Tables written to %s\n\n', outDir);
end

function out = compareConfigs(auc, configs)
pairsToTest = strings(0, 2);
if all(ismember(["fixed","ei"], configs)),    pairsToTest(end+1, :) = ["fixed","ei"]; end
if all(ismember(["tuned","fixed"], configs)), pairsToTest(end+1, :) = ["tuned","fixed"]; end
rows = {};
for p = 1:size(pairsToTest, 1)
    for group = ["all","I","II-III"]
        for ranking = ["SOLI","onset"]
            for mode = ["all","ranked"]
                sel = auc.ranking == ranking & auc.mode == mode;
                if group ~= "all", sel = sel & auc.engel_class == group; end
                a = renamevars(auc(sel & auc.config == pairsToTest(p,1), {'subject','auc'}), 'auc', 'auc_a');
                b = renamevars(auc(sel & auc.config == pairsToTest(p,2), {'subject','auc'}), 'auc', 'auc_b');
                j = innerjoin(a, b, 'Keys', 'subject');
                keep = isfinite(j.auc_a) & isfinite(j.auc_b);
                if nnz(keep) < 2, continue; end
                d = j.auc_a(keep) - j.auc_b(keep);
                pValue = signrank(j.auc_a(keep), j.auc_b(keep), 'method', 'exact');
                rows(end+1, :) = {pairsToTest(p,1), pairsToTest(p,2), group, ranking, mode, nnz(keep), ...
                    median(j.auc_a(keep)), median(j.auc_b(keep)), median(d), nnz(d > 0), pValue}; %#ok<AGROW>
            end
        end
    end
end
if isempty(rows)
    out = table();
    return
end
out = cell2table(rows, 'VariableNames', {'config_a','config_b','engel_class','ranking','mode', ...
    'n_patients','median_auc_a','median_auc_b','median_difference','n_a_higher','p_value'});
out = convertvars(out, {'config_a','config_b','engel_class','ranking','mode'}, 'string');
end

function out = compareEngel(auc)
rows = {};
[G, config, ranking, mode] = findgroups(auc.config, auc.ranking, auc.mode);
for k = 1:max(G)
    sel = auc(G == k & isfinite(auc.auc), :);
    a = sel.auc(sel.engel_class == "I");
    b = sel.auc(sel.engel_class == "II-III");
    if numel(a) < 2 || numel(b) < 2, continue; end
    pValue = ranksum(a, b, 'method', 'exact');
    rows(end+1, :) = {config(k), ranking(k), mode(k), numel(a), numel(b), median(a), median(b), pValue}; %#ok<AGROW>
end
if isempty(rows)
    out = table();
    return
end
out = cell2table(rows, 'VariableNames', {'config','ranking','mode','n_engel_I','n_engel_II_III', ...
    'median_auc_engel_I','median_auc_engel_II_III','p_value'});
out = convertvars(out, {'config','ranking','mode'}, 'string');
end

function checkReferences(here, outDir, auc, topk, scores)
refDir = fullfile(here, 'reference');
if ~isfolder(refDir), return; end
fprintf('\n  Agreement with the manuscript values (reference/)\n');

file = fullfile(refDir, 'hup_reference_scores.csv');
if isfile(file)
    ref = readReference(file, {'subject','config','pair'});
    ref = renamevars(ref, {'delay_s','soli'}, {'reference_delay_s','reference_soli'});
    j = innerjoin(ref, scores, 'Keys', {'subject','config','pair'});
    j.agree = closeEnough(j.delay_s, j.reference_delay_s) & closeEnough(j.soli, j.reference_soli);
    writetable(j, fullfile(outDir, 'reference_scores.csv'), 'Encoding', 'UTF-8');
    report('Pair delays and SOLI', j);
end

file = fullfile(refDir, 'hup_reference_auc.csv');
if isfile(file)
    ref = readReference(file, {'subject','config','ranking','mode'});
    ref = renamevars(ref, 'auc', 'reference_auc');
    j = innerjoin(ref, auc(:, {'subject','config','ranking','mode','auc'}), ...
        'Keys', {'subject','config','ranking','mode'});
    j.agree = closeEnough(j.auc, j.reference_auc);
    writetable(j, fullfile(outDir, 'reference_auc.csv'));
    report('Patient-wise AUC', j);
end

file = fullfile(refDir, 'hup_reference_topk.csv');
if isfile(file)
    ref = readReference(file, {'subject','config','ranking'});
    ref = renamevars(ref, {'n_treated_ranked','n_untreated_ranked','top1','top5'}, ...
        {'ref_n_treated','ref_n_untreated','ref_top1','ref_top5'});
    j = innerjoin(ref, topk, 'Keys', {'subject','config','ranking'});
    j.agree = j.n_treated_ranked == j.ref_n_treated & j.n_untreated_ranked == j.ref_n_untreated & ...
        j.top1 == logical(j.ref_top1) & j.top5 == logical(j.ref_top5);
    writetable(j, fullfile(outDir, 'reference_topk.csv'));
    report('Top-1 and top-5 inclusion', j);
end
end

function t = readReference(file, textVars)
opts = detectImportOptions(file, 'Delimiter', ',', 'TextType', 'string', 'Encoding', 'UTF-8');
opts = setvartype(opts, textVars, 'string');
opts = setvartype(opts, setdiff(opts.VariableNames, textVars), 'double');
t = readtable(file, opts);
end

function tf = closeEnough(a, b)
tf = (isnan(a) & isnan(b)) | abs(a - b) <= 1e-6 * max(1, abs(b));
end

function report(name, j)
fprintf('    %-28s %5d of %5d agree', name, nnz(j.agree), height(j));
if any(~j.agree)
    fprintf('  (see the reference_*.csv tables)');
end
fprintf('\n');
end
