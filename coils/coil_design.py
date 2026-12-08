"""Coil-pair design for NV-centre ESR field bias and lock-in modulation.

Two identical coaxial coils (radius R, N turns each, separation s) carry the
same current in series. This script reproduces the design numbers:

  * coil constant k = B(0)/I and the current needed for B0 = 2 mT
  * modulation current for a 0.1 mT modulation depth
  * Zeeman shift of the NV |0> <-> |+-1> transition
  * the usable volume where the field stays within 1 %, 2 % and 5 % of the centre value

and saves figures/coil_axial_field.png.

Author: Nicholas Wind
"""

from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np

MU0 = 4e-7 * np.pi
GAMMA_NV = 28e9  # NV gyromagnetic ratio, Hz/T (approx. 28 GHz/T)

# Design parameters
R = 13.5e-3      # coil radius (m), 27 mm diameter bobbins
s = 28e-3        # coil separation (m), set by resonator PCB width + bobbin wall
N = 132          # turns per coil, 18 AWG
B0 = 2e-3        # target static field (T)
B1 = 0.1e-3      # target modulation depth (T)
F_MOD = 1e3      # modulation frequency (Hz)
R_COIL = 0.47    # measured DC resistance of the series pair (ohm)


def b_axial(z, current=1.0):
    """On-axis field of the coil pair at distance z from the mid-plane (Biot-Savart)."""
    def single(zz):
        return MU0 * N * current * R**2 / (2 * (R**2 + zz**2) ** 1.5)

    return single(z - s / 2) + single(z + s / 2)


def uniform_half_width(tolerance):
    """Distance from centre at which |B(z)/B(0) - 1| first exceeds `tolerance`."""
    z = np.linspace(0, s / 2, 200_001)
    deviation = np.abs(b_axial(z) / b_axial(0) - 1)
    return z[np.argmax(deviation > tolerance)]


if __name__ == "__main__":
    k = b_axial(0)                 # T/A
    i_dc = B0 / k
    i_ac = B1 / k

    print(f"Coil constant k          : {k*1e3:.3f} mT/A")
    print(f"Ampere-turns for {B0*1e3:.0f} mT     : {i_dc*N:.1f} A-turns")
    print(f"DC current (N = {N})     : {i_dc:.3f} A")
    print(f"AC current for {B1*1e3:.1f} mT    : {i_ac*1e3:.1f} mA  ({i_ac/i_dc:.1%} of DC)")
    print(f"Coil voltage / power     : {i_dc*R_COIL:.2f} V, {i_dc**2*R_COIL:.2f} W")
    print(f"Zeeman shift at B0       : {GAMMA_NV*B0/1e6:.0f} MHz")
    print(f"Modulation sweep at B1   : {GAMMA_NV*B1/1e6:.1f} MHz (f_mod = {F_MOD/1e3:.0f} kHz)")
    for tol in (0.01, 0.02, 0.05):
        print(f"Field within {tol:.0%} over   : +/- {uniform_half_width(tol)*1e3:.2f} mm")
    print(f"s/R = {s/R:.2f} (ideal Helmholtz is 1.00): field is a local minimum at the centre")

    # Axial field profile at the design current
    z = np.linspace(-s / 2, s / 2, 1001)
    fig, ax = plt.subplots(figsize=(7, 4))
    ax.plot(z * 1e3, b_axial(z, i_dc) * 1e3, lw=2, label=f"I = {i_dc:.2f} A")
    ax.axhline(B0 * 1e3, color="k", ls="--", lw=1, label="2 mT design target")
    w = uniform_half_width(0.01)
    ax.axvspan(-w * 1e3, w * 1e3, color="tab:green", alpha=0.15, label="within 1 %")
    for zc in (-s / 2, s / 2):
        ax.axvline(zc * 1e3, color="0.5", lw=1)
    ax.set_xlabel("Axial position z (mm)")
    ax.set_ylabel("B (mT)")
    ax.set_title("On-axis field of the coil pair (R = 13.5 mm, s = 28 mm, N = 132)")
    ax.grid(alpha=0.3)
    ax.legend()
    fig.tight_layout()

    out = Path(__file__).resolve().parent.parent / "figures" / "coil_axial_field.png"
    out.parent.mkdir(exist_ok=True)
    fig.savefig(out, dpi=200)
    print(f"Saved {out}")
