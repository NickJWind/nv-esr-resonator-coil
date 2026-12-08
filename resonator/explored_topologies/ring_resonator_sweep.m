%% Ring resonator: coupling-gap / radius sweep
% Sweeps the coupling gap and ring radius of a MATLAB resonatorRing and scores each
% design on f0 error, notch depth and loaded Q (target f0 = 2.87 GHz, Q >= 80).
% Author: Nicholas Wind
% Requires MATLAB with the RF PCB Toolbox (tested on R2024a).

% Ring resonator 
clear; clc; close all;

% System & stack
Z0 = 50; f0_target = 2.87e9;
er=3.55; h=0.508e-3; tand=0.0027; cu_th=70e-6;

% edit these
gap_list_mm = [0.05 0.06 0.08 0.10];     % mm
scaleR_list = [0.98 1.00 1.02 1.04];     % >1 lowers f0
scaleWr     = 1.10;

r = resonatorRing;
r.Height = h;
r.Substrate = dielectric("EpsilonR",er,"LossTangent",tand,"Thickness",h);
m = metal; if isprop(m,"Conductivity"), m.Conductivity = 5.8e7; end
         if isprop(m,"Thickness"),    m.Thickness    = cu_th;  end
r.Conductor = m;
r.GroundPlaneWidth = 60e-3;
r = design(r, f0_target, "Z0", Z0);

span = 0.40; 
f = linspace(f0_target*(1-span/2), f0_target*(1+span/2), 201);
fGHz = f/1e9;

fprintf('gap(mm)  scaleR   f0_sim(GHz)   S21@f0(dB)   Q_loaded   S11@f0(dB)\n');
fprintf('------   ------   -----------   ----------   --------   ----------\n');

best = struct('score',Inf);
for g = gap_list_mm
  for sr = scaleR_list
    rr = r;
    rr.CouplingGap      = g*1e-3;
    rr.RingRadiusOuter  = rr.RingRadiusOuter * sr;
    rr.RingWidth        = rr.RingWidth * scaleWr;

    S = sparameters(rr, f, Z0); Sm = S.Parameters;
    s11 = squeeze(Sm(1,1,:));  s21 = squeeze(Sm(2,1,:));
    S11dB = 20*log10(abs(s11)); S21dB = 20*log10(abs(s21));

    % notch of S21
    [notch_dB,k0] = min(S21dB);  f0_sim = f(k0);
    thr = notch_dB + 3;
    kL = find(S21dB(1:k0) >= thr, 1, 'last'); if isempty(kL), kL=1; end
    kR = k0-1 + find(S21dB(k0:end) >= thr, 1, 'first'); if isempty(kR), kR=numel(f); end
    QL = f0_sim / max(f(kR)-f(kL), eps);

    fprintf('%6.2f   %6.2f     %6.3f       %8.1f     %7.1f      %8.1f\n', ...
            g, sr, f0_sim/1e9, notch_dB, QL, S11dB(k0));

    score = abs(f0_sim - f0_target)/(0.01*f0_target) + ...
            max(-notch_dB-20,0)/3 + max(80-QL,0)/20;
    if score < best.score
        best = struct('gap',g,'scaleR',sr,'f0',f0_sim,'S21',notch_dB,'Q',QL,'S11',S11dB(k0),'score',score);
    end
  end
end

fprintf('\nBEST ~ gap=%.2f mm, scaleR=%.2f  |  f0=%.3f GHz, S21=%.1f dB, Q=%.1f, S11=%.1f dB\n', ...
        best.gap, best.scaleR, best.f0/1e9, best.S21, best.Q, best.S11);

rr = r; rr.CouplingGap = best.gap*1e-3; rr.RingRadiusOuter = rr.RingRadiusOuter*best.scaleR;
rr.RingWidth = rr.RingWidth*scaleWr;
S = sparameters(rr, f, Z0); Sm = S.Parameters;
S11dB = 20*log10(abs(squeeze(Sm(1,1,:))));
S21dB = 20*log10(abs(squeeze(Sm(2,1,:))));
figure('Name','Best case (coarse)'); hold on; grid on;
plot(fGHz,S11dB,'LineWidth',1.6,'DisplayName','S11 dB');
plot(fGHz,S21dB,'LineWidth',1.6,'DisplayName','S21 dB');
[~,k0]=min(S21dB); xline(f(k0)/1e9,'k--','f_0(sim)'); legend('Location','best');
xlabel('Frequency (GHz)'); ylabel('Magnitude (dB)'); title('S11 & S21 (coarse)');
