# Settings

Settings are fields of `viewer.UserData.par`. The settings dialog (**Settings → Set Parameters**) edits the sixteen settings in the first table. The remaining settings can be changed from the command line before the calculation. `r.par` records the values used for a calculation.

Symbols follow the manuscript and Supplementary Table S2. The default column gives the `fixed` profile. The range column gives the limits enforced by the settings dialog.

## Settings in the dialog

| Field | Symbol | Meaning | Default | Range |
|---|---|---|---|---|
| `lowcut` | $f_{\mathrm{Low}}$ | Lower band-pass cutoff (Hz) | 0.1 | 0.1–15 |
| `highcut` | $f_{\mathrm{High}}$ | Upper band-pass cutoff (Hz) | 200 | 40–250 |
| `spikeDeletion` | – | Spike removal on or off | on | – |
| `spikeDeletionSD` | $v_{\mathrm{spike}}$ | Spike threshold in moving standard deviations | 5 | 1–5 |
| `mode_ENFactor_ratio` | $F_{\mathrm{hi}}$, $F_{\mathrm{lo}}$ | Bands of the ratio-based index | `bgta` | see below |
| `mode_ENFactor_threshold` | $F_{\mathrm{th}}$ | Band of the threshold-based index | `threshbeta` | see below |
| `combinedAlpha` | $\alpha$ | Weight of the threshold-based index in the hybrid index | 0.5 | 0–1 |
| `baseDuration_ENFactor` | $t_b$ | Baseline duration (s) | 10 | 10–30 |
| `minusPenalty` | $\rho$ | Penalty on negative Page–Hinkley increments | 3 | 1–50 |
| `peakThreshold` | $v_{\mathrm{peak}}$ | Relative threshold that defines the peak crossing | 0.5 | 0.2–0.9 |
| `detectOriginThreshold` | $v_{\mathrm{onset}}$ | Relative threshold that defines the onset | 0.01 | 0.0001–0.1 |
| `detectPeakLow` | $h_{\mathrm{low}}$ | Lower hysteresis threshold for peak counting | 0.1 | 0.01–0.8 |
| `detectPeakHigh` | $h_{\mathrm{high}}$ | Upper hysteresis threshold for peak counting | 0.2 | 0.1–0.9 |
| `numPeaks` | $v_{\mathrm{pnum}}$ | Onset is removed at this number of peaks or more | 5 | 2–10 |
| `omitLowPHmax_EI` | $v_{\mathrm{del}}$ | Percentile below which a low Page–Hinkley maximum removes the onset | 10 | 0–75 |
| `seizureWindow` | $t_{\mathrm{win}}$ | Post-onset window for the amplitude factor (s) | 1 | 1–10 |

The dialog requires `detectPeakLow` to be smaller than `detectPeakHigh`. Applying a change clears the cached results. Run **Calculate SOLI** again.

The upper limit of 250 Hz for `highcut` is a tuning range of the software. The effective upper cutoff is limited to $f_s/2 - 1$ Hz at the processing rate.

## Frequency bands

Both endpoints are inclusive. Each band uses the Morlet bins that fall inside it.

| `mode_ENFactor_ratio` | High band (numerator) | Low band (denominator) |
|---|---|---|
| `bgta` | 12.5–97 Hz | 3.5–12.4 Hz |
| `over40` | 41–97 Hz | 3.5–39 Hz |
| `over60` | 61–120 Hz | 3.5–59 Hz |
| `l5h` | 5–24 Hz | 0.1–4.9 Hz |

| `mode_ENFactor_threshold` | Band |
|---|---|
| `threshbeta` | 12.5–97 Hz |
| `thresh40` | 40–97 Hz |
| `threshall` | 0.1–97 Hz |

A band that contains no Morlet bin at the processing rate and cutoffs in use raises an error. For example, `over60` needs an upper cutoff above 61 Hz.

## Settings outside the dialog

| Field | Meaning | Default |
|---|---|---|
| `EICalculationMethod` | Series that enters the Page–Hinkley statistic: `combined`, `ratio` or `threshold` | `combined` |
| `powerSupplyNoiseF` | Notch frequency at import (Hz). Set before opening files. 0 disables the notch | 60 |
| `timeDiffsSD` | Screening width for delays across episodes (standard deviations) | 2 |
| `ampSD` | Screening width for amplitude factors across episodes (standard deviations) | 2 |
| `omitLowPHmax_mode` | `as episode` computes the percentile within each episode. Any other value pools all episodes | `as episode` |
| `includeOpenEndedPeak` | Search for the maximum up to the end of the trace | `true` |
| `showPHStatOverview` | Show Page–Hinkley traces of all pairs and episodes after the calculation | `false` |

Example:

~~~matlab
v = launchTAILOR("fixed");
v.UserData.par.powerSupplyNoiseF = 50;   % before opening files
v.UserData.openEDF(files);
v.UserData.par.minusPenalty = 5;         % before calculateSOLI
r = v.UserData.calculateSOLI();
~~~

The fields `onLowcut` and `onHighcut` are fixed to `true`. The fields `selectedChannelNum`, `bipolarChannelPairNum` and `numChannels` are retained for compatibility with earlier session logs and do not affect the EDF workflow.

## Starting profiles

| Setting | `fixed` | `evaluation` | `ei` |
|---|---|---|---|
| `spikeDeletion` | on | off | on |
| `spikeDeletionSD` | 5 | 5 | 5 |
| `EICalculationMethod` | `combined` | `combined` | `ratio` |
| `combinedAlpha` | 0.5 | 0.5 | 0 |
| `minusPenalty` | 3 | 3 | 1 |
| `mode_ENFactor_ratio` | `bgta` | `bgta` | `bgta` |

All other settings are identical across profiles. The `ei` profile is the EI-based comparator of the study: the ratio-based index with the original Page–Hinkley statistic ($\rho = 1$), inside the same preprocessing and quality control.
