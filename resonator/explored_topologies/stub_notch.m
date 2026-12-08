%% Quarter-wave open-stub notch, 2-port
% 50 ohm through-line with a shunt lambda_g/4 open stub. Line widths from the
% Hammerstad-Jensen equations, with an open-end length correction.
% Author: Nicholas Wind
% Requires MATLAB with the RF PCB Toolbox (tested on R2024a).

% 2-port notch: 50Ω through + shunt open stub (lamdba*g/4)
clear; clc; close all;

% targets
f0      = 2.87e9;          % target notch (Hz)
Zref    = 50;              % system impedance (Ω)
er      = 3.55;            % RO4003C
h       = 0.508e-3;        % substrate thickness (m)
tanD    = 0.0027;          % dielectric loss tangent
Zs_stub = 30;              % <-- Q knob: lower Zs => wider/deeper notch (lower Q)

% Line & feeds
Lline        = 30e-3;      % horizontal through-line copper length (x)
via_d        = 0.5e-3;     % feed via diameter
feed_margin  = 1.5e-3;     % distance from line ends to port vias

clr          = 2e-3;       % 5 mm margin

cu_th        = 70e-6;      % 2 oz

% dimensions
c0 = 299792458;
W50 = width_from_Z0(Zref,   h, er);  ee50 = eeff_from_W(W50,h,er);
Ws  = width_from_Z0(Zs_stub,h, er);  ees  = eeff_from_W(Ws,  h,er);
dle = open_end_extension(Ws, h, ees);



beta0s  = 2*pi*f0/(c0*sqrt(ees));
l_stub  = (pi/2)/beta0s - dle; 
l_stub = l_stub * (2.94/2.87); % physical stub length (m)

tee_overlap = max(W50,Ws)/4 + 0.15e-3;

halfX_need = max(Lline/2, (Ws/2 + tee_overlap)) + clr;
halfY_need = max(l_stub,  W50/2)                + clr;

boardW = 2*halfX_need;     % x size
boardL = 2*halfY_need;     % y size

% Through 50Ω line centered at y=0 along x
feedRect = antenna.Rectangle('Center',[0 0], 'Length', Lline, 'Width', W50);

% Vertical open stub
stubRect = antenna.Rectangle('Center',[0 l_stub/2], 'Length', Ws + 2*tee_overlap, 'Width', l_stub);

% Union for top copper
topCopper = feedRect + stubRect;

% STACK
die  = dielectric('Name','RO4003C', 'EpsilonR',er,'LossTangent',tanD,'Thickness',h);
gnd  = antenna.Rectangle('Center',[0 0],'Length',boardW,'Width',boardL);
met  = metal; if isprop(met,'Conductivity'), met.Conductivity=5.8e7; end
            if isprop(met,'Thickness'),    met.Thickness   = cu_th;  end

pcb = pcbStack;
pcb.BoardShape     = antenna.Rectangle('Center',[0 0],'Length',boardW,'Width',boardL);
pcb.BoardThickness = h;                     
pcb.Layers         = {topCopper, die, gnd};
pcb.Conductor      = met;

x_left  = -Lline/2 + feed_margin;
x_right = +Lline/2 - feed_margin;
y0      = 0;
pcb.FeedLocations = [x_left y0 1 3; x_right y0 1 3];   % [x y top_layer gnd_layer]
pcb.FeedDiameter  = via_d;

fprintf('Board size: %.1f x %.1f mm   |  Stub length: %.2f mm  |  W50: %.3f mm  |  Ws: %.3f mm\n', ...
        boardW*1e3, boardL*1e3, l_stub*1e3, W50*1e3, Ws*1e3);
figure('Name','RF PCB Geometry'); show(pcb);
title('50Ω through + λ_g/4 shunt open stub on RO4003C (0.508 mm)');

span = 0.40; 
f    = linspace(f0*(1-span/2), f0*(1+span/2), 301);
S    = sparameters(pcb, f, Zref);
Sm   = S.Parameters;

S11dB = 20*log10(abs(squeeze(Sm(1,1,:))));
S21dB = 20*log10(abs(squeeze(Sm(2,1,:))));

% Notch & Q from S21
[~,k0] = min(abs(squeeze(Sm(2,1,:))));
f0_sim = f(k0);
thr    = S21dB(k0) + 3;
kL     = find(S21dB(1:k0) >= thr, 1, 'last'); if isempty(kL), kL=1; end
kR     = k0-1 + find(S21dB(k0:end) >= thr, 1, 'first'); if isempty(kR), kR=numel(f); end
BW     = f(kR) - f(kL);  
QL     = f0_sim / max(BW, eps);

figure('Name','S11 & S21 (EM)'); hold on; grid on;
plot(f/1e9, S11dB, 'LineWidth',1.6, 'DisplayName','S11 dB');
plot(f/1e9, S21dB, 'LineWidth',1.6, 'DisplayName','S21 dB');
xline(f0_sim/1e9,'k--','f_0 (sim)');
xlabel('Frequency (GHz)'); ylabel('Magnitude (dB)');
title('2-Port Notch: S_{11} & S_{21} (EM)'); legend('Location','best');

fprintf('\n=== 2-port notch: EM build (R2024a) ===\n');
fprintf('50Ω width W50     : %.3f mm   (ε_eff_feed = %.3f)\n', W50*1e3, ee50);
fprintf('Stub width Ws     : %.3f mm   (Zs ≈ %.0f Ω, ε_eff_stub = %.3f)\n', Ws*1e3, Zs_stub, ees);
fprintf('Open-end Δl       : %.2f mm\n', dle*1e3);
fprintf('Stub length (phys): %.2f mm   (l+Δl ≈ %.2f mm)\n', l_stub*1e3, (l_stub+dle)*1e3);
fprintf('Board             : %.1f × %.1f mm (auto-sized, +%.0f mm margin each side)\n', boardW*1e3, boardL*1e3, clr*1e3);
fprintf('Sim f0 (notch)    : %.3f GHz  [target %.3f]\n', f0_sim/1e9, f0/1e9);
fprintf('S21(f0)           : %.1f dB\n', S21dB(k0));
fprintf('Loaded Q (−3 dB)  : %.1f\n', QL);


function ee = eeff_from_W(W,h,er)
    u=W/h; ee=(er+1)/2 + (er-1)/2*(1/sqrt(1+12/u) + 0.04*(1-u).^2*(u<=1)); % 0.04 term only applies for W/h <= 1
end
function W = width_from_Z0(Z0,h,er) % Hammerstad inverse
    A = Z0/60*sqrt((er+1)/2) + (er-1)/(er+1)*(0.23+0.11/er);
    B = (377*pi)/(2*Z0*sqrt(er));
    if A<=1, W_h=(8*exp(A))/(exp(2*A)-2);
    else,    W_h=(2/pi)*(B-1 - log(2*B-1) + (er-1)/(2*er)*(log(B-1)+0.39-0.61/er));
    end
    W = W_h*h;
end
function dL = open_end_extension(W,h,ee)
    u=W/h; dL = h*0.412*((ee+0.3)*(u+0.264))/((ee-0.258)*(u+0.8));
end

