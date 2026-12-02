%% ECG Analysis — Steps 1–9
clear; close all; clc;

% Keep this script in the same folder as the three recording files.
root = fileparts(mfilename('fullpath'));
if isempty(root), root = pwd; end

out = fullfile(root,'ECG_Deliverables');
if ~exist(out,'dir'), mkdir(out); end

names = {'Resting','Exercise','Box Breathing'};
files = {'Resting.mat','Exercise (1).mat','BoxBreathing.mat'};

if exist(fullfile(root,files{2}),'file') ~= 2 && ...
        exist(fullfile(root,'Exercise.mat'),'file') == 2
    files{2} = 'Exercise.mat';
end

R_threshold = 0.45;
minDistance = 0.28;

D = struct([]);

%% Step 1 — Load Data

for k = 1:3
    S = load(fullfile(root,files{k}),'b1');

    assert(isfield(S,'b1') && size(S.b1,2)>=2, ...
        'Missing ECG data in %s',files{k});

    D(k).time = double(S.b1(:,1));
    D(k).ecg = double(S.b1(:,2));

    assert(all(isfinite(D(k).time)) && ...
        all(isfinite(D(k).ecg)) && ...
        all(diff(D(k).time)>0), ...
        'Invalid samples in %s',files{k});

    assert(D(k).time(1)<=10 && D(k).time(end)>=180, ...
        'Recording too short: %s',files{k});

    D(k).fs = 1/median(diff(D(k).time));
end

rest_time = D(1).time;
rest_ecg = D(1).ecg;

ex_time = D(2).time;
ex_ecg = D(2).ecg;

box_time = D(3).time;
box_ecg = D(3).ecg;


%% Steps 2.4 and 2.6 — Ten-Second ECG Plots

for k = 1:3
    [t,y] = window_data(D(k),10,20);

    f = figure('Color','w');

    ecg_plot(t,y,names{k},[10 20]);

    save_fig(f,out,sprintf('02_%d_10s_%s', ...
        k,strrep(names{k},' ','_')));
end


%% Step 2.7 — 60-Second ECG Comparison

f = figure('Color','w','Position',[100 100 1100 850]);

for k = 1:3
    [t,y] = window_data(D(k),120,180);

    subplot(3,1,k);
    ecg_plot(t,y,names{k},[120 180]);
end

if exist('sgtitle','file')
    sgtitle('60-Second ECG Comparison');
else
    annotation(f,'textbox',[0.1 0.95 0.8 0.04], ...
        'String','60-Second ECG Comparison', ...
        'EdgeColor','none', ...
        'HorizontalAlignment','center');
end

save_fig(f,out,'03_60s_Comparison');


%% Step 4 — Default findpeaks (Resting and Exercise)

for k = 1:2
    [t,y] = window_data(D(k),120,130);

    [p,l] = detect_peaks(y,t,-Inf,0);

    f = figure('Color','w','Position',[100 100 1000 650]);

    subplot(2,1,1);
    ecg_plot(t,y,names{k},[120 130]);

    subplot(2,1,2);
    ecg_plot(t,y,[names{k} ' - Default Peak Detection'],[120 130]);

    hold on;
    plot(l,p,'rv','MarkerSize',5);
    hold off;

    save_fig(f,out,sprintf('04_Default_Peaks_%s',names{k}));
end


%% Step 5 — R-Wave Peaks

for k = 1:2
    [t,y] = window_data(D(k),120,130);

    [p,l] = detect_peaks(y,t,R_threshold,minDistance);

    f = figure('Color','w','Position',[100 100 1000 650]);

    subplot(2,1,1);
    ecg_plot(t,y,names{k},[120 130]);

    subplot(2,1,2);
    ecg_plot(t,y,[names{k} ' - R Peaks Only'],[120 130]);

    hold on;
    plot(l,p,'rv','MarkerSize',7,'LineWidth',1.2);
    hold off;

    save_fig(f,out,sprintf('05_R_Peaks_%s',names{k}));
end


%% Step 6 — Detect R Peaks and Overlay Heartbeats (120–180 s)

for k = 1:3
    [t,y] = window_data(D(k),120,180);

    [p,l] = detect_peaks(y,t,R_threshold,minDistance);

    D(k).R_peaks = p(:);
    D(k).R_times = l(:);

    assert(numel(l)>=3,'Too few R peaks in %s',names{k});

    f = overlay_beats(D(k),names{k},120,180);

    save_fig(f,out,sprintf('06_Overlay_%s', ...
        strrep(names{k},' ','_')));
end

locsR_full = D(1).R_times;
locsE_full = D(2).R_times;
locsB_full = D(3).R_times;

pksR_full = D(1).R_peaks;
pksE_full = D(2).R_peaks;
pksB_full = D(3).R_peaks;


%% Step 7 — RR Intervals and Heart Rate Distributions

for k = 1:3
    r = D(k).R_times;

    % Calculate RR intervals manually and using diff()
    D(k).RR_manual = r(2:end)-r(1:end-1);
    D(k).RR = diff(r);

    assert(isequal(D(k).RR_manual,D(k).RR), ...
        'RR methods disagree.');

    % Convert RR intervals to heart rate (bpm)
    D(k).HR = 60./D(k).RR;
end

rest_R = locsR_full;
ex_R = locsE_full;

RR_rest_manual = D(1).RR_manual;
RR_ex_manual = D(2).RR_manual;

RR_rest_diff = D(1).RR;
RR_ex_diff = D(2).RR;

HR_rest = D(1).HR;
HR_ex = D(2).HR;
HR_box = D(3).HR;

% Common histogram bin edges
lo = floor(min([HR_rest; HR_ex])/2)*2;
hi = ceil(max([HR_rest; HR_ex])/2)*2;

if hi<=lo
    hi = lo+2;
end

edges = lo:2:hi;

% Heart rate histograms
f = figure('Color','w');

for k = 1:2
    subplot(2,1,k);

    histogram(D(k).HR,edges);

    title([names{k} ' Heart Rate Distribution']);
    xlabel('Heart Rate (bpm)');
    ylabel('Count');

    xlim([lo hi]);
    grid on;
end

save_fig(f,out,'07_HR_Histograms');

% Combine heart rate data using column vectors
combined = [HR_rest(:); HR_ex(:)];

group = [ones(numel(HR_rest),1); ...
         2*ones(numel(HR_ex),1)];

% Heart rate boxchart
f = figure('Color','w');

if exist('boxchart','file')
    boxchart(group,combined);
    xticks([1 2]);
    xticklabels({'Resting','Exercise'});
else
    basic_boxplot(HR_rest,HR_ex);
end

title('Resting vs Exercise Heart Rate');
ylabel('Heart Rate (bpm)');
grid on;

save_fig(f,out,'07_HR_Boxchart');


%% Step 8 — R- and T-Wave Maximum Absolute Slopes (Resting)

t = rest_time;
y = rest_ecg;
r = locsR_full;

N = round(0.05*D(1).fs);

R_speeds = [];
T_speeds = [];
T_times = [];

for i = 1:numel(r)

    % Find the index of the R peak
    [~,ir] = min(abs(t-r(i)));

    % Search for T peak 0.10–0.30 seconds after the R peak
    a = r(i)+0.10;
    b = min(r(i)+0.30,180);

    if i<numel(r)
        b = min(b,r(i+1)-0.10);
    end

    ix = find(t>=a & t<=b);

    if numel(ix)<3
        continue;
    end

    % Find local maxima within the T-wave search window
    ySegment = y(ix);
    peakIdx = local_maxima(ySegment);

    if isempty(peakIdx)
        continue;
    end

    p = ySegment(peakIdx);
    l = ix(peakIdx);

    % Select the largest T-wave peak
    [~,j] = max(p);
    it = l(j);

    % Check that both derivative windows are valid
    if ir-N<1 || it-N<1 || ...
            ir+N>numel(y) || it+N>numel(y)
        continue;
    end

    if t(ir-N)<120 || t(it+N)>180
        continue;
    end

    ri = ir-N:ir+N;
    ti = it-N:it+N;

    % Calculate maximum absolute voltage slopes (mV/s)
    R_speeds(end+1,1) = ...
        max(abs(diff(y(ri))./diff(t(ri))));

    T_speeds(end+1,1) = ...
        max(abs(diff(y(ti))./diff(t(ti))));

    T_times(end+1,1) = t(it);
end

assert(~isempty(R_speeds), ...
    'No complete R/T wave pairs found.');

% Compare R- and T-wave speeds
f = figure('Color','w');

maxSpeed = max([R_speeds; T_speeds]);
e = linspace(0,max(maxSpeed*1.01,eps),21);

histogram(R_speeds,e,'FaceAlpha',0.55);
hold on;

histogram(T_speeds,e,'FaceAlpha',0.55);
hold off;

legend('R-wave speed','T-wave speed');
title('Speed of R vs T Pulses');
xlabel('Maximum |dV/dt| (mV/s)');
ylabel('Count');

grid on;

save_fig(f,out,'08_R_T_Speed_Histogram');


%% Step 9 — Two-Sample t-Tests

% (A) Resting vs Exercise heart rates
[h1,p1] = two_sample_test(HR_rest,HR_ex);

fprintf('\nT-test: Resting vs Exercise Heart Rate\n');
fprintf('p-value = %.6e\n',p1);

if h1 == 1
    fprintf('Reject null hypothesis.\n');
    fprintf('Heart rates are significantly different.\n');
else
    fprintf('Fail to reject null hypothesis.\n');
    fprintf('No significant difference was found.\n');
end

% (B) Compare two equal-duration resting windows
r1 = rest_R(rest_R<150);
r2 = rest_R(rest_R>=150);

HR_rest1 = 60./diff(r1);
HR_rest2 = 60./diff(r2);

assert(numel(HR_rest1)>=2 && numel(HR_rest2)>=2, ...
    'Too few intervals for t-test.');

[h2,p2] = two_sample_test(HR_rest1,HR_rest2);

fprintf('\nT-test: First vs Second Resting Window\n');
fprintf('p-value = %.6e\n',p2);

if h2 == 1
    fprintf('Reject null hypothesis.\n');
    fprintf('Resting windows are significantly different.\n');
else
    fprintf('Fail to reject null hypothesis.\n');
    fprintf('No significant difference was found.\n');
end


%% Summary of Results

Condition = names(:);

RPeaks = arrayfun(@(s)numel(s.R_times),D);
MeanHR = arrayfun(@(s)mean(s.HR),D);
SDHR = arrayfun(@(s)std(s.HR),D);

Summary = table(Condition,RPeaks(:),MeanHR(:),SDHR(:), ...
    'VariableNames',{'Condition','RPeaks','MeanHR','SDHR'});

Comparison = {'Resting vs Exercise'; ...
              'Resting 120-150 vs 150-180 s'};

RejectNull = logical([h1;h2]);
PValue = [p1;p2];

Tests = table(Comparison,RejectNull,PValue);

fprintf('\nHeart Rate Summary:\n');
disp(Summary);

fprintf('\nT-Test Results:\n');
disp(Tests);

fprintf('Mean maximum R-wave slope: %.3f mV/s\n', ...
    mean(R_speeds));

fprintf('Mean maximum T-wave slope: %.3f mV/s\n', ...
    mean(T_speeds));


%% Save Results

writetable(Summary,fullfile(out,'Heart_Rate_Summary.csv'));
writetable(Tests,fullfile(out,'T_Test_Results.csv'));

save(fullfile(out,'ECG_analysis_results.mat'), ...
    'D','Summary','Tests', ...
    'HR_rest','HR_ex','HR_box', ...
    'HR_rest1','HR_rest2', ...
    'R_speeds','T_speeds','T_times', ...
    'h1','h2','p1','p2', ...
    'R_threshold','minDistance');

fprintf('\nDeliverables saved to: %s\n',out);


%% Local Functions — Keep at End of Script

% Extract data within a specified time window
function [t,y] = window_data(d,a,b)

    idx = d.time>=a & d.time<=b;

    t = d.time(idx);
    y = d.ecg(idx);

    t = t(:);
    y = y(:);

end


% Plot ECG data
function ecg_plot(t,y,ttl,limits)

    plot(t,y,'LineWidth',1.2);

    title(ttl,'FontSize',16);
    xlabel('Time (s)');
    ylabel('ECG (mV)');

    xlim(limits);

    ymin = min(-0.30,min(y)-0.02);
    ymax = max(0.80,max(y)+0.02);

    ylim([ymin ymax]);

    set(gca,'FontSize',12);
    grid on;

end


% Overlay heartbeats aligned at their R peaks
function f = overlay_beats(d,ttl,a,b)

    pre = round(0.2*d.fs);
    post = round(0.4*d.fs);

    f = figure('Color','w');
    hold on;

    for j = 1:numel(d.R_times)

        [~,i] = min(abs(d.time-d.R_times(j)));

        if i-pre<1 || i+post>numel(d.ecg)
            continue;
        end

        ix = i-pre:i+post;

        if d.time(ix(1))<a || d.time(ix(end))>b
            continue;
        end

        segment_time = d.time(ix)-d.R_times(j);
        segment_ecg = d.ecg(ix);

        plot(segment_time,segment_ecg, ...
            'Color',[0.25 0.45 0.85], ...
            'LineWidth',0.7);

    end

    hold off;

    title(['Heartbeat Overlay - ' ttl]);
    xlabel('Time Relative to R Peak (s)');
    ylabel('ECG (mV)');

    xlim([-0.2 0.4]);

    set(gca,'FontSize',12);
    grid on;

end


% Save figures as MATLAB figures and PNG images
function save_fig(f,out,name)

    drawnow;

    savefig(f,fullfile(out,[name '.fig']));

    print(f,fullfile(out,[name '.png']), ...
        '-dpng','-r200');

end


% Identify local maxima
function idx = local_maxima(y)

    y = y(:);

    if numel(y)<3
        idx = zeros(0,1);
        return;
    end

    % Identify the first sample of each plateau
    changes = [1; find(diff(y)~=0)+1];
    v = y(changes);

    if numel(v)<3
        idx = zeros(0,1);
        return;
    end

    idx = changes(find( ...
        v(2:end-1)>v(1:end-2) & ...
        v(2:end-1)>v(3:end))+1);

end


% Detect peaks with optional height and distance requirements
function [p,l] = detect_peaks(y,t,height,minDistance)

    y = y(:);
    t = t(:);

    % Use MATLAB findpeaks when available
    if exist('findpeaks','file') == 2

        try

            if minDistance == 0
                [p,l] = findpeaks(y,t);
            else
                [p,l] = findpeaks(y,t, ...
                    'MinPeakHeight',height, ...
                    'MinPeakDistance',minDistance);
            end

            p = p(:);
            l = l(:);

            return;

        catch
            % Use local peak detection if findpeaks is unavailable
        end

    end

    % Identify peaks exceeding the minimum height
    idx = local_maxima(y);
    idx = idx(y(idx)>=height);

    % Sort peaks from tallest to shortest
    [~,order] = sort(y(idx),'descend');

    selected = zeros(numel(idx),1);
    n = 0;

    % Enforce minimum peak separation
    for j = order(:)'

        if n == 0 || all(abs( ...
                t(idx(j))-t(selected(1:n)))>=minDistance)

            n = n+1;
            selected(n) = idx(j);

        end

    end

    idx = sort(selected(1:n));

    p = y(idx);
    l = t(idx);

end


% Two-sample t-test assuming equal variances
function [h,p] = two_sample_test(x,y)

    x = x(:);
    y = y(:);

    % Use MATLAB ttest2 when available
    if exist('ttest2','file') == 2

        try
            [h,p] = ttest2(x,y);
            return;

        catch
            % Use manual t-test if toolbox is unavailable
        end

    end

    nx = numel(x);
    ny = numel(y);

    df = nx+ny-2;

    % Calculate pooled variance
    pooled = ((nx-1)*var(x)+(ny-1)*var(y))/df;

    % Calculate standard error
    se = sqrt(pooled*(1/nx+1/ny));

    if se == 0

        p = double(mean(x)==mean(y));

    else

        statistic = (mean(x)-mean(y))/se;

        % Calculate two-tailed p-value
        p = betainc(df/(df+statistic^2),df/2,0.5);

    end

    h = p<0.05;

end


% Alternative boxplot for older MATLAB versions
function basic_boxplot(x,y)

    data = {x,y};

    hold on;

    for k = 1:2

        v = sort(data{k}(:));
        n = numel(v);

        % Calculate quartiles
        q = interp1( ...
            [0; ((1:n)'-0.5)/n; 1], ...
            [v(1); v; v(end)], ...
            [0.25 0.50 0.75]);

        spread = q(3)-q(1);

        % Determine whisker limits
        inside = v(v>=q(1)-1.5*spread & ...
                   v<=q(3)+1.5*spread);

        lo = min(inside);
        hi = max(inside);

        % Draw box
        plot(k+[-0.25 0.25 0.25 -0.25 -0.25], ...
            q([1 1 3 3 1]),'b-');

        % Draw median
        plot(k+[-0.25 0.25],[q(2) q(2)], ...
            'r-','LineWidth',1.5);

        % Draw whiskers
        plot([k k],[lo q(1)],'k--');
        plot([k k],[q(3) hi],'k--');

        plot(k+[-0.12 0.12],[lo lo],'k-');
        plot(k+[-0.12 0.12],[hi hi],'k-');

        % Plot outliers
        outside = v(v<lo | v>hi);

        plot(k*ones(size(outside)),outside,'r+');

    end

    hold off;

    xlim([0.5 2.5]);

    set(gca,'XTick',[1 2], ...
        'XTickLabel',{'Resting','Exercise'});

end