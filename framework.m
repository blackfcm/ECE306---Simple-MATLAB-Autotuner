%% Autotuner Project Framework

inputFile = 'melody.wav';
outputFile = 'tuned.wav';

tempo = 120;  % beats per minute

% use the tempo to compute the duration of each beat
beatDuration = 60/tempo;

% load the melody
[x,fs] = audioread(inputFile);

% plot one second waveform in time domain
x1 = x(1:fs);
t = (0:length(x1)-1)/fs;

figure;
plot(t,x1);
ylim([-0.5,0.5]);
xlabel('Time');
ylabel('Amplitude');
title('One Second Waveform In Time Domain');

% play the melody (out-of-tune)
soundsc(x,fs);
% correct the melody with your autotuner (defined below)
autotune(inputFile, outputFile, beatDuration)

% plot the spectrogram of the original and tuned audio files
figure;
subplot(121); plot_spectrogram(inputFile);
subplot(122); plot_spectrogram(outputFile);


function fout = quantize(fin)
% Quantize a frequency in Hz to the nearest MIDI note.
    n = 69 + 12 * log2(fin/440);
    n_rounded = round(n);
    fout = 440 * 2^((n_rounded - 69) /12);
end

function plot_spectrogram(filename, Nfft, hop, midi_range)
% Visualize frequency content of a signal over time.
%
% Inputs:
%   filename: name of the audio file
%   Nfft : FFT size (e.g., 2048 or 4096)
%   hop  : hop size between frames (e.g., Nfft/4)
%   midi_range : interval to plot
%
% Example:
%   plot_spectrogram('melody.wav');

    if nargin < 2, Nfft = 8192; end
    if nargin < 3, hop  = Nfft/4; end
    if nargin < 4, midi_range = [50 72]; end

    % load the audio file x with sampling frequency fs
    [x,fs] = audioread(filename);
    % window function
    win = hann(Nfft, "periodic");

    % compute the short-time Fourier transform S
    % each Fourier transform has length Nfft
    % the Fourier transforms are evenly spaced apart by hop samples
    S = [];
    for i = 1:hop:length(x)-Nfft
        frame = x(i:i + Nfft -1) .* win;
        S(:,end+1) = fft(frame);
    end

    S = S(1:Nfft/2 , :);
    % Convert the magnitude to decibels
    Sdb = 20*log10(abs(S) + eps);

    % Time and frequency axes
    t = (0:size(S,2)-1) * hop / fs;
    f = linspace(0, fs/2, size(S,1));

    % Plot
    imagesc(t, f, Sdb); hold on;
    axis xy;
    colormap(jet);
    clim([max(Sdb(:))-80, max(Sdb(:))]);  % dynamic range
    xlim([0 7.5]);
    ylim([150 500]);

    % overlay MIDI lines for each note in midi_range
    for m = midi_range(1):midi_range(2)
        fm = 440 * 2^((m-69)/12);
        yline(fm,'w--');
    end

    hold off;
    xlabel("Time (s)");
    ylabel("Frequency (Hz)");
    title("Spectrogram (STFT Magnitude in dB)");
end


function autotune(inputFile, outputFile, beatDuration)

% AUTOTUNE  Simple auto-tuner: pitch detection + pitch correction
%   autotune('in.wav','out.wav', 1.0)
%
% Steps:
%   1) Load audio
%   2) Frame-based pitch detection via discrete Fourier transform
%   3) Snap pitch to nearest musical note
%   4) Compute pitch shift ratio frame-by-frame
%   5) Apply time-domain pitch shifting (resampling)

    % Load audio x with sampling rate fs
    [x,fs] = audioread(inputFile);
    % beat duration in samples
    Nbeat = round(beatDuration*fs);

    % number of beats
    nBeats = floor(length(x)/Nbeat);

    y = [];

    % for each beat
    for k = 1:nBeats

        % extract the segment
        idx = (k-1)*Nbeat + (1:Nbeat);
        seg = x(idx);

        % Apply window function to the segment
        w = hann(length(seg),'periodic');
        seg_win = seg .* w;

        % discrete Fourier transform
        Nfft = 2^nextpow2(length(seg_win)*8);
        X = fft(seg_win,Nfft);

        % Find peak index
        [~,kpeak] = max(abs(X(1:Nfft/2)));

        % peak frequency in Hz
        f_detected = (kpeak-1) * fs / Nfft;

        % Snap to nearest MIDI note
        f_target = quantize(f_detected);
        fprintf('Beat %d: %.1f Hz -> %.1f Hz\n', k, f_detected, f_target);
        % resampling ratio
        ratio = f_target / f_detected;

        % resample the segment according to the resampling ratio
        old_len = length(seg);
        new_len = round(old_len/ratio);
        seg_shifted = resample(seg, new_len , old_len);
        % append the segment to the full signal
        y = [y; seg_shifted];
    end

    % Normalize the signal y to avoid clipping
    y = y / max(abs(y));
    % Write the audio to the output file
    audiowrite(outputFile, y , fs);
end