# NV-Centre ESR: 2.87 GHz PCB Resonator and Bias-Coil Design

Design work for a room-temperature electron spin resonance (ESR) setup on nitrogen-vacancy (NV) centres in diamond. My part covered:

- a **2-port microwave PCB resonator** that drives the NV ground-state transition at 2.87 GHz, designed and simulated full-wave in MATLAB's RF PCB Toolbox
- a **coil pair** that applies a 2 mT static bias field with a 1 kHz modulation for lock-in detection, designed analytically, wound and tested

This was a three-person project for *ELEC4123 Electrical Design Proficiency* (Quantum System Design elective) at UNSW Sydney, 2025.

![System block diagram](figures/block_diagram.png)

*System block diagram by a teammate. A Pluto SDR drives the resonator at 2.87 GHz while the coils sweep the NV resonance back and forth at 1 kHz. The reflected or transmitted microwave signal is mixed down and recovered by the lock-in amplifier.*

## How the measurement works

The NV centre's ground state has a spin triplet whose |m<sub>s</sub> = 0⟩ ↔ |m<sub>s</sub> = ±1⟩ transition sits at 2.87 GHz. A static field B<sub>0</sub> shifts this by about γ<sub>NV</sub>·B<sub>0</sub> ≈ 28 GHz/T × 2 mT = 56 MHz. Modulating the field by B<sub>1</sub> = 0.1 mT at 1 kHz moves the resonance by approximately ±2.8 MHz, which turns the tiny ESR absorption into a 1 kHz amplitude modulation on the microwave signal. A lock-in amplifier can then pull that modulation out of a much larger background.

## 1. Two-port PCB resonator

**Substrate.** Rogers 4003C: ε<sub>r</sub> = 3.55, tan δ = 0.0027, h = 0.508 mm, 2 oz copper.

**Method:**
1. I set the 50 Ω feed widths and starting resonator lengths using the Hammerstad–Jensen microstrip equations, with ℓ ≈ λ<sub>g</sub>/2.
2. I built a parametric full-wave model of each candidate topology.
3. I tuned the geometry in repeated design cycles. Resonator length sets f<sub>0</sub>, and the coupling gaps trade off match, insertion loss and Q.

**Topologies explored**, each a script in [`resonator/explored_topologies/`](resonator/explored_topologies):

| Script | Topology |
|---|---|
| `ring_resonator_sweep.m` | Ring resonator, with an automated sweep over coupling gap and radius scored against the targets |
| `stub_notch.m` | λ<sub>g</sub>/4 open-stub notch on a 50 Ω through-line, including the open-end length correction |
| `cpw_halfwave_2port.m` | λ/2 coplanar-waveguide resonator with series-gap coupling and automatic length rescaling onto f<sub>0</sub> |
| `coupled_line_bpf.m` | 2-pole parallel-coupled microstrip band-pass |

**Final design.** [`resonator/hairpin_resonator.m`](resonator/hairpin_resonator.m) is a tapped 3-section hairpin, generated from the analytical hairpin equations. The resonator spacing was then widened to weaken the coupling.

| Hairpin geometry | Simulated S-parameters |
|---|---|
| ![Hairpin geometry](figures/hairpin_geometry.png) | ![S-parameters](figures/hairpin_sparams.png) |

| Parameter | Requirement | Simulated |
|---|---|---|
| Resonant frequency | 2.87 GHz | **2.861 GHz** (−0.3 %) |
| Port impedance | 50 Ω | 50 Ω |
| Return loss, \|S<sub>11</sub>\| at f<sub>0</sub> | ≤ −20 dB | **−28.7 dB** |
| Insertion loss, \|S<sub>21</sub>\| at f<sub>0</sub> | — | ≈ −1.5 dB |
| Loaded Q, from the S<sub>21</sub> −3 dB bandwidth | > 80 | **≈ 20** (bandwidth ≈ 130 MHz) |

The resonator meets the frequency and matching targets but falls short on Q. A 3-section hairpin is really a band-pass filter, so its −3 dB passband is wide. The script now prints the loaded Q directly from the S<sub>21</sub> bandwidth.

To raise Q, I'd move to a single, more weakly coupled resonator. Either a single hairpin or the λ/2 CPW design with larger series gaps would work, and the ring and CPW scripts already include automatic sweeps for this.

## 2. Bias and modulation coils

[`coils/coil_design.py`](coils/coil_design.py) reproduces every number below and plots the axial field.

**Geometry.** Two identical coaxial coils wired in series:
- radius R = 13.5 mm (27 mm 3D-printed bobbins)
- separation s = 28 mm, set by the resonator PCB width
- N = 132 turns each of 18 AWG wire

**Field model.** From Biot–Savart for a circular loop, the field at the mid-plane is

$$
B(0) = \frac{\mu_0 N I R^2}{\left(R^2 + (s/2)^2\right)^{3/2}}
$$

| Quantity | Value |
|---|---|
| Coil constant k | 4.11 mT/A |
| Ampere-turns for B<sub>0</sub> = 2 mT | 64 A·turns |
| DC drive current | 0.49 A (0.23 V and 0.11 W across the measured 0.47 Ω) |
| Modulation current for B<sub>1</sub> = 0.1 mT | 24 mA (5 % of DC) at 1 kHz |
| Zeeman shift at B<sub>0</sub> | 56 MHz |
| Field within 1 / 2 / 5 % of the centre value | ±1.26 / ±1.78 / ±2.83 mm |

![Axial field profile](figures/coil_axial_field.png)

**Coil spacing.** Because s/R ≈ 2.1 (an ideal Helmholtz pair has s = R), the field has a shallow minimum at the centre rather than a flat top. Within ±1.3 mm it stays within 1 % of the centre value, which comfortably covers the ~1 mm³ diamond sample.

**Build and test.**
- I wound both coils and drove them through a low-side MOSFET current driver designed by my teammate. The driver adds the lock-in reference to a DC offset, so the modulation stays phase-locked to the detector.
- I measured the field at the coil centre with a smartphone magnetometer (Physics Toolbox Sensor Suite). [`coils/plot_magnetometer.py`](coils/plot_magnetometer.py) plots the raw log.
- At the design current the reading is 1.9–2.0 mT. This is at the edge of the phone sensor's range: B<sub>z</sub> flips between +1966 and −1966 µT, a sign the sensor has overflowed. So the result confirms the field reaches about 2 mT but can't resolve it more finely or show the modulation. A Hall probe would be the right next measurement, giving a more accurate result.

![Magnetometer log](figures/coil_field_measurement.png)

## Repository layout

```
resonator/
  hairpin_resonator.m               Final 2-port design (MATLAB, RF PCB Toolbox)
  explored_topologies/              Ring, stub-notch, CPW and coupled-line designs
coils/
  coil_design.py                    Field model, drive currents, uniformity, plot
  plot_magnetometer.py              Plot of the measured field
  data/magnetometer_coil_centre.csv Raw magnetometer log (uT)
figures/
```

