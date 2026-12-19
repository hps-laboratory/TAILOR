# TAILOR for MATLAB

**Version 1.0.0 · Research software for ranking seizure-onset candidates in SEEG**

TAILOR compares adjacent bipolar SEEG recordings across seizures from one patient. For every bipolar pair it estimates a seizure-onset time with a modified Page–Hinkley statistic applied to a wavelet-based energy index, and it reports two within-patient rankings: the onset order (median onset delay) and the Seizure Onset Likelihood Index (SOLI).

This repository contains the signal-analysis workflow for

> H. Hamasaki, K. Fujiwara, T. Ishizaki, T. Tanei, T. Suzuki, S. Yamamoto, S. Shinoda and R. Saito, "A Tailor-Made SEEG-Based Algorithm for Quantitative Seizure-Onset Estimation Toward Improved Epilepsy Surgery Planning," submitted to *IEEE Transactions on Neural Systems and Rehabilitation Engineering*.

## Intended use

TAILOR is intended for research only. It has not been validated for standalone diagnosis or surgical decision-making. Qualified clinical experts must interpret the results in context. The software is provided without warranty.

## Repository layout

| Path | Contents |
|---|---|
| `launchTAILOR.m` | Entry point. Opens the viewer with one of three starting profiles. |
| `testTAILOR.m` | Smoke test on the simulated recordings. |
| `src/tailorViewer.m` | Viewer, onset detection, quality control and SOLI calculation. |
| `src/TAILOR_v2_support/import_core/` | EDF reader (`tailorReadEdfCase.m`) and session-log helpers. |
| `example/` | Two simulated EDF recordings with their contact lists. No patient data. |
| `docs/ALGORITHM.md` | Processing steps, equations and the functions that implement them. |
| `docs/PARAMETERS.md` | Settings, defaults, allowed ranges and manuscript symbols. |
| `casestudy/hup/` | Case study on public SEEG data: download, preparation, analysis and scoring. |

Keep the directory structure intact. The launcher locates `src/` relative to its own position.

## Requirements

- MATLAB with a graphical session. Tested on macOS with MATLAB R2026b.
- Signal Processing Toolbox and Wavelet Toolbox.
- Statistics and Machine Learning Toolbox for the interactive multi-episode box plots.
- Optional: Parallel Computing Toolbox. An already running parallel pool is used. TAILOR does not start one.

## Start here

1. Clone the repository, or download and extract a release archive.

   ~~~
   git clone https://github.com/hps-laboratory/TAILOR.git
   ~~~

2. In MATLAB, make the folder containing this README the Current Folder and run the following commands. The test uses only the simulated recordings in `example/`. Expect three PASS lines.

   ~~~matlab
   testTAILOR
   viewer = launchTAILOR("fixed");
   ~~~

3. In **File → Open EDF Files...**, select both files ending in `.edf` in `example/`. The viewer should show two episodes and six bipolar pairs.
4. Choose a pair. **Waveforms** displays individually scaled traces across pairs. **Time-Frequency Analysis** shows the filtered signal, wavelet power, energy components and Page–Hinkley statistic for one episode. The onset marker in this view precedes quality control.
5. To adjust a case, open **Settings → Set Parameters**. After applying a change, reopen the detail plot and rerun the analysis. Use **Episode → Exclude Episodes** to remove one or more episodes from the current session without deleting the source files.
6. Select **Analysis → SOLI Across Episodes → Calculate SOLI**. Use **File → Create Report** to save a CSV containing settings, episode results and channel summaries.

## Select a starting configuration

| MATLAB command | Energy index | Negative penalty | Spike removal |
|---|---|---:|---|
| `launchTAILOR` or `launchTAILOR("fixed")` | Hybrid, α = 0.5 | 3 | On, 5 SD |
| `launchTAILOR("evaluation")` | Hybrid, α = 0.5 | 3 | Off |
| `launchTAILOR("ei")` | Ratio only, α = 0 | 1 | On, 5 SD |

The fixed profile uses the reference settings in Supplementary Table S2 of the manuscript. The evaluation profile starts with the settings distributed to the independent readers. The EI profile is the study's EI-based comparator within the TAILOR pipeline. It shares preprocessing and quality control with TAILOR. The window title shows the starting profile. Check `r.par` for the settings used in a particular calculation. [docs/PARAMETERS.md](docs/PARAMETERS.md) lists every setting.

## Prepare EDF recordings

- Use one continuous monopolar EDF or EDF+C file per episode. Each file needs a preictal baseline at its start. The default settings need the onset to lie more than 11 s after the start of the clip for an amplitude factor to be available (10 s baseline plus a 1 s guard interval). Split discontinuous EDF+D recordings into continuous clips.
- Use one sampling rate and one subject per viewer. Start a fresh viewer for another subject.
- Supply a matching contact list for each recording. For `recording.edf` or `recording_ieeg.edf`, use `recording_tailor_contacts.tsv`. Its first line is `name`, followed by one contact per line, for example `A1`, `A2`, `A3`. The `example/` folder shows the complete format. For interactive use without lists, select the contacts when prompted.
- Labels must end in a contact number. The reader strips an `EEG ` prefix and a `-REF` suffix. It forms pairs on the same shaft using the lower-numbered contact minus the next higher-numbered contact. A gap in numbering prevents pairing across the gap. A pair missing in an episode has unavailable values for that episode.
- Supported voltage units are V, mV, µV (or uV) and nV. The reader converts to µV.
- The reader applies a 60 Hz notch by default, as in the study. For 50 Hz mains, set `viewer.UserData.par.powerSupplyNoiseF = 50` before opening the files. A value of 0 disables the notch.
- Verify the labels, units, polarity and line frequency of your recordings.
- Absolute onset times use the recording clock (HH:MM:SS.FFF, 24-hour format, without a date). Episode-level elapsed times are in seconds. Channel-level elapsed times are minutes and seconds from the start of the episode. Use elapsed times to calculate intervals across midnight.

CSV reports and session logs may contain file names, identifiers and recording times. Review and de-identify them before sharing.

## Use the numeric interface

Run from the repository root. The scripted EDF reader requires contact lists.

~~~matlab
v = launchTAILOR("fixed");
files = fullfile(pwd, "example", ["synthetic_run1.edf","synthetic_run2.edf"]);
v.UserData.openEDF(files);
r = v.UserData.calculateSOLI();
scores = table(string(r.channelNames(:)), r.medianTimeDiff(:), r.SOLI_normalized(:), ...
    'VariableNames', {'Pair','DelaySeconds','SOLI'});
disp(sortrows(scores,'DelaySeconds','ascend','MissingPlacement','last'))
v.UserData.exportReport(fullfile(tempdir,"TAILOR_example_report.csv"));
delete(v)
~~~

| Field | Interpretation |
|---|---|
| `r.onsetTimesSec` | Seconds from the start of each clip after quality control. Rows are episodes and columns are pairs. |
| `r.medianTimeDiff` | Median delay in seconds before the common shift used by the time factor. Rank finite values from smallest to largest. |
| `r.TF`, `r.medianAF` | Time factor and median amplitude factor used to calculate SOLI. |
| `r.SOLI_normalized` | Relative within-patient score. Rank finite values from largest to smallest. |
| `r.perEpisode` | Episode-wise delays, amplitude factors and SOLI values after screening. |
| `r.fs`, `r.fsEpisodes` | Recording rate and episode-specific processing rates in Hz. |
| `r.par` | Settings used for this calculation. |

NaN denotes unavailable results. SOLI does not provide a calibrated probability. Use the returned arrays for full-precision analysis. The CSV rounds summary values for review.

## Session logs

**File → Open Log** restores a session from a trusted TAILOR log (`.mat`) and its original EDF recordings. A log can replace the startup parameters. **Save Log** is enabled for a session that was restored from a log. This release restores sessions based on EDF recordings only. Open logs only from sources you trust, because a log is a MATLAB `.mat` file.

## Reproducibility and scope

Section III of the manuscript describes the scoring algorithm. Supplementary Tables S1 and S2 list the frequency bands and reference settings. [docs/ALGORITHM.md](docs/ALGORITHM.md) maps each step to the code.

The synthetic example tests software behavior. It is not a performance benchmark. The study's institutional patient recordings, surgical-area labels, case-specific settings and waveform-based parameter search are outside this distribution.

## Case study on public data

The external validation in the manuscript used 17 patients and 70 seizures from the HUP iEEG Epilepsy Dataset (OpenNeuro ds004100, version 1.1.3, https://doi.org/10.18112/openneuro.ds004100.v1.1.3, CC0). The recordings are not redistributed here. One command downloads them, checks their checksums, prepares contact lists and treated-pair labels, runs TAILOR and scores the rankings:

~~~matlab
cd casestudy/hup
runHUPCaseStudy("Subjects","sub-HUP133","Configs","fixed")   % one patient, about 0.1 GB
runHUPCaseStudy                                               % all 17 patients, 2.43 GB
~~~

[casestudy/hup/README.md](casestudy/hup/README.md) describes the cohort selection, the labels, the configurations and the output tables.

## Authors

- Hajime Hamasaki ([@HajimeHamasaki](https://github.com/HajimeHamasaki)), Department of Neurosurgery, Nagoya University Graduate School of Medicine, and Medilux Research Center, Nara Institute of Science and Technology
- Koichi Fujiwara ([@efuwara](https://github.com/efuwara)), Research Institute for Electronic Science, Hokkaido University, and Medilux Research Center, Nara Institute of Science and Technology

## How to cite

Please cite the article above when you use TAILOR. `CITATION.cff` contains the citation metadata. The publication details will be updated on acceptance.

## License

TAILOR is distributed under the [MIT License](LICENSE). MATLAB and its toolboxes are distributed separately under their own licenses.

## Contact

Open an issue in this repository for questions about the software. For questions about the study, contact the corresponding author, Koichi Fujiwara (fujiwara.koichi@es.hokudai.ac.jp).
