function viewer = launchTAILOR(profile)
% Launch TAILOR with the fixed, evaluation or EI-based comparator profile.
% Select the profile before loading data. A saved log can override settings.
arguments
    profile (1,1) string {mustBeMember(profile,["fixed","evaluation","ei"])} = "fixed"
end
root = fileparts(mfilename('fullpath'));
run(fullfile(root,'src','tailorViewer.m'));
viewer = fig;
settings = viewer.UserData.par;
if profile ~= "evaluation"
    settings.spikeDeletion = true;
    settings.spikeDeletionSD = 5;
end
if profile == "ei"
    settings.mode_ENFactor_ratio = 'bgta';
    settings.EICalculationMethod = 'ratio';
    settings.combinedAlpha = 0;
    settings.minusPenalty = 1;
end
viewer.UserData.par = settings;
viewer.Name = char("TAILOR | startup profile: " + profile);
end
