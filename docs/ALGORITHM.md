# Algorithm and code map

This document follows one seizure clip from EDF import to the patient-level scores and names the function that implements each step. Section III of the manuscript gives the derivation. Symbols follow the manuscript. Setting names in `code font` are fields of `viewer.UserData.par` and are listed in [PARAMETERS.md](PARAMETERS.md).

All functions except the EDF reader are local functions in `src/tailorViewer.m`.

## Overview

| Step | Function | Output |
|---|---|---|
| 1. Import and bipolar derivation | `tailorReadEdfCase` | Bipolar signals in µV, one row per pair and one column per episode |
| 2. Processing rate | `preprocessEpisodeEpisode` | Signals at the processing rate $f_s$ |
| 3. Band-pass filter and optional spike removal | `bandPass_manual`, `spikeRemovalLP` | Filtered signal |
| 4. Wavelet power and energy index | `createAnalysisCWTFilterBank`, `calculateENFactor` | $E_{\mathrm{ratio}}[n]$, $E_{\mathrm{thresh}}[n]$, $E[n]$ |
| 5. Modified Page–Hinkley statistic | `calculatePH` | $\mathrm{PHstat}[n]$ |
| 6. Onset detection | `detectOrigIdx` | Onset index $n_{\mathrm{on}}$ |
| 7. Amplitude factor | `soliChannel` | $\mathrm{AF}$ for one pair and episode |
| 8. Quality control, delays, TF and SOLI | `showAllEpisodeEIAnalysis` | Report structure `r` |

Steps 3 to 6 are shared by the **Time-Frequency Analysis** view (`reviewEpisode`) and the SOLI calculation through `computePH_and_ER_forChannel`, so the detail plot shows the same quantities that are scored. The onset marker in the detail plot is the result of step 6 before quality control.

## 1. Import and bipolar derivation

`tailorReadEdfCase(files, notchHz, contactNames)` reads one continuous EDF or EDF+C file per episode.

1. Signal labels are normalized by removing an `EEG ` prefix and a `-REF` suffix. The contact list selects the monopolar contacts.
2. Each contact name is split into a shaft name and a trailing contact number. Contacts are sorted by shaft and number.
3. Signals are converted to µV.
4. A zero-phase notch is applied to the monopolar signals: second-order Butterworth band-stop with half-power frequencies at `powerSupplyNoiseF` ± 1 Hz, designed at the acquisition rate (`butter(1, ..., 'stop')` with `filtfilt`).
5. The mean of each monopolar signal is removed.
6. For contacts $k$ and $k+1$ on the same shaft the bipolar signal is contact $k$ minus contact $k+1$. The pair is named `A1–A2` with an en dash. Pairs are not formed across a gap in numbering.

All files must share one sampling rate. If file names begin with a BIDS subject label (`sub-...`), all files must carry the same label. A pair that is absent from an episode is filled with NaN for that episode and skipped in the analysis.

## 2. Processing rate

`preprocessEpisodeEpisode` applies two rules in this order.

1. If the acquisition rate is above 512 Hz and the clip has at least 153,600 samples, the clip is resampled to 512 Hz (`resample`).
2. If the clip then lasts at least 300 s, the rate is halved (`decimate`). A 512 Hz clip of 300 s or more is therefore processed at 256 Hz.

The rate used for each episode is returned in `r.fsEpisodes`. Sample-count dependent quantities, including the amplitude factor, change with the processing rate. Use clips of comparable length within a patient.

## 3. Filtering and spike removal

A pair is skipped for an episode when its signal contains a non-finite value or is constant.

`bandPass_manual` applies a zero-phase Butterworth band-pass (`butter(4, ...)` with `filtfilt`) between $f_{\min}=\max(f_{\mathrm{Low}}, 0.1)$ Hz and $f_{\max}=\min(f_{\mathrm{High}}, f_s/2-1)$ Hz. Normalized cutoffs are bounded by 0.001 and 0.999.

When `spikeDeletion` is on, `spikeRemovalLP` processes the whole clip, including the ictal interval.

1. The band-passed signal is high-pass filtered at 1 Hz (fourth-order Butterworth, zero phase) and rectified.
2. A sample is flagged when the rectified value exceeds $v_{\mathrm{spike}}$ times the moving standard deviation of the rectified signal over 1 s.
3. Each flagged interval is extended in both directions while the rectified value exceeds the mean plus one standard deviation of the moving standard deviation.
4. The interval is replaced by interpolation between the two adjacent samples.

Spike removal prevents isolated transients from inflating the baseline or triggering an early detection. It can also attenuate sharp ictal activity.

## 4. Wavelet power and energy index

`createAnalysisCWTFilterBank` builds an analytic Morlet filter bank (`cwtfilterbank`, wavelet `amor`) between $f_{\min}$ and $f_{\max}$. One bank is built per episode and reused for all pairs. With CWT coefficients $w[n,m]$ at frequency bins $f_m$, the frequency-weighted power is

$$P[n,m] = |w[n,m]|^2 f_m .$$

`calculateENFactor` then computes the energy indices.

- The interior interval $\mathcal V$ excludes $t_{\mathrm{trim}} = 2$ s at each end of the clip.
- The baseline $\mathcal B$ is the first $N_{\mathrm{base}} = \lfloor \min(t_b f_s,\ 0.1\,|\mathcal V|) \rfloor$ samples of $\mathcal V$. The start of every clip must therefore be preictal.
- $P_{\mathrm H}[n]$, $P_{\mathrm L}[n]$ and $P_{\mathrm T}[n]$ are means of $P[n,m]$ over the bins of the high band, the low band and the threshold band. The bands are selected by `mode_ENFactor_ratio` and `mode_ENFactor_threshold`.

Ratio-based index, with $R_b$ the ratio of mean baseline powers:

$$E_{\mathrm{ratio}}[n] = \frac{1}{R_b}\,\frac{P_{\mathrm H}[n]}{P_{\mathrm L}[n]}, \qquad R_b = \frac{\sum_{n\in\mathcal B} P_{\mathrm H}[n]}{\sum_{n\in\mathcal B} P_{\mathrm L}[n]}$$

Threshold-based index, with $H_b$ the mean baseline power in the threshold band:

$$E_{\mathrm{thresh}}[n] = \frac{P_{\mathrm T}[n]}{H_b}$$

Hybrid index:

$$E[n] = (1-\alpha)\,E_{\mathrm{ratio}}[n] + \alpha\, s\, E_{\mathrm{thresh}}[n], \qquad s = \frac{\max_{n\in\mathcal V} E_{\mathrm{ratio}}[n]}{\max_{n\in\mathcal V} E_{\mathrm{thresh}}[n]}$$

`EICalculationMethod` selects which series enters the Page–Hinkley statistic: `combined` uses $E[n]$, `ratio` uses $E_{\mathrm{ratio}}[n]$ and `threshold` uses $E_{\mathrm{thresh}}[n]$. The baseline and the scale $s$ use the interior interval. The Page–Hinkley statistic uses the full trace.

## 5. Modified Page–Hinkley statistic

`calculatePH` accumulates deviations of the energy index from its running mean $\mu[n]$ with a fixed bias $\delta = 0.01$ and a penalty $\rho$ (`minusPenalty`) on negative increments.

$$d[n] = E[n] - \mu[n] - \delta, \qquad M[n] = \sum_{k \le n} p[k]\, d[k], \qquad p[k] = \begin{cases} 1, & d[k] \ge 0 \\ \rho, & d[k] < 0 \end{cases}$$

$$\mathrm{PHstat}[n] = M[n] - \min\bigl(0,\ \min_{u \le n} M[u]\bigr)$$

$\rho = 1$ gives the original Page–Hinkley statistic.

## 6. Onset detection

`detectOrigIdx` works on the part of the trace that starts at the first zero of $\mathrm{PHstat}$.

1. Detection requires at least two zero values of $\mathrm{PHstat}$.
2. $n_{\mathrm{peak}}$ is the first index, up to the maximum of the trace, where $\mathrm{PHstat}[n] > v_{\mathrm{peak}}\,\mathrm{PHstat}_{\max}$.
3. Tracing backward from $n_{\mathrm{peak}}$, the onset $n_{\mathrm{on}}$ is the first index with $\mathrm{PHstat}[n] < v_{\mathrm{onset}}\,\mathrm{PHstat}_{\max}$.
4. An onset at the first sample of the search interval is rejected.

The onset time in seconds from the start of the clip is stored in `r.onsetTimesSec` after quality control.

## 7. Amplitude factor

`soliChannel` computes the amplitude factor from the same energy series that entered the Page–Hinkley statistic. With $n_{\mathrm{off}} = \mathrm{round}(f_s \cdot 1\ \mathrm{s})$:

- Baseline: samples from the start of the clip to $n_{\mathrm{on}} - n_{\mathrm{off}}$. The amplitude factor is undefined when this baseline is shorter than $t_b$ or when its mean is not positive. With the default $t_b = 10$ s the onset must lie more than 11 s after the start of the clip.
- Post-onset window: $\lfloor f_s t_{\mathrm{win}} \rfloor$ samples starting at $n_{\mathrm{on}} + n_{\mathrm{off}}$, truncated at the end of the clip.

$$\mathrm{AF} = \frac{\sum_{n=a}^{b} E[n]}{\mu_{\mathrm{base}}}$$

The numerator is a sum and the denominator is a mean, as in the study. The amplitude factor therefore scales with the number of samples in the window.

## 8. Quality control and aggregation

`showAllEpisodeEIAnalysis` combines the pair-by-episode results. Rows are episodes and columns are pairs.

**Quality control of onsets.** An onset is removed when either condition holds.

- Peak count. A peak is one completed cycle in which $\mathrm{PHstat}$ rises above $h_{\mathrm{high}}\,\mathrm{PHstat}_{\max}$ and then falls below $h_{\mathrm{low}}\,\mathrm{PHstat}_{\max}$. The onset is removed for $v_{\mathrm{pnum}}$ or more peaks.
- Low maximum. $\mathrm{PHstat}_{\max}$ lies below the $v_{\mathrm{del}}$-th percentile of the finite maxima of all pairs in the same episode.

Quality control removes onset times only. Amplitude factors that were already computed are kept.

**Onset delay.** In each episode the delay of a pair is its onset time minus the earliest retained onset in that episode. For each pair, delays more than `timeDiffsSD` (2) standard deviations from the mean across episodes are omitted, and the median of the remaining delays is $\tilde{\Delta t}_j$ (`r.medianTimeDiff`). Ranking pairs by ascending $\tilde{\Delta t}_j$ gives the onset order.

**Time factor.** The medians are shifted so that the earliest is zero, giving $\tilde{\Delta t}_j^{(0)}$.

$$\mathrm{TF}_j = \frac{1}{\tilde{\Delta t}_j^{(0)} + \epsilon}, \qquad \epsilon = \min\Bigl(1\ \mathrm{s},\ 0.01\ \mathrm{s} + \frac{1}{N_\gamma} \sum_{k=1}^{N_\gamma} \tilde{\Delta t}_{(k)}^{(0)}\Bigr)$$

$N_\gamma = \lceil 0.2\,N_{\mathrm{in}} \rceil$ and $N_{\mathrm{in}}$ counts all input pairs, including pairs without a delay. If fewer than $N_\gamma$ pairs have a delay, $\epsilon = 1$ s.

**Amplitude factor.** For each pair, amplitude factors more than `ampSD` (2) standard deviations from the mean across episodes are omitted. The median of the rest is $\widetilde{\mathrm{AF}}_j$ (`r.medianAF`). Delays and amplitude factors are screened separately.

**SOLI.**

$$\mathrm{SOLI}_j = \frac{\mathrm{TF}_j\,\widetilde{\mathrm{AF}}_j}{\max_k \mathrm{TF}_k\,\widetilde{\mathrm{AF}}_k}$$

`r.SOLI_values` holds the product before normalization and `r.SOLI_normalized` the normalized score. SOLI is a within-patient ranking index. It is not a calibrated probability and is not comparable across patients.

`r.perEpisode` holds the corresponding episode-wise values. There the time factor uses the delays of one episode, and SOLI is normalized within the episode.

## Fixed constants

| Constant | Value | Location |
|---|---|---|
| Wavelet | Analytic Morlet (`amor`) | `createAnalysisCWTFilterBank` |
| Band-pass filter | Butterworth, `butter(4, ...)`, zero phase | `bandPass_manual` |
| Edge margin $t_{\mathrm{trim}}$ | 2 s | `calculateENFactor` |
| Baseline cap | 10% of the interior interval | `calculateENFactor` |
| Page–Hinkley bias $\delta$ | 0.01 | `calculatePH` |
| Offset after onset $t_{\mathrm{off}}$ | 1 s | `soliChannel` |
| Fraction of pairs for $\epsilon$, $\gamma$ | 0.2 | `showAllEpisodeEIAnalysis` |
| Notch half-width | 1 Hz | `tailorReadEdfCase` |
| Resampling thresholds | 512 Hz, 153,600 samples, 300 s | `preprocessEpisodeEpisode` |
