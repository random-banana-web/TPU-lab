"""
Day 1: analytical roofline model of a TPU-style systolic array.

Unit convention (matches the TPU paper, Jouppi et al. ISCA 2017):
  - Compute is counted in MACs/s. Reported performance in TOPS = 2 * MACs/s,
    because one MAC is a multiply plus an add.
  - Operational intensity is MACs per byte of weights read from DRAM.
    (For an FC layer at batch B with 8-bit weights this is just B.)
    This is why the paper's ridge point is ~1350, not ~2700.
"""
from dataclasses import dataclass
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np


@dataclass
class Hardware:
    name: str
    array_dim: int          # N for an N x N systolic array
    clock_hz: float
    bandwidth_Bps: float    # weight-memory bandwidth, bytes/s

    @property
    def peak_macs(self) -> float:
        return self.array_dim ** 2 * self.clock_hz

    @property
    def peak_tops(self) -> float:
        return 2 * self.peak_macs / 1e12

    @property
    def ridge(self) -> float:
        """MACs per weight byte where the roofline turns flat."""
        return self.peak_macs / self.bandwidth_Bps

    def attainable_tops(self, intensity):
        """Roofline: min(peak compute, bandwidth * intensity), in TOPS."""
        macs = np.minimum(self.peak_macs, self.bandwidth_Bps * np.asarray(intensity))
        return 2 * macs / 1e12

    def bound(self, intensity) -> str:
        return "memory" if intensity < self.ridge else "compute"


TPU_V1 = Hardware("TPU v1 (DDR3)", 256, 700e6, 34e9)
TPU_GDDR5 = Hardware("TPU' (GDDR5)", 256, 700e6, 180e9)  # K80-class memory

# Table 1 and Table 3 of the paper: (ops per weight byte, measured TOPS)
APPS = {
    "MLP0": (200, 12.3),
    "MLP1": (168, 9.7),
    "LSTM0": (64, 3.7),
    "LSTM1": (96, 2.8),
    "CNN0": (2888, 86.0),
    "CNN1": (1750, 14.1),
}


def report(hw: Hardware):
    print(f"\n{hw.name}: peak {hw.peak_tops:.1f} TOPS, "
          f"{hw.bandwidth_Bps/1e9:.0f} GB/s, ridge {hw.ridge:.0f} MACs/byte")
    print(f"  {'app':6} {'intensity':>9} {'roofline':>9} {'measured':>9} {'of roof':>8}  bound")
    for name, (oi, measured) in APPS.items():
        roof = float(hw.attainable_tops(oi))
        print(f"  {name:6} {oi:9d} {roof:9.1f} {measured:9.1f} "
              f"{100*measured/roof:7.0f}%  {hw.bound(oi)}")


def plot(hws, path="roofline.png"):
    x = np.logspace(0, 4, 400)
    fig, ax = plt.subplots(figsize=(7.5, 5.2))
    styles = ["-", "--"]
    for hw, ls in zip(hws, styles):
        ax.plot(x, hw.attainable_tops(x), ls, lw=2,
                label=f"{hw.name}  (ridge {hw.ridge:.0f})")
    for name, (oi, measured) in APPS.items():
        ax.plot(oi, measured, "o", color="k", ms=5)
        ax.annotate(name, (oi, measured), textcoords="offset points",
                    xytext=(5, -11), fontsize=8)
    ax.set_xscale("log")
    ax.set_yscale("log")
    ax.set_xlabel("Operational intensity (MACs per weight byte)")
    ax.set_ylabel("Performance (TOPS)")
    ax.set_title("Roofline of a TPU v1-style systolic array (dots = measured, from paper)")
    ax.grid(True, which="both", alpha=0.25)
    ax.legend(loc="lower right")
    fig.tight_layout()
    fig.savefig(path, dpi=160)


if __name__ == "__main__":
    # Sanity check: peak must come out of 2 * N^2 * f
    print(f"2*256^2*700MHz = {2*256**2*700e6/1e12:.1f} TOPS (paper: 92)")
    for hw in (TPU_V1, TPU_GDDR5):
        report(hw)
    plot([TPU_V1, TPU_GDDR5])
    print("\nwrote roofline.png")
