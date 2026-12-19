# Case study: HUP iEEG Epilepsy Dataset

This folder reproduces the external validation of TAILOR on public SEEG recordings. One MATLAB command downloads the data, prepares it for TAILOR, runs the analysis and scores the rankings against the treated (resected or ablated) contacts.

~~~matlab
cd casestudy/hup
runHUPCaseStudy
~~~

To check the setup first, analyse one patient with the reference settings (5 seizures, about 0.1 GB):

~~~matlab
runHUPCaseStudy("Subjects","sub-HUP133","Configs","fixed")
~~~

## Data

The recordings come from the HUP iEEG Epilepsy Dataset, OpenNeuro ds004100, version 1.1.3, released under CC0.

> Bernabei JM, Li A, Revell AY, Smith RJ, Gunnarsdottir KM, Ong IZ, Davis KA, Sinha N, Sarma S, Litt B. HUP iEEG Epilepsy Dataset. OpenNeuro. doi:10.18112/openneuro.ds004100.v1.1.3

Please cite the dataset and the publications listed in its README when you use these data.

The case study uses 17 patients and 70 seizures. They follow from the public metadata.

| Step | Rule | Patients |
|---|---|---:|
| 1 | Engel outcome available | 58 |
| 2 | SEEG implant | 38 |
| 3 | Ictal SEEG recording released | 37 |
| 4 | Recorded at 512 Hz | 18 |
| 5 | At least one adjacent pair with both contacts treated | 17 |

HUP150 is excluded at step 5. `manifest/hup_cohort.csv` lists the 17 patients with their Engel class, treatment and pair counts.

## What each step does

| Step | Function | Result |
|---|---|---|
| 1 | `hupDownload` | Downloads 281 files (70 EDF recordings and their BIDS sidecars, 2.43 GB) to `data/`. Every file is checked against the size and MD5 checksum in `manifest/hup_manifest.csv`, which pins version 1.1.3. Verified files are skipped, so an interrupted download resumes. |
| 2 | `hupPrepare` | Writes a TAILOR contact list beside each EDF file and derives the pair labels. The labels must match `manifest/hup_pairs.csv`. The downloaded files are not modified. |
| 3 | `hupRun` | Runs TAILOR for each patient and configuration. Saves the report structure and a CSV of pair scores to `results/<config>/`. |
| 4 | `hupEvaluate` | Computes AUC and top-K inclusion and compares configurations. Writes tables to `results/summary/`. |

Each step can be run on its own, for example `runHUPCaseStudy("Steps","evaluate")`.

### Contacts, pairs and labels

- Contacts: SEEG channels with status `good` in `channels.tsv` whose name ends in a contact number.
- Pairs: adjacent contacts on the same electrode, contact *k* minus contact *k*+1, as formed by the TAILOR EDF reader. The 17 patients have 1,905 candidate pairs.
- Labels from `status_description` in `channels.tsv`, where `resect` marks contacts within the resection or ablation zone:

  | Label | Definition | Pairs |
  |---|---|---:|
  | treated | Both contacts treated | 124 |
  | boundary | One contact treated | 65 |
  | untreated | Neither contact treated | 1,716 |

  Boundary pairs are left out of the AUC. The column `soz` in `hup_pairs.csv` records the clinically marked seizure-onset contacts in the same way, for further analyses.

### Configurations

| Name | Settings |
|---|---|
| `fixed` | `launchTAILOR("fixed")`, the reference settings in Supplementary Table S2 |
| `ei` | `launchTAILOR("ei")`, the EI-based comparator within the TAILOR pipeline |
| `tuned` | `fixed` plus the patient-specific settings in `settings/hup_selected_settings.csv` |

The tuned settings are those selected in the manuscript. Five settings were adjusted for each patient: the hybrid weight `combinedAlpha`, the negative-deviation penalty `minusPenalty`, the low Page–Hinkley maximum percentile `omitLowPHmax_EI`, the peak-count limit `numPeaks` and the relative onset threshold `detectOriginThreshold`. All other settings equal the `fixed` profile. Each column of the file other than `subject` names a field of `viewer.UserData.par` (see [docs/PARAMETERS.md](../../docs/PARAMETERS.md)), so you can add your own configuration the same way.

### Scores

- **SOLI ranking**: larger SOLI ranks higher. **Onset ranking**: smaller median onset delay ranks higher.
- **AUC, all candidates**: every pair is kept and unranked pairs share the lowest rank. Defined for all 17 patients.
- **AUC, ranked only**: pairs without a score are dropped. Undefined for a patient when no treated or no untreated pair is ranked.
- **Top-K**: whether at least one treated pair appears among the K highest-ranked pairs, counting ranked treated and untreated pairs only (K = 1, 3, 5, 10).
- **Comparisons**: exact two-sided Wilcoxon signed-rank tests on patient-wise AUC, `fixed` against `ei` and `tuned` against `fixed`, over patients with both values defined. Exact two-sided rank-sum tests compare Engel I with Engel II–III within each configuration.

### Agreement with the manuscript

`reference/` holds the values reported in the manuscript: pair-level median delays and SOLI for the `fixed` and `tuned` configurations, patient-wise AUC for all three configurations, and top-1 and top-5 inclusion. `hupEvaluate` compares every value it computes with these files (relative tolerance 10⁻⁶) and reports the number that agree. The `reference_*.csv` tables in `results/summary/` list each comparison.

With the released code (MATLAB R2026b, macOS), the full case study reproduces every reference value: 3,810 of 3,810 pair-level delays and SOLI values, 204 of 204 patient-wise AUC values and 68 of 68 top-1 and top-5 results. The p-values of the paired comparisons and of the Engel-class comparisons also equal those in the manuscript.

## Requirements and run time

- MATLAB with Signal Processing, Wavelet and Statistics and Machine Learning Toolboxes, as for TAILOR.
- Internet access to `s3.amazonaws.com` and 2.5 GB of free disk space. The download time depends on the connection to the OpenNeuro bucket in the United States. At 0.2 MB/s it takes about 3–4 hours; parallel connections did not raise the total rate in our test. The download can be interrupted and resumed at any time.
- A graphical MATLAB session. TAILOR opens a hidden window for each patient.
- The analysis computes a continuous wavelet transform for every pair and seizure. With a pool of four workers on a MacBook Air (Apple M4), one patient took 0.5–2.5 minutes for each configuration and the three configurations for all 17 patients took about 85 minutes. Start a parallel pool beforehand to use several cores; TAILOR uses an existing pool automatically. Each worker receives all pairs of a seizure and holds a wavelet transform, so patients with many pairs need several GB of memory per worker group. On a laptop with 16 GB of memory, start with a small pool, for example `parpool("Processes", 4)`.

## Output files

| File | Contents |
|---|---|
| `results/<config>/<subject>.mat` | TAILOR report structure `r` (see the main README) |
| `results/<config>/<subject>_scores.csv` | Delay, median amplitude factor and SOLI for each pair |
| `results/summary/auc_by_patient.csv` | AUC by patient, configuration, ranking and mode |
| `results/summary/auc_summary.csv` | Median and interquartile range, overall and by Engel class |
| `results/summary/topk.csv` | Top-K inclusion by patient |
| `results/summary/comparisons.csv` | Paired comparisons between configurations, overall and by Engel class |
| `results/summary/engel_groups.csv` | Engel I against Engel II–III |
| `results/summary/reference_*.csv` | Agreement with the manuscript values |

`data/` and `results/` are excluded from version control.

## Notes

- The treated area is a pragmatic proxy for the seizure-onset zone. In patients with Engel II–III outcomes it may not contain the full epileptogenic zone, so the two Engel groups are reported separately.
- OpenNeuro data are fetched from the public bucket by path. The MD5 check detects any change to the files, including a later release of the dataset. If a check fails, compare the release notes of ds004100 with version 1.1.3.
