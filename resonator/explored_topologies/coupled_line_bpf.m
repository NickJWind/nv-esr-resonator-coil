%% 2-pole parallel-coupled microstrip band-pass resonator
% Two edge-coupled lambda_g/2 resonators with tapped 50 ohm feeds.
% Author: Nicholas Wind
% Requires MATLAB with the RF PCB Toolbox (tested on R2024a).

% 2-pole parallel-coupled microstrip BPF
clear; clc; close all;

% stack
f0    = 2.87e9;          % center frequency
Z0    = 50;              % system impedance
er    = 3.55;            % RO4003C
h     = 0.508e-3;        % substrate thickness
tand  = 0.0027;          % loss tangent
cu_th = 70e-6;           % 2 oz Cu

% tune 
s_gap    = 1.1e-3;      % edge-coupling gap between resonators (bigger gap = weaker coupling, higher Q)
tap_off  = 6.0e-3;
Lfeed    = 22e-3;
clr      = 3e-3;
via_d    = 0.5e-3;
Wfeed    = [];


c0 = 299792458;
width_from_Z0 = @(Z0,h,er) ( ...
    (Z0/60*sqrt((er+1)/2) + (er-1)/(er+1)*(0.23+0.11/er))<=1 ...
    ).*( h*(8*exp(Z0/60*sqrt((er+1)/2) + (er-1)/(er+1)*(0.23+0.11/er))) ./ ...
          (exp(2*(Z0/60*sqrt((er+1)/2) + (er-1)/(er+1)*(0.23+0.11/er))) - 2) )  ...
  + ( ...
    (Z0/60*sqrt((er+1)/2) + (er-1)/(er+1)*(0.23+0.11/er))>1 ...
    ).*( h*(2/pi)*((377*pi)/(2*Z0*sqrt(er)) - 1 - log(2*(377*pi)/(2*Z0*sqrt(er))-1) ...
       + (er-1)/(2*er)*(log((377*pi)/(2*Z0*sqrt(er))-1)+0.39-0.61/er)) );

eeff = @(W,h,er) (er+1)/2 + (er-1)/2*(1/sqrt(1+12*h./W) + 0.04*(1-W./h).^2.*(W./h<=1)); % 0.04 term only for W/h <= 1

if isempty(Wfeed), Wfeed = width_from_Z0(Z0,h,er); end
ee = eeff(Wfeed,h,er);
lambda_g = c0/(f0*sqrt(ee));

Lres = 0.5*lambda_g;

Wres = Wfeed;

yR1 = +(Wres/2 + s_gap/2);
yR2 = -(Wres/2 + s_gap/2);

x0   = 0;
xend = x0 + Lres;

R1 = antenna.Rectangle('Center',[(x0+xend)/2, yR1], 'Length', Lres, 'Width', Wres);
R2 = antenna.Rectangle('Center',[(x0+xend)/2, yR2], 'Length', Lres, 'Width', Wres);

feedL = antenna.Rectangle('Center',[x0 - Lfeed/2, 0],     'Length', Lfeed, 'Width', Wfeed);
feedR = antenna.Rectangle('Center',[xend + Lfeed/2, 0],   'Length', Lfeed, 'Width', Wfeed);

tapW = Wfeed;    tapLen = abs(yR1) - Wfeed/2;
tapLx = 2.0e-3; 

tapL1 = antenna.Rectangle('Center',[x0+tap_off,  +tapLen/2], 'Length', tapLx, 'Width', +tapLen);
tapL2 = antenna.Rectangle('Center',[x0+tap_off,  -tapLen/2], 'Length', tapLx, 'Width', +tapLen);
tapR1 = antenna.Rectangle('Center',[xend-tap_off, +tapLen/2], 'Length', tapLx, 'Width', +tapLen);
tapR2 = antenna.Rectangle('Center',[xend-tap_off, -tapLen/2], 'Length', tapLx, 'Width', +tapLen);

% all copper
topCu = R1 + R2 + feedL + feedR + tapL1 + tapL2 + tapR1 + tapR2;

minX = -Lfeed - clr;   maxX = xend + Lfeed + clr;
minY = - (abs(yR1) + Wres/2 + clr);  maxY = + (abs(yR1) + Wres/2 + clr);
boardW = maxX - minX;   boardL = maxY - minY;
boardShape = antenna.Rectangle('Center',[(minX+maxX)/2, (minY+maxY)/2], ...
                               'Length',boardW,'Width',boardL);
die = dielectric('Name','RO4003C','EpsilonR',er,'LossTangent',tand,'Thickness',h);
gnd = antenna.Rectangle('Center',boardShape.Center,'Length',boardW,'Width',boardL);
met = metal; if isprop(met,'Conductivity'), met.Conductivity=5.8e7; end
        if isprop(met,'Thickness'),    met.Thickness   = cu_th;  end

pcb = pcbStack;
pcb.BoardShape     = boardShape;
pcb.BoardThickness = h;
pcb.Layers         = {topCu, die, gnd};
pcb.Conductor      = met;


pcb.FeedLocations  = [feedL.Center(1)-feedL.Length/2+1.5e-3, 0, 1, 3;   ... % left edge
                      feedR.Center(1)+feedR.Length/2-1.5e-3, 0, 1, 3];      % right edge
pcb.FeedDiameter   = via_d;

figure('Name','Geometry'); show(pcb);
title('2-pole parallel-coupled microstrip BPF on RO4003C (0.508 mm)');


f = linspace(0.8*f0, 1.2*f0, 101);
S = sparameters(pcb,f,Z0);
S11 = squeeze(S.Parameters(1,1,:));
S21 = squeeze(S.Parameters(2,1,:));
S11dB = 20*log10(abs(S11));  S21dB = 20*log10(abs(S21));

[~,kpk] = max(abs(S21));  fpk = f(kpk);
thr = S21dB(kpk) - 3;            
kL = find(S21dB(1:kpk) <= thr, 1, 'last'); if isempty(kL), kL=1; end
kR = kpk-1 + find(S21dB(kpk:end) <= thr, 1, 'first'); if isempty(kR), kR=numel(f); end
BW = f(kR) - f(kL);  QL = fpk / max(BW,eps);

figure('Name','S11 & S21'); hold on; grid on;
plot(f/1e9, S21dB, 'LineWidth',1.6, 'DisplayName','S_{21} dB');
plot(f/1e9, S11dB, 'LineWidth',1.6, 'DisplayName','S_{11} dB');
xline(fpk/1e9,'k--','f_0 (sim)');
xlabel('Frequency (GHz)'); ylabel('Magnitude (dB)');
title('Parallel-Coupled BPF (2-pole): S_{21} peak, S_{11} dip'); legend('Location','best');

fprintf('\n=== 2-pole coupled-line BPF summary ===\n');
fprintf('W50 (feed/res)  : %.3f mm   ε_eff≈%.3f   λg/2≈%.2f mm\n', 1e3*Wfeed, ee, 1e3*Lres);
fprintf('Coupling gap s  : %.3f mm   (↓s => stronger coupling, lower IL, lower Q)\n', 1e3*s_gap);
fprintf('Tap offset      : %.3f mm   (sets external Q / match)\n', 1e3*tap_off);
fprintf('f0 (sim peak)   : %.3f GHz  [target %.3f]\n', fpk/1e9, f0/1e9);
fprintf('S21(f0)         : %.1f dB   (aim near 0 dB)\n', 20*log10(abs(S21(kpk))));
fprintf('S11(f0)         : %.1f dB   (aim < −20 dB)\n', 20*log10(abs(S11(kpk))));
fprintf('Loaded Q (3 dB) : %.1f\n', QL);
