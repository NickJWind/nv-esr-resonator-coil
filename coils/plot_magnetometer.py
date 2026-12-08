"""Plot the smartphone magnetometer log taken at the centre of the coil pair.

The log was recorded with the Physics Toolbox Sensor Suite app, which reports the
field in microtesla (uT). With the coils at the design current (~0.49 A), the
reading sits at about 1.9-2.0 mT. That is at the edge of the phone sensor's
range: Bz flips between about +1966 uT and -1966 uT, a sign of sensor overflow.
So this measurement confirms the field reaches about 2 mT, but cannot resolve it
more precisely or show the 0.1 mT modulation.

Saves figures/coil_field_measurement.png.

Author: Nicholas Wind
"""

from pathlib import Path

import matplotlib.pyplot as plt
import numpy as np

HERE = Path(__file__).resolve().parent
data = np.genfromtxt(HERE / "data" / "magnetometer_coil_centre.csv", delimiter=",", names=True)

t = data["time"] - data["time"][0]
fig, axes = plt.subplots(2, 1, figsize=(8, 5), sharex=True)

axes[0].plot(t, data["Bz"], lw=1)
axes[0].axhline(1966, color="r", ls=":", lw=1)
axes[0].axhline(-1966, color="r", ls=":", lw=1, label="sensor limit (~ +/-1966 uT)")
axes[0].set_ylabel(r"$B_z$ ($\mu$T)")
axes[0].set_title("Axial component: sign flips at full scale indicate sensor overflow")
axes[0].legend(loc="lower right")

axes[1].plot(t, data["BT"], lw=1)
axes[1].axhline(2000, color="k", ls="--", lw=1, label="2 mT design target")
axes[1].set_ylabel(r"$|B|$ ($\mu$T)")
axes[1].set_xlabel("Time (s)")
axes[1].set_title("Total field magnitude")
axes[1].legend(loc="lower right")

for ax in axes:
    ax.grid(alpha=0.3)
fig.tight_layout()

out = HERE.parent / "figures" / "coil_field_measurement.png"
fig.savefig(out, dpi=200)
print(f"Saved {out}")
