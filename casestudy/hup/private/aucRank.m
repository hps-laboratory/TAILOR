function auc = aucRank(positive, negative)
%AUCRANK Area under the ROC curve from the Mann-Whitney statistic.
%   Ties count one half. Larger scores indicate the positive class.
%   Returns NaN when either class is empty.
positive = positive(:);
negative = negative(:);
np = numel(positive);
nn = numel(negative);
if np == 0 || nn == 0
    auc = NaN;
    return
end
r = tiedrank([positive; negative]);
auc = (sum(r(1:np)) - np*(np+1)/2) / (np*nn);
end
