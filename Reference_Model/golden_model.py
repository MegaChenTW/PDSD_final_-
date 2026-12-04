"""Golden model for the Edge Detection Engine.

Owner : Member B
Spec  : docs/Edge_Detection_Design_Spec.md

Bit-exact Python reference used to check RTL simulation results.
Keep this file dependency-free (standard library only).
"""

WIDTH = 128
HEIGHT = 128

GRAY_R_WEIGHT = 77
GRAY_G_WEIGHT = 150
GRAY_B_WEIGHT = 29

SOBEL_THRESHOLD = 128


def rgb_to_gray(r: int, g: int, b: int) -> int:
    """8-bit gray value: (77R + 150G + 29B) >> 8, truncated."""
    raise NotImplementedError("Member B: implement per spec 4.3")


def mean9(w: list[int]) -> int:
    """Integer mean of the nine window pixels, remainder dropped."""
    raise NotImplementedError("Member B: implement per spec 4.5")


def median9(w: list[int]) -> int:
    """Fifth smallest of the nine window pixels."""
    raise NotImplementedError("Member B: implement per spec 4.6")


def sobel(w: list[int]) -> tuple[int, int]:
    """Return (edge_x, edge_y), each 0 or 255."""
    raise NotImplementedError("Member B: implement per spec 4.8")


def run_image(rgb_pixels: list[tuple[int, int, int]], mode: int) -> list[tuple[int, int]]:
    """Full 128x128 pipeline in raster order. mode: 0=mean, 1=median."""
    raise NotImplementedError("Member B: implement the full pipeline")


if __name__ == "__main__":
    print("golden_model skeleton: implement the functions above first")
