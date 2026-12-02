#!/usr/bin/env python3
"""Generate a 128-byte EDID 1.4 for a virtual DisplayPort monitor (CVT reduced blanking, 60 Hz).

Usage: python3 make_edid.py OUT.bin [WIDTH HEIGHT]     (default 3840 2160)
"""
import math
import sys

REFRESH = 60
RB_MIN_VBLANK_US = 460.0
H_BLANK, H_FP, H_SYNC = 160, 48, 32  # CVT-RB v1 fixed horizontal blanking
V_FP, V_SYNC, V_BP_MIN = 3, 5, 6


def cvt_rb(w, h):
    h_period_est = (1e6 / REFRESH - RB_MIN_VBLANK_US) / h
    v_blank = max(math.floor(RB_MIN_VBLANK_US / h_period_est) + 1, V_FP + V_SYNC + V_BP_MIN)
    total = (w + H_BLANK) * (h + v_blank)
    clk_khz = int(REFRESH * total / 1000 // 250 * 250)  # 0.25 MHz steps
    return clk_khz, v_blank


def dtd(clk_khz, ha, hb, hfp, hsw, va, vb, vfp, vsw, hmm, vmm):
    c = clk_khz // 10
    return bytes([
        c & 0xFF, c >> 8, ha & 0xFF, hb & 0xFF, ((ha >> 8) << 4) | (hb >> 8),
        va & 0xFF, vb & 0xFF, ((va >> 8) << 4) | (vb >> 8), hfp & 0xFF, hsw & 0xFF,
        ((vfp & 0xF) << 4) | (vsw & 0xF),
        ((hfp >> 8) << 6) | ((hsw >> 8) << 4) | ((vfp >> 4) << 2) | (vsw >> 4),
        hmm & 0xFF, vmm & 0xFF, ((hmm >> 8) << 4) | (vmm >> 8), 0, 0, 0x1A,
    ])


def text(tag, s):
    return bytes([0, 0, 0, tag, 0]) + (s.encode()[:13] + b"\n").ljust(13, b" ")[:13]


def build(w, h):
    clk_khz, v_blank = cvt_rb(w, h)
    h_khz = clk_khz / (w + H_BLANK)
    hmm, vmm = 620, round(620 * h / w)  # ~28" panel
    e = bytearray(b"\x00\xff\xff\xff\xff\xff\xff\x00")
    e += bytes([0x59, 0xA4])                         # manufacturer "VMD"
    e += bytes([0x01, 0x00, 1, 0, 0, 0, 1, 34])      # product, serial, week, year 2024
    e += bytes([1, 4])                               # EDID 1.4
    e += bytes([0xA5, hmm // 10, vmm // 10, 0x78, 0x3A])  # digital 8bpc DP, size, gamma 2.2
    e += bytes([0xEE, 0x91, 0xA3, 0x54, 0x4C, 0x99, 0x26, 0x0F, 0x50, 0x54])  # sRGB
    e += bytes([0, 0, 0])                            # no established timings
    e += b"\x01\x01" * 8                             # no standard timings
    e += dtd(clk_khz, w, H_BLANK, H_FP, H_SYNC, h, v_blank, V_FP, V_SYNC, hmm, vmm)
    e += bytes([0, 0, 0, 0xFD, 0, 24, 75, 30, min(255, math.ceil(h_khz) + 10),
                min(255, clk_khz // 10000 + 2), 1, 10, 32, 32, 32, 32, 32, 32])  # range limits
    e += text(0xFC, "Virtual %dp" % h)
    e += text(0xFF, "VMD0001")
    e += bytes([0])                                  # no extension blocks
    e.append((-sum(e)) & 0xFF)
    assert len(e) == 128 and sum(e) % 256 == 0
    return bytes(e), clk_khz


if __name__ == "__main__":
    if len(sys.argv) not in (2, 4):
        sys.exit(__doc__)
    w, h = (int(sys.argv[2]), int(sys.argv[3])) if len(sys.argv) == 4 else (3840, 2160)
    data, clk = build(w, h)
    open(sys.argv[1], "wb").write(data)
    print("wrote %s: %dx%d@%dHz, pixel clock %.2f MHz" % (sys.argv[1], w, h, REFRESH, clk / 1000))
