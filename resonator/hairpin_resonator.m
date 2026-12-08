%% Hairpin microstrip resonator, 2-port, 2.87 GHz (final design)
% 3-section tapped hairpin on Rogers 4003C (0.508 mm, 2 oz Cu), designed with
% the analytical hairpin equations, then tuned by scaling the resonator spacing.
% Full-wave S-parameters are computed over 2.53-3.17 GHz.
% Author: Nicholas Wind
% Requires MATLAB with the RF PCB Toolbox (tested on R2024a).

clear; clc;

% Parameters to edit
f0_GHz    = 3.167;      % Design-equation centre frequency (GHz). Set above 2.87 GHz because
                         % the widened spacing (spacingScale) pulls the EM-simulated
                         % resonance down to ~2.86 GHz.
FBW_pct   = 1.00;
N         = 3;         % Filter/resonator order (number of hairpins)
Ripple_dB = 0.1;
Z0        = 50;        % System impedance

% Stack-up: Rogers 4003C, 0.508 mm, 2 oz copper 
eps_r     = 3.55;      % Dielectric constant
loss_tan  = 0.0027;    % Loss tangent
h_sub_mm  = 0.508;     % Substrate thickness
h_sub     = h_sub_mm * 1e-3; 

cu_oz     = 2;               % Copper weight
t_cu      = cu_oz * 35e-6;   % Approx Copper thickness (m)

% Fine-tuning stuff
spacingScale = 1.5;  % >1 = bigger gaps, weaker coupling, higher Q
                      % <1 = smaller gaps, stronger coupling, lower Q
numPoints = 121;

f0      = f0_GHz * 1e9;

f_min  = f0 * 0.8;
f_max  = f0 * 1.0;
freq   = linspace(f_min, f_max, numPoints);

% Stack
% Rogers 4003C dielectric
d = dielectric;
d.Name        = 'Rogers4003C';
d.EpsilonR    = eps_r;
d.LossTangent = loss_tan;
d.Thickness   = h_sub;

% Copper metal
m = metal('Copper');
m.Thickness   = t_cu;

% HAIRPIN Stuff
hpf = filterHairpin;
hpf.FeedType    = 'Tapped'; % 'Tapped' or 'Coupled'
hpf.FilterOrder = N;
hpf.Substrate   = d;
hpf.Conductor   = m;
hpf.Height      = h_sub;

% Design using analytical hairpin equations
hpf = design(hpf, f0, ...
    'FBW',          FBW_pct, ...
    'RippleFactor', Ripple_dB, ...
    'Z0',           Z0);

% scaling spacing between resonators
hpf.Spacing = hpf.Spacing * spacingScale;

% S-Params & Q estimate
sobj = sparameters(hpf, freq, Z0);

S21_mag = squeeze(abs(sobj.Parameters(2,1,:)));
S11_mag = squeeze(abs(sobj.Parameters(1,1,:)));

% Plots
figure('Name','Hairpin geometry');
show(hpf); view(-37,30);
title(sprintf('Hairpin Microstrip Resonator'));

figure('Name','S-parameters');
rfplot(sobj); grid on;
xlim([f_min f_max]/1e9);

figure;
rfplot(sobj,'angle')

% Resonance metrics (added for the repository)
S21_dB = 20*log10(S21_mag);  S11_dB = 20*log10(S11_mag);
[S21_pk, kpk] = max(S21_dB);  f_pk = freq(kpk);
thr = S21_pk - 3;                                  % -3 dB below the S21 peak
kL  = find(S21_dB(1:kpk) < thr, 1, 'last');
kR  = kpk - 1 + find(S21_dB(kpk:end) < thr, 1, 'first');
QL  = f_pk / (freq(kR) - freq(kL));                % loaded Q = f0 / BW_3dB
[S11_min, kmin] = min(S11_dB);
fprintf('S21 peak         : %.3f GHz, %.2f dB (insertion loss)\n', f_pk/1e9, S21_pk);
fprintf('S11 minimum      : %.3f GHz, %.2f dB (return loss)\n', freq(kmin)/1e9, S11_min);
fprintf('S21 -3 dB BW     : %.1f MHz  ->  loaded Q = %.1f\n', (freq(kR)-freq(kL))/1e6, QL);
