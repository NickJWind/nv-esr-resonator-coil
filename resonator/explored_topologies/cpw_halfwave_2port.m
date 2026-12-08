%% Half-wave CPW resonator, series-gap coupled, 2-port
% Builds the CPW geometry from parameters, runs one quick sweep to rescale the
% resonator length onto 2.87 GHz, then reports f0, S21, S11 and loaded Q.
% Author: Nicholas Wind
% Requires MATLAB with the RF PCB Toolbox (tested on R2024a).

% lamdba/2 CPW 2-port
clear; clc; close all;

% stack-
f0   = 2.87e9;
er   = 3.55;   h = 0.508e-3;
tanD = 0.0027; cu_th = 70e-6;
Zref = 50;
SHOW_GEOM = true;
DO_LOSSLESS_CHECK = false;

% edit here
Wc        = 1.20e-3;
G         = 0.45e-3;
Wrail     = 3.00e-3;
g_series  = 0.98e-3;        % bigger gap => bigger Q, lower s21 peak
tap_inset = 3.00e-3;
Lfeed     = 14e-3;
clr       = 3e-3;

via_d_feed = 0.15e-3;       port_inset = 8e-3;
pad_len    = 3.0e-3;        pad_w      = 2.6e-3;

Lres = 30.1e-3;              % mm

[pcb,~] = build_l2_cpw(Wc,G,Wrail,g_series,tap_inset,Lres,Lfeed, ...
                       er,h,tanD,cu_th,via_d_feed,port_inset,pad_len,pad_w,clr);

f_fast = linspace(0.9*f0,1.1*f0,61);
S_fast = sparameters(pcb,f_fast,Zref);
[f0_sim_fast,~] = center_and_Q(S_fast);
if isfinite(f0_sim_fast) && f0_sim_fast>0
    Lres = Lres * (f0_sim_fast / f0); 
end

[pcb,~] = build_l2_cpw(Wc,G,Wrail,g_series,tap_inset,Lres,Lfeed, ...
                       er,h,tanD,cu_th,via_d_feed,port_inset,pad_len,pad_w,clr);

if DO_LOSSLESS_CHECK
    erL = er; tanDL = 0; cu_thL = 0;
    [pcbL,~] = build_l2_cpw(Wc,G,Wrail,g_series,tap_inset,Lres,Lfeed, ...
                            erL,h,tanDL,cu_thL,via_d_feed,port_inset,pad_len,pad_w,clr);
end

if SHOW_GEOM, figure('Name','Geometry'); show(pcb); end

f = linspace(0.8*f0,1.2*f0,101);
S = sparameters(pcb,f,Zref);
S11 = squeeze(S.Parameters(1,1,:));
S21 = squeeze(S.Parameters(2,1,:));
S11dB = 20*log10(abs(S11));
S21dB = 20*log10(abs(S21));
[f0_sim, QL] = center_and_Q(S);
S21pk = interp1(f,S21dB,f0_sim);
S11at = interp1(f,S11dB,f0_sim);

if DO_LOSSLESS_CHECK
    SL = sparameters(pcbL,f,Zref);
    [f0L, QLlossless] = center_and_Q(SL);
end

figure('Name','S11/S21'); hold on; grid on;
plot(f/1e9,S21dB,'LineWidth',1.8,'DisplayName','S_{21} dB');
plot(f/1e9,S11dB,'LineWidth',1.8,'DisplayName','S_{11} dB');
xline(f0_sim/1e9,'k--','f_0 (sim)');
xlabel('Frequency (GHz)'); ylabel('Magnitude (dB)');
title('\lambda/2 CPW 2-port (series gaps)');
legend('Location','best');

fprintf('\n=== One-run result ===\n');
fprintf('f0 target / sim  : %.3f / %.3f GHz\n', f0/1e9, f0_sim/1e9);
fprintf('S21(f0)          : %.1f dB  (aim 0…−1 dB)\n', S21pk);
fprintf('S11(f0)          : %.1f dB  (aim ≤ −20 dB)\n', S11at);
fprintf('Loaded Q (−3 dB) : %.1f  (aim ≥ 80)\n', QL);
if DO_LOSSLESS_CHECK
    fprintf('Lossless Q_L (ext only) : %.1f (at %.3f GHz)\n', QLlossless, f0L/1e9);
end

function [pcb, D] = build_l2_cpw(Wc,G,Wrail,gap,tap_inset,Lres,Lfeed, ...
        er,h,tanD,cu_th,via_d_feed,port_inset,pad_len,pad_w,clr)

    Lx = 2*Lfeed + 2*tap_inset + gap + Lres; x0 = -Lx/2; x1 = +Lx/2;
    feed = antenna.Rectangle('Center',[0 0],'Length',Lx,'Width',Wc);
    rT   = antenna.Rectangle('Center',[0, +(G+Wrail/2)],'Length',Lx,'Width',Wrail);
    rB   = antenna.Rectangle('Center',[0, -(G+Wrail/2)],'Length',Lx,'Width',Wrail);

    xLgap = x0 + Lfeed + tap_inset + gap/2;
    xRgap = x1 - (Lfeed + tap_inset + gap/2);
    slotW = Wc + 2e-4; % ensure full slice
    slotL = antenna.Rectangle('Center',[xLgap 0],'Length',gap,'Width',slotW);
    slotR = antenna.Rectangle('Center',[xRgap 0],'Length',gap,'Width',slotW);

    tapL  = antenna.Rectangle('Center',[xLgap - gap/2 - tap_inset/2, 0],'Length',tap_inset,'Width',Wc);
    tapR  = antenna.Rectangle('Center',[xRgap + gap/2 + tap_inset/2, 0],'Length',tap_inset,'Width',Wc);

    reson = antenna.Rectangle('Center',[0 0],'Length',Lres,'Width',Wc);

    topCu = (feed - slotL - slotR) + tapL + tapR + rT + rB + reson;

    x_portL = x0 + port_inset; x_portR = x1 - port_inset;
    padL = antenna.Rectangle('Center',[x_portL 0],'Length',pad_len,'Width',pad_w);
    padR = antenna.Rectangle('Center',[x_portR 0],'Length',pad_len,'Width',pad_w);
    topCu = topCu + padL + padR;

    y_cu_max = max([G+Wrail, Wc/2, pad_w/2]);
    minX = x0 - clr; maxX = x1 + clr; minY = -y_cu_max - clr; maxY = y_cu_max + clr;
    board = antenna.Rectangle('Center',[(minX+maxX)/2,(minY+maxY)/2], ...
                              'Length',maxX-minX,'Width',maxY-minY);

    die = dielectric('Name','RO4003C','EpsilonR',er,'LossTangent',tanD,'Thickness',h);
    gnd = antenna.Rectangle('Center',board.Center,'Length',board.Length,'Width',board.Width);
    met = metal;
    if (tanD==0) && (cu_th==0)         % lossless sanity: PEC sheet
        if isprop(met,'Conductivity'), met.Conductivity = Inf; end
        if isprop(met,'Thickness'),    met.Thickness    = 0;   end
    else                                % real copper
        if isprop(met,'Conductivity'), met.Conductivity = 5.8e7; end
        if isprop(met,'Thickness'),    met.Thickness    = cu_th;  end
    end

    pcb = pcbStack;
    pcb.BoardShape     = board;
    pcb.BoardThickness = h;
    pcb.Layers         = {topCu, die, gnd};
    pcb.Conductor      = met;
    pcb.FeedLocations  = [x_portL,0,1,3; x_portR,0,1,3];
    pcb.FeedDiameter   = via_d_feed;
    D = struct('Lx',Lx,'gap',gap,'Lres',Lres);
end

function [f0, QL, ok] = center_and_Q(S, kind)
    if nargin < 2, kind = 'auto'; end
    f = S.Frequencies(:);
    S21 = abs(squeeze(S.Parameters(2,1,:)));
    S21dB = 20*log10(S21);

    if strcmp(kind,'auto')
        [pmax,kmax] = max(S21);  [pmin,kmin] = min(S21);
        if (pmax - median(S21)) >= (median(S21) - pmin)
            kind = 'peak';  k0 = kmax;  ref = pmax;
        else
            kind = 'notch'; k0 = kmin;  ref = pmin;
        end
    elseif strcmp(kind,'peak')
        [ref,k0] = max(S21);
    else
        [ref,k0] = min(S21);
    end
    f0 = f(k0);

    if strcmp(kind,'peak')
        T = ref/sqrt(2);              % -3 dB down from the peak
        cmp = @(x) x - T;            
    else
        T = ref*sqrt(2);              % +3 dB up from the notch
        cmp = @(x) x - T;
    end

    fL = NaN; 
    for i = k0:-1:2
        if cmp(S21(i-1)) * cmp(S21(i)) <= 0
            fL = interp1([S21(i-1) S21(i)], [f(i-1) f(i)], T);
            break;
        end
    end

    fR = NaN; 
    for i = k0:1:numel(f)-1
        if cmp(S21(i)) * cmp(S21(i+1)) <= 0
            fR = interp1([S21(i) S21(i+1)], [f(i) f(i+1)], T);
            break;
        end
    end

    ok = isfinite(fL) && isfinite(fR) && fR>fL;
    if ok
        BW = fR - fL;
        QL = f0 / BW;
    else
        QL = NaN; 
    end
end

