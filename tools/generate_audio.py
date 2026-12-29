"""Deterministic original PCM audio suite for Kiosk on the Nile.

Pure Python stdlib DSP (2nd-order RBJ biquad filters, Karplus-Strong plucked
strings, multi-harmonic modal resonators, filtered organic noise envelopes).
No network calls or third-party recordings. Outputs compact 22050 Hz 16-bit
mono WAVs under assets/audio/ (< 2.0 MB total).
"""
from pathlib import Path
import math
import random
import struct
import wave

ROOT = Path(__file__).resolve().parent.parent / "assets/audio"
ROOT.mkdir(parents=True, exist_ok=True)
RATE = 22050
TAU = 2.0 * math.pi


class Biquad:
    """2nd-order RBJ biquad filter (lowpass, highpass, bandpass)."""

    __slots__ = ("b0", "b1", "b2", "a1", "a2", "x1", "x2", "y1", "y2")

    def __init__(self, kind: str, freq: float, q: float = 0.707) -> None:
        self.x1 = self.x2 = self.y1 = self.y2 = 0.0
        self.set_params(kind, freq, q)

    def set_params(self, kind: str, freq: float, q: float = 0.707) -> None:
        f = max(20.0, min(freq, RATE * 0.46))
        w0 = TAU * f / RATE
        cw = math.cos(w0)
        sw = math.sin(w0)
        alpha = sw / (2.0 * max(0.05, q))
        if kind == "lp":
            b0 = (1.0 - cw) * 0.5
            b1 = 1.0 - cw
            b2 = (1.0 - cw) * 0.5
        elif kind == "hp":
            b0 = (1.0 + cw) * 0.5
            b1 = -(1.0 + cw)
            b2 = (1.0 + cw) * 0.5
        else:  # bandpass (constant skirt gain -> peak Q, normalized)
            b0 = alpha
            b1 = 0.0
            b2 = -alpha
        a0 = 1.0 + alpha
        self.b0 = b0 / a0
        self.b1 = b1 / a0
        self.b2 = b2 / a0
        self.a1 = (-2.0 * cw) / a0
        self.a2 = (1.0 - alpha) / a0

    def step(self, x: float) -> float:
        y = (
            self.b0 * x
            + self.b1 * self.x1
            + self.b2 * self.x2
            - self.a1 * self.y1
            - self.a2 * self.y2
        )
        self.x2 = self.x1
        self.x1 = x
        self.y2 = self.y1
        self.y1 = y
        return y


def _karplus_strong(
    freq: float,
    seconds: float,
    rng: random.Random,
    damp: float = 0.994,
    brightness: float = 0.55,
    pluck_pos: float = 0.28,
) -> list[float]:
    """Warm plucked oud / nylon-string voice using damped Karplus-Strong."""
    n = max(1, round(seconds * RATE))
    period = max(4, round(RATE / max(40.0, freq)))
    # Filtered warm noise burst shaped with comb at pluck_pos
    exc_lp = Biquad("lp", min(4200.0, freq * (2.5 + 5.0 * brightness)), 0.7)
    raw = [exc_lp.step(rng.uniform(-1.0, 1.0)) for _ in range(period)]
    shift = max(1, int(period * pluck_pos))
    buf = [raw[i] - 0.65 * raw[(i - shift) % period] for i in range(period)]
    mean = sum(buf) / period
    buf = [v - mean for v in buf]
    out = [0.0] * n
    prev = 0.0
    body_lp = Biquad("lp", min(3200.0, freq * 6.0), 0.75)
    for i in range(n):
        idx = i % period
        cur = buf[idx]
        nxt = buf[(idx + 1) % period]
        # Warm 2-point lowpass damping in string feedback loop
        new_val = damp * (brightness * cur + (1.0 - brightness) * nxt)
        # Gentle warmth smoothing
        new_val = 0.85 * new_val + 0.15 * prev
        prev = new_val
        buf[idx] = new_val
        att = min(1.0, i / 55.0)
        rel = min(1.0, (n - 1 - i) / 220.0)
        out[i] = body_lp.step(cur) * att * rel
    return out


def _mix_into(dst: list[float], src: list[float], start_sec: float, gain: float = 1.0) -> None:
    offset = max(0, round(start_sec * RATE))
    limit = min(len(dst), offset + len(src))
    for i in range(offset, limit):
        dst[i] += src[i - offset] * gain


def _make_seamless(buf: list[float], loop_samples: int, xfade: int) -> list[float]:
    """Overlap-add crossfade tail into head for click-free seamless looping."""
    out = buf[:loop_samples]
    tail = buf[loop_samples : loop_samples + xfade]
    m = min(xfade, len(tail), loop_samples)
    for i in range(m):
        u = i / float(m)
        # Cosine equal-power crossfade
        w_head = math.sin(u * math.pi * 0.5)
        w_tail = math.cos(u * math.pi * 0.5)
        out[i] = out[i] * w_head + tail[i] * w_tail
    return out


def _normalize_and_write(name: str, samples: list[float], target_peak: float = 0.65, is_loop: bool = False) -> int:
    n = len(samples)
    if n == 0:
        return 0
    # Remove DC offset
    mean = sum(samples) / n
    samples = [s - mean for s in samples]
    # Gentle edge fade for one-shots to guarantee exact zero endpoints
    if not is_loop:
        fade_in = min(32, n // 8)
        fade_out = min(140, n // 4)
        for i in range(fade_in):
            samples[i] *= i / float(max(1, fade_in))
        for i in range(fade_out):
            samples[n - 1 - i] *= i / float(max(1, fade_out))
        samples[0] = 0.0
        samples[-1] = 0.0
    peak = max((abs(s) for s in samples), default=0.0)
    scale = (target_peak / peak) if peak > 1e-6 else 0.0
    # Soft tanh saturation guard + 16-bit pack
    pcm = [
        max(-32767, min(32767, round(math.tanh(s * scale * 1.05) / math.tanh(1.05) * 32767)))
        for s in samples
    ]
    if not is_loop and pcm:
        pcm[0] = 0
        pcm[-1] = 0
    path = ROOT / f"{name}.wav"
    with wave.open(str(path), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(struct.pack("<" + "h" * n, *pcm))
    return path.stat().st_size


# ---------------------------------------------------------------------------
# 1. AMBIENCE LOOPS (seamless crossfaded endpoints)
# ---------------------------------------------------------------------------

def gen_river() -> tuple[list[float], float, bool]:
    """Gentle Nile Corniche water lapping — soft swells, no static hum."""
    rng = random.Random("river_nile_v2")
    secs = 4.0
    loop_n = round(secs * RATE)
    xfade = round(0.45 * RATE)
    total = loop_n + xfade
    lp_bed = Biquad("lp", 340.0, 0.7)
    bp_lap = Biquad("bp", 680.0, 1.4)
    lp_air = Biquad("lp", 1350.0, 0.6)
    buf = [0.0] * total
    brown = 0.0
    for i in range(total):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        brown = 0.965 * brown + 0.035 * w
        # Integer cycles over 4.0s (0.25 Hz, 0.50 Hz, 0.75 Hz) for smooth swells
        swell1 = 0.55 + 0.45 * math.sin(TAU * 0.25 * t)
        swell2 = 0.50 + 0.50 * math.sin(TAU * 0.50 * t + 1.1)
        lap_env = pow(max(0.0, math.sin(TAU * 0.75 * t + 0.4)), 2.2)
        bed = lp_bed.step(brown * 2.8) * (0.65 + 0.35 * swell1)
        lap = bp_lap.step(w) * (0.14 + 0.24 * lap_env * swell2)
        shimmer = lp_air.step(w) * 0.045 * swell1
        buf[i] = bed * 0.72 + lap * 0.55 + shimmer
    return _make_seamless(buf, loop_n, xfade), 0.48, True


def gen_sizzle() -> tuple[list[float], float, bool]:
    """Warm pan oil crackle and gentle saute sizzle."""
    rng = random.Random("sizzle_pan_v2")
    secs = 2.5
    loop_n = round(secs * RATE)
    xfade = round(0.30 * RATE)
    total = loop_n + xfade
    bp_base = Biquad("bp", 2600.0, 0.75)
    lp_warm = Biquad("lp", 4800.0, 0.7)
    bp_pop = Biquad("bp", 3400.0, 2.2)
    buf = [0.0] * total
    pop_env = 0.0
    for i in range(total):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        if rng.random() < 0.0028:
            pop_env = rng.uniform(0.45, 1.0)
        pop_env *= 0.962
        mod = 0.78 + 0.22 * math.sin(TAU * 1.2 * t)
        base = lp_warm.step(bp_base.step(w)) * 0.55 * mod
        crackle = bp_pop.step(w) * pop_env * 0.95
        buf[i] = base + crackle
    return _make_seamless(buf, loop_n, xfade), 0.50, True


def gen_kettle() -> tuple[list[float], float, bool]:
    """Soft gentle kettle simmer and light steam breath (no piercing whistle)."""
    rng = random.Random("kettle_simmer_v2")
    secs = 3.0
    loop_n = round(secs * RATE)
    xfade = round(0.35 * RATE)
    total = loop_n + xfade
    lp_rumble = Biquad("lp", 260.0, 0.8)
    bp_steam = Biquad("bp", 2400.0, 1.1)
    buf = [0.0] * total
    # Schedule soft warm water bubbles (short upward-chirping resonant pips)
    bubbles = []
    for _ in range(38):
        start = rng.uniform(0.0, secs + 0.2)
        dur = rng.uniform(0.025, 0.055)
        f0 = rng.uniform(260.0, 520.0)
        amp = rng.uniform(0.18, 0.42)
        bubbles.append((round(start * RATE), round(dur * RATE), f0, amp))
    for i in range(total):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        breath = 0.75 + 0.25 * math.sin(TAU * (2.0 / 3.0) * t)
        buf[i] = lp_rumble.step(w) * 0.55 + bp_steam.step(w) * 0.16 * breath
    for s_idx, b_len, f0, amp in bubbles:
        for k in range(b_len):
            pos = s_idx + k
            if pos >= total:
                break
            u = k / float(max(1, b_len))
            f = f0 * (1.0 + 0.45 * u)
            env = math.sin(math.pi * u) * math.exp(-u * 1.4)
            buf[pos] += math.sin(TAU * f * (k / RATE)) * env * amp * 0.35
    return _make_seamless(buf, loop_n, xfade), 0.48, True


def gen_fan() -> tuple[list[float], float, bool]:
    """Soft Cairo stand/ceiling fan breeze hum."""
    rng = random.Random("fan_breeze_v2")
    secs = 2.5
    loop_n = round(secs * RATE)
    xfade = round(0.30 * RATE)
    total = loop_n + xfade
    lp_air = Biquad("lp", 340.0, 0.7)
    lp_hum = Biquad("lp", 150.0, 0.9)
    buf = [0.0] * total
    for i in range(total):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        # 4.4 Hz blade pass (11 cycles over 2.5s)
        blade = 0.84 + 0.16 * math.sin(TAU * 4.4 * t)
        motor = 0.18 * math.sin(TAU * 62.0 * t) + 0.08 * math.sin(TAU * 124.0 * t)
        buf[i] = lp_air.step(w) * 0.72 * blade + lp_hum.step(motor) * 0.6
    return _make_seamless(buf, loop_n, xfade), 0.46, True


def gen_radio() -> tuple[list[float], float, bool]:
    """Warm lo-fi 2000s Cairo transistor-radio acoustic oud phrase (seamless 6s)."""
    rng = random.Random("cairo_radio_oud_v2")
    secs = 6.0
    loop_n = round(secs * RATE)
    xfade = round(0.50 * RATE)
    total = loop_n + xfade
    buf = [0.0] * total
    # Gentle Egyptian Nahawand/Hijaz-flavored contemplative motif in D minor / D Hijaz
    # (start_sec, freq_hz, dur_sec, gain)
    notes = [
        (0.05, 146.83, 2.2, 0.36),   # D3 soft bass drone
        (0.10, 293.66, 1.3, 0.58),   # D4
        (0.75, 329.63, 1.1, 0.48),   # E4
        (1.35, 349.23, 1.3, 0.54),   # F4
        (2.05, 440.00, 1.5, 0.56),   # A4
        (2.85, 392.00, 1.2, 0.46),   # G4
        (3.10, 146.83, 2.4, 0.34),   # D3 warm drone renew
        (3.55, 349.23, 1.2, 0.50),   # F4
        (4.25, 329.63, 1.1, 0.44),   # E4
        (4.85, 293.66, 1.5, 0.54),   # D4 resolve
        (5.55, 220.00, 1.0, 0.36),   # A3 gentle turnaround
    ]
    for start, freq, dur, gain in notes:
        plucked = _karplus_strong(freq, dur, rng, damp=0.9935, brightness=0.46, pluck_pos=0.31)
        _mix_into(buf, plucked, start, gain)
    # Pass through nostalgic AM transistor radio warmth (bandpass + subtle crackle)
    hp_am = Biquad("hp", 230.0, 0.7)
    lp_am = Biquad("lp", 2450.0, 0.75)
    bp_warm = Biquad("bp", 780.0, 0.9)
    bp_crackle = Biquad("bp", 2200.0, 1.8)
    for i in range(total):
        x = buf[i]
        am = lp_am.step(hp_am.step(x))
        warm = bp_warm.step(x) * 0.25
        # Subtle cozy transistor hiss & rare dust tick
        hiss = rng.uniform(-1.0, 1.0)
        tick = (rng.uniform(-1.0, 1.0) * 0.22) if rng.random() < 0.0005 else 0.0
        buf[i] = am * 0.85 + warm + bp_crackle.step(hiss * 0.025 + tick)
    return _make_seamless(buf, loop_n, xfade), 0.48, True


def gen_market_bed() -> tuple[list[float], float, bool]:
    """Soft warm distant Cairo market street ambience (calm, never harsh)."""
    rng = random.Random("market_cairo_v2")
    secs = 4.5
    loop_n = round(secs * RATE)
    xfade = round(0.45 * RATE)
    total = loop_n + xfade
    lp_street = Biquad("lp", 360.0, 0.7)
    f1 = Biquad("bp", 380.0, 2.2)
    f2 = Biquad("bp", 740.0, 2.4)
    f3 = Biquad("bp", 1220.0, 2.8)
    buf = [0.0] * total
    brown = 0.0
    for i in range(total):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        brown = 0.955 * brown + 0.045 * w
        # Indistinct warm crowd murmur envelopes
        m1 = 0.55 + 0.45 * math.sin(TAU * (2.0 / 4.5) * t + 0.3)
        m2 = 0.55 + 0.45 * math.sin(TAU * (3.0 / 4.5) * t + 1.9)
        m3 = 0.50 + 0.50 * math.sin(TAU * (5.0 / 4.5) * t + 0.7)
        hum = lp_street.step(brown * 2.5) * 0.55
        murmur = (
            f1.step(w) * 0.28 * m1
            + f2.step(w) * 0.20 * m2
            + f3.step(w) * 0.11 * m3
        )
        buf[i] = hum + murmur
    # One very distant soft metallic street-tea-tray clink in the background
    clink_t = round(2.1 * RATE)
    for k in range(round(0.22 * RATE)):
        pos = clink_t + k
        if pos < total:
            tk = k / RATE
            env = math.exp(-tk * 18.0) * min(1.0, k / 40.0)
            buf[pos] += (math.sin(TAU * 1120.0 * tk) + 0.5 * math.sin(TAU * 1890.0 * tk)) * env * 0.04
    return _make_seamless(buf, loop_n, xfade), 0.44, True


def gen_apartment_bed() -> tuple[list[float], float, bool]:
    """Quiet evening Cairo rooftop / apartment interior room breeze."""
    rng = random.Random("apartment_breeze_v2")
    secs = 3.5
    loop_n = round(secs * RATE)
    xfade = round(0.40 * RATE)
    total = loop_n + xfade
    lp_room = Biquad("lp", 240.0, 0.7)
    bp_breeze = Biquad("bp", 420.0, 1.3)
    buf = [0.0] * total
    brown = 0.0
    for i in range(total):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        brown = 0.97 * brown + 0.03 * w
        swell = 0.62 + 0.38 * math.sin(TAU * (1.0 / 3.5) * t)
        gust = 0.50 + 0.50 * math.sin(TAU * (2.0 / 3.5) * t + 1.4)
        buf[i] = lp_room.step(brown * 2.4) * 0.68 * swell + bp_breeze.step(w) * 0.14 * gust
    return _make_seamless(buf, loop_n, xfade), 0.40, True


# ---------------------------------------------------------------------------
# 2. UI & TACTILE ONE-SHOTS
# ---------------------------------------------------------------------------

def gen_ui_tap_wood() -> tuple[list[float], float, bool]:
    """Warm aged-wood button tap."""
    rng = random.Random("ui_tap_wood")
    n = round(0.068 * RATE)
    bp_wood = Biquad("bp", 540.0, 2.8)
    bp_click = Biquad("bp", 1320.0, 1.6)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        body = (
            math.sin(TAU * (520.0 - 90.0 * t * 12.0) * t) * math.exp(-t * 68.0)
            + 0.42 * math.sin(TAU * 1160.0 * t) * math.exp(-t * 95.0)
        )
        knock = bp_wood.step(w) * math.exp(-t * 85.0) + bp_click.step(w) * math.exp(-t * 170.0) * 0.55
        buf[i] = body * 0.58 + knock * 0.52
    return buf, 0.58, False


def gen_ui_confirm() -> tuple[list[float], float, bool]:
    """Warm wood click + gentle brass-marimba fifth bloom."""
    rng = random.Random("ui_confirm")
    n = round(0.15 * RATE)
    bp = Biquad("bp", 680.0, 2.2)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        wood = bp.step(w) * math.exp(-t * 75.0) * 0.45
        tone1 = math.sin(TAU * 440.0 * t) * math.exp(-t * 24.0) * 0.55
        tone2 = 0.0
        if t >= 0.025:
            t2 = t - 0.025
            tone2 = (
                math.sin(TAU * 659.25 * t2) * 0.45
                + math.sin(TAU * 1318.5 * t2) * 0.12 * math.exp(-t2 * 35.0)
            ) * math.exp(-t2 * 20.0) * min(1.0, t2 / 0.004)
        buf[i] = wood + tone1 + tone2
    return buf, 0.60, False


def gen_ui_denied() -> tuple[list[float], float, bool]:
    """Soft muted double wooden knock (never a harsh buzzer)."""
    rng = random.Random("ui_denied")
    n = round(0.19 * RATE)
    lp = Biquad("lp", 480.0, 1.1)
    buf = [0.0] * n
    for start, freq, amp in [(0.0, 215.0, 0.85), (0.072, 168.0, 0.72)]:
        s0 = round(start * RATE)
        for k in range(round(0.085 * RATE)):
            if s0 + k >= n:
                break
            tk = k / RATE
            w = rng.uniform(-1.0, 1.0)
            env = math.exp(-tk * 42.0) * min(1.0, k / 22.0)
            sig = (math.sin(TAU * freq * tk) * 0.75 + lp.step(w) * 0.45) * env * amp
            buf[s0 + k] += sig
    return buf, 0.56, False


def gen_ui_tab_paper() -> tuple[list[float], float, bool]:
    """Crisp Kashkool paper index-tab flick."""
    rng = random.Random("ui_tab_paper")
    n = round(0.115 * RATE)
    bp_hi = Biquad("bp", 2300.0, 1.2)
    bp_mid = Biquad("bp", 640.0, 1.8)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        u = i / float(n)
        w = rng.uniform(-1.0, 1.0)
        env = math.sin(math.pi * min(1.0, u * 1.15)) * math.exp(-t * 22.0)
        flick = bp_hi.step(w) * env * 0.65
        body = bp_mid.step(w) * math.exp(-t * 38.0) * 0.40
        buf[i] = flick + body
    return buf, 0.56, False


def gen_panel_wood_open() -> tuple[list[float], float, bool]:
    """Warm wooden tray slide and gentle settle."""
    rng = random.Random("panel_wood_open")
    n = round(0.19 * RATE)
    bp_slide = Biquad("bp", 780.0, 1.4)
    lp_thud = Biquad("lp", 340.0, 1.0)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        u = i / float(n)
        w = rng.uniform(-1.0, 1.0)
        bp_slide.set_params("bp", 550.0 + 750.0 * u, 1.5)
        slide_env = math.sin(math.pi * min(1.0, u * 1.2)) * math.exp(-t * 9.0)
        slide = bp_slide.step(w) * slide_env * 0.55
        settle = 0.0
        if t >= 0.075:
            ts = t - 0.075
            settle = (
                math.sin(TAU * (185.0 - 45.0 * ts * 8.0) * ts) * 0.55
                + lp_thud.step(w) * 0.35
            ) * math.exp(-ts * 32.0) * min(1.0, ts / 0.004)
        buf[i] = slide + settle
    return buf, 0.58, False


def gen_panel_close() -> tuple[list[float], float, bool]:
    """Softer downward wooden tray settle / close."""
    rng = random.Random("panel_close")
    n = round(0.135 * RATE)
    bp_air = Biquad("bp", 620.0, 1.2)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        thud = math.sin(TAU * (170.0 - 50.0 * t * 6.0) * t) * math.exp(-t * 36.0) * 0.65
        air = bp_air.step(w) * math.exp(-t * 28.0) * 0.38
        buf[i] = thud + air
    return buf, 0.54, False


def gen_bag_open() -> tuple[list[float], float, bool]:
    """Canvas / kraft bag rustle and gentle open sweep."""
    rng = random.Random("bag_open")
    n = round(0.24 * RATE)
    bp1 = Biquad("bp", 1550.0, 1.0)
    bp2 = Biquad("bp", 2950.0, 1.4)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        u = i / float(n)
        w = rng.uniform(-1.0, 1.0)
        crinkle = 0.6 + 0.4 * math.sin(TAU * 19.0 * t + 0.5 * math.sin(TAU * 7.0 * t))
        env = math.sin(math.pi * u) * (0.45 + 0.55 * crinkle)
        buf[i] = (bp1.step(w) * 0.62 + bp2.step(w) * 0.42) * env
    return buf, 0.55, False


def gen_page_turn() -> tuple[list[float], float, bool]:
    """Ruled Kashkool notebook paper page flip."""
    rng = random.Random("page_turn")
    n = round(0.26 * RATE)
    bp = Biquad("bp", 1600.0, 1.1)
    lp = Biquad("lp", 3600.0, 0.7)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        u = i / float(n)
        w = rng.uniform(-1.0, 1.0)
        # Sweep up as page lifts, then softly settle
        center = 1050.0 + 1450.0 * math.sin(math.pi * u)
        bp.set_params("bp", center, 1.2)
        double_arc = math.sin(math.pi * u) * (0.72 + 0.28 * math.sin(TAU * 8.5 * t))
        buf[i] = lp.step(bp.step(w)) * double_arc
    return buf, 0.56, False


def gen_pen_scribble() -> tuple[list[float], float, bool]:
    """Ballpoint pen quick cozy strokes on Kashkool paper."""
    rng = random.Random("pen_scribble")
    n = round(0.32 * RATE)
    bp = Biquad("bp", 2650.0, 1.8)
    bp_body = Biquad("bp", 920.0, 2.0)
    buf = [0.0] * n
    strokes = [(0.01, 0.065, 2400.0), (0.095, 0.055, 2900.0), (0.17, 0.075, 2550.0), (0.26, 0.045, 3100.0)]
    for start, dur, freq in strokes:
        bp.set_params("bp", freq, 1.9)
        s0 = round(start * RATE)
        ln = round(dur * RATE)
        for k in range(ln):
            if s0 + k >= n:
                break
            u = k / float(max(1, ln))
            w = rng.uniform(-1.0, 1.0)
            env = math.sin(math.pi * u)
            buf[s0 + k] += (bp.step(w) * 0.72 + bp_body.step(w) * 0.28) * env
    return buf, 0.52, False


def gen_ui_save() -> tuple[list[float], float, bool]:
    """Soft tactile clasp click + warm 2-note confirmation whisper."""
    rng = random.Random("ui_save")
    n = round(0.22 * RATE)
    bp = Biquad("bp", 1200.0, 2.0)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        latch = bp.step(w) * math.exp(-t * 95.0) * 0.35
        n1 = math.sin(TAU * 392.0 * t) * math.exp(-t * 20.0) * 0.45
        n2 = 0.0
        if t >= 0.055:
            t2 = t - 0.055
            n2 = (math.sin(TAU * 523.25 * t2) * 0.52 + math.sin(TAU * 1046.5 * t2) * 0.12) * math.exp(-t2 * 16.0) * min(1.0, t2 / 0.005)
        buf[i] = latch + n1 + n2
    return buf, 0.58, False


def gen_order_note() -> tuple[list[float], float, bool]:
    """Crisp paper order slip set on the kiosk counter."""
    rng = random.Random("order_note")
    n = round(0.18 * RATE)
    bp = Biquad("bp", 2050.0, 1.2)
    lp = Biquad("lp", 520.0, 1.2)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        u = i / float(n)
        w = rng.uniform(-1.0, 1.0)
        slip = bp.step(w) * math.sin(math.pi * min(1.0, u * 1.4)) * math.exp(-t * 14.0) * 0.62
        tap = 0.0
        if t >= 0.07:
            ts = t - 0.07
            tap = (math.sin(TAU * 280.0 * ts) * 0.4 + lp.step(w) * 0.4) * math.exp(-ts * 45.0)
        buf[i] = slip + tap
    return buf, 0.54, False


# ---------------------------------------------------------------------------
# 3. ECONOMY & HOSPITALITY ONE-SHOTS
# ---------------------------------------------------------------------------

def _coin_strike(rng: random.Random, dur: float, base_f: float) -> list[float]:
    n = round(dur * RATE)
    # Metallic brass/nickel coin modal ratios
    partials = [(1.0, 1.0, 11.0), (1.56, 0.62, 15.0), (2.17, 0.42, 20.0), (2.71, 0.24, 26.0)]
    bp_hit = Biquad("bp", base_f * 1.8, 1.5)
    out = [0.0] * n
    for i in range(n):
        t = i / RATE
        att = min(1.0, i / 18.0)
        s = bp_hit.step(rng.uniform(-1.0, 1.0)) * math.exp(-t * 120.0) * 0.28
        for ratio, amp, dec in partials:
            f = base_f * ratio
            if f < RATE * 0.44:
                s += math.sin(TAU * f * t) * amp * math.exp(-t * dec)
        out[i] = s * att
    return out


def gen_coin() -> tuple[list[float], float, bool]:
    """Upgraded metallic Egyptian pound coin clink (backward compat key)."""
    rng = random.Random("coin_egp_v2")
    n = round(0.32 * RATE)
    buf = [0.0] * n
    _mix_into(buf, _coin_strike(rng, 0.28, 2240.0), 0.0, 0.78)
    _mix_into(buf, _coin_strike(rng, 0.22, 2580.0), 0.055, 0.55)
    return buf, 0.62, False


def gen_coin_gain() -> tuple[list[float], float, bool]:
    """Warm dual-coin metallic clink for earnings."""
    rng = random.Random("coin_gain")
    n = round(0.42 * RATE)
    buf = [0.0] * n
    _mix_into(buf, _coin_strike(rng, 0.30, 2120.0), 0.0, 0.75)
    _mix_into(buf, _coin_strike(rng, 0.32, 2640.0), 0.072, 0.82)
    return buf, 0.64, False


def gen_coin_spend() -> tuple[list[float], float, bool]:
    """Softer single coin set onto wooden counter."""
    rng = random.Random("coin_spend")
    n = round(0.26 * RATE)
    buf = [0.0] * n
    # Soft wood counter touch + damped coin settle
    for i in range(round(0.06 * RATE)):
        t = i / RATE
        buf[i] += math.sin(TAU * 230.0 * t) * math.exp(-t * 52.0) * 0.42
    _mix_into(buf, _coin_strike(rng, 0.22, 1980.0), 0.012, 0.62)
    return buf, 0.58, False


def gen_receipt_stamp() -> tuple[list[float], float, bool]:
    """Crisp rubber ink stamp thump on warm paper."""
    rng = random.Random("receipt_stamp")
    n = round(0.20 * RATE)
    bp_smack = Biquad("bp", 1250.0, 1.3)
    bp_spring = Biquad("bp", 2600.0, 2.2)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        # Pitch-dropping rubber body thump
        freq = 68.0 + 75.0 * math.exp(-t * 38.0)
        thump = math.sin(TAU * freq * t) * math.exp(-t * 26.0) * min(1.0, i / 18.0) * 0.85
        smack = bp_smack.step(w) * math.exp(-t * 80.0) * 0.55
        spring = 0.0
        if t >= 0.105:
            ts = t - 0.105
            spring = bp_spring.step(w) * math.exp(-ts * 75.0) * 0.28
        buf[i] = thump + smack + spring
    return buf, 0.66, False


def gen_hospitality_warm() -> tuple[list[float], float, bool]:
    """Heartfelt 2-note plucked acoustic oud/nylon warmth for 'خليها علينا'."""
    rng = random.Random("hospitality_warm")
    n = round(0.78 * RATE)
    buf = [0.0] * n
    # Warm sympathetic D3 root + expressive D4 -> A4 plucked interval
    _mix_into(buf, _karplus_strong(146.83, 0.75, rng, damp=0.994, brightness=0.40), 0.0, 0.42)
    _mix_into(buf, _karplus_strong(293.66, 0.68, rng, damp=0.9945, brightness=0.48), 0.015, 0.74)
    _mix_into(buf, _karplus_strong(440.00, 0.60, rng, damp=0.9945, brightness=0.46), 0.155, 0.78)
    lp = Biquad("lp", 2600.0, 0.7)
    buf = [lp.step(x) for x in buf]
    return buf, 0.66, False


def gen_kiosk_open_bell() -> tuple[list[float], float, bool]:
    """Wooden sign flip + warm brass kiosk door bell."""
    rng = random.Random("kiosk_open_bell")
    n = round(0.62 * RATE)
    buf = [0.0] * n
    # Wooden sign flip thock at t=0
    bp_w = Biquad("bp", 580.0, 2.2)
    for i in range(round(0.08 * RATE)):
        t = i / RATE
        buf[i] += (math.sin(TAU * 310.0 * t) * 0.5 + bp_w.step(rng.uniform(-1.0, 1.0)) * 0.45) * math.exp(-t * 58.0)
    # Warm brass bell ring at t=0.055s
    s0 = round(0.055 * RATE)
    partials = [(880.0, 0.75, 5.2), (1764.0, 0.40, 8.0), (2648.0, 0.22, 12.5), (3520.0, 0.10, 18.0)]
    for k in range(n - s0):
        tk = k / RATE
        att = min(1.0, k / 24.0)
        bell = sum(amp * math.sin(TAU * f * tk) * math.exp(-tk * dec) for f, amp, dec in partials)
        buf[s0 + k] += bell * att * 0.72
    return buf, 0.64, False


def gen_kiosk_close_latch() -> tuple[list[float], float, bool]:
    """Warm wooden shutter settle + brass latch click."""
    rng = random.Random("kiosk_close_latch")
    n = round(0.28 * RATE)
    bp_m = Biquad("bp", 2200.0, 2.4)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        # Wooden shutter thump
        wood = math.sin(TAU * (162.0 - 40.0 * t * 5.0) * t) * math.exp(-t * 24.0) * min(1.0, i / 20.0) * 0.75
        latch = 0.0
        if t >= 0.095:
            ts = t - 0.095
            latch = (
                bp_m.step(w) * math.exp(-ts * 85.0) * 0.55
                + math.sin(TAU * 1480.0 * ts) * math.exp(-ts * 50.0) * 0.35
            )
        buf[i] = wood + latch
    return buf, 0.62, False


# ---------------------------------------------------------------------------
# 4. COOKING & BUILD ONE-SHOTS
# ---------------------------------------------------------------------------

def gen_pour() -> tuple[list[float], float, bool]:
    """Upgraded bubbly tea/water glass pour with rising fill formant."""
    rng = random.Random("pour_glass_v2")
    n = round(0.65 * RATE)
    bp_stream = Biquad("bp", 1200.0, 1.4)
    bp_body = Biquad("bp", 520.0, 3.0)
    buf = [0.0] * n
    # Stream noise with rising resonant cavity pitch as glass fills
    for i in range(n):
        t = i / RATE
        u = i / float(n)
        w = rng.uniform(-1.0, 1.0)
        bp_body.set_params("bp", 380.0 + 520.0 * u, 3.2)
        env = min(1.0, u * 6.0) * min(1.0, (1.0 - u) * 5.0)
        buf[i] = (bp_stream.step(w) * 0.38 + bp_body.step(w) * 0.55) * env
    # Add liquid bubble droplets rising in pitch across the pour
    for b in range(22):
        u_b = b / 22.0
        start = round((0.03 + u_b * 0.54 + rng.uniform(-0.01, 0.01)) * RATE)
        blen = round(rng.uniform(0.018, 0.034) * RATE)
        f0 = (420.0 + 480.0 * u_b) * rng.uniform(0.92, 1.12)
        amp = rng.uniform(0.18, 0.34)
        for k in range(blen):
            if 0 <= start + k < n:
                uk = k / float(max(1, blen))
                f = f0 * (1.0 + 0.55 * uk)
                buf[start + k] += math.sin(TAU * f * (k / RATE)) * math.sin(math.pi * uk) * amp
    return buf, 0.62, False


def gen_chime() -> tuple[list[float], float, bool]:
    """Upgraded warm brass/marimba cozy chime (backward compat key)."""
    rng = random.Random("chime_cozy_v2")
    n = round(0.46 * RATE)
    buf = [0.0] * n
    partials = [(587.33, 0.78, 7.2), (1174.66, 0.34, 11.5), (1762.0, 0.14, 16.0)]
    for i in range(n):
        t = i / RATE
        att = min(1.0, i / 45.0)
        s = sum(amp * math.sin(TAU * f * t) * math.exp(-t * dec) for f, amp, dec in partials)
        buf[i] = s * att
    return buf, 0.60, False


def gen_chop_crisp() -> tuple[list[float], float, bool]:
    """Crisp knife-on-wooden-cutting-board thock."""
    rng = random.Random("chop_crisp")
    n = round(0.115 * RATE)
    bp_veg = Biquad("bp", 3100.0, 1.3)
    bp_board = Biquad("bp", 340.0, 2.2)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        crunch = bp_veg.step(w) * math.exp(-t * 140.0) * 0.60
        board = (
            math.sin(TAU * (275.0 - 65.0 * t * 10.0) * t) * 0.65
            + bp_board.step(w) * 0.55
        ) * math.exp(-t * 48.0) * min(1.0, i / 14.0)
        buf[i] = crunch + board
    return buf, 0.64, False


def gen_cookware_clank() -> tuple[list[float], float, bool]:
    """Cast-iron / aluminum cookware settled onto stove grate."""
    rng = random.Random("cookware_clank")
    n = round(0.28 * RATE)
    bp = Biquad("bp", 1500.0, 1.6)
    partials = [(412.0, 0.68, 16.0), (892.0, 0.48, 20.0), (1465.0, 0.32, 26.0), (2310.0, 0.16, 34.0)]
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        att = min(1.0, i / 16.0)
        hit = bp.step(w) * math.exp(-t * 90.0) * 0.42
        ring = sum(amp * math.sin(TAU * f * t) * math.exp(-t * dec) for f, amp, dec in partials)
        buf[i] = (hit + ring) * att
    return buf, 0.62, False


def gen_gas_ignite() -> tuple[list[float], float, bool]:
    """Piezo igniter spark click + warm gas burner whoosh bloom."""
    rng = random.Random("gas_ignite")
    n = round(0.38 * RATE)
    bp_spark = Biquad("bp", 3800.0, 2.5)
    bp_flame = Biquad("bp", 420.0, 1.0)
    lp_flame = Biquad("lp", 1500.0, 0.7)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        spark = bp_spark.step(w) * math.exp(-t * 220.0) * 0.75
        flame = 0.0
        if t >= 0.032:
            tf = t - 0.032
            u = min(1.0, tf / 0.34)
            bp_flame.set_params("bp", 320.0 + 520.0 * math.sin(math.pi * u), 0.9)
            f_env = min(1.0, tf / 0.035) * math.exp(-tf * 6.5)
            flame = lp_flame.step(bp_flame.step(w)) * f_env * 0.95
        buf[i] = spark + flame
    return buf, 0.62, False


def gen_oven_bell_ding() -> tuple[list[float], float, bool]:
    """Warm mechanical kitchen timer / oven bell ding."""
    rng = random.Random("oven_bell_ding")
    n = round(0.58 * RATE)
    bp_hit = Biquad("bp", 2800.0, 2.0)
    partials = [(1318.5, 0.80, 5.8), (2648.0, 0.42, 9.2), (3970.0, 0.20, 14.5), (5280.0, 0.08, 22.0)]
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        att = min(1.0, i / 18.0)
        striker = bp_hit.step(rng.uniform(-1.0, 1.0)) * math.exp(-t * 160.0) * 0.32
        bell = sum(amp * math.sin(TAU * f * t) * math.exp(-t * dec) for f, amp, dec in partials)
        buf[i] = (striker + bell) * att
    return buf, 0.64, False


def gen_mastery_chime() -> tuple[list[float], float, bool]:
    """Warm 3-note acoustic qanun/harp shimmer for cozy mastery ('نَفَس حلو')."""
    rng = random.Random("mastery_chime")
    n = round(0.72 * RATE)
    buf = [0.0] * n
    # Bright yet warm D5 -> F#5 -> A5 plucked arpeggio + gentle D4 glow
    _mix_into(buf, _karplus_strong(293.66, 0.68, rng, damp=0.994, brightness=0.45), 0.0, 0.34)
    _mix_into(buf, _karplus_strong(587.33, 0.62, rng, damp=0.9945, brightness=0.55), 0.0, 0.65)
    _mix_into(buf, _karplus_strong(739.99, 0.56, rng, damp=0.9945, brightness=0.55), 0.062, 0.68)
    _mix_into(buf, _karplus_strong(880.00, 0.54, rng, damp=0.9945, brightness=0.52), 0.125, 0.72)
    lp = Biquad("lp", 3600.0, 0.7)
    buf = [lp.step(x) for x in buf]
    return buf, 0.66, False


def gen_burn_warning() -> tuple[list[float], float, bool]:
    """Warm urgent double-hiss crackle reminding the stove is too hot."""
    rng = random.Random("burn_warning")
    n = round(0.44 * RATE)
    bp_hiss = Biquad("bp", 2200.0, 1.3)
    lp_throb = Biquad("lp", 420.0, 1.2)
    buf = [0.0] * n
    for start in (0.0, 0.19):
        s0 = round(start * RATE)
        ln = round(0.18 * RATE)
        for k in range(ln):
            if s0 + k >= n:
                break
            tk = k / RATE
            u = k / float(ln)
            w = rng.uniform(-1.0, 1.0)
            env = math.sin(math.pi * u) * math.exp(-tk * 5.0)
            hiss = bp_hiss.step(w) * 0.55
            low = (math.sin(TAU * 210.0 * tk) * 0.35 + lp_throb.step(w) * 0.35)
            buf[s0 + k] += (hiss + low) * env
    return buf, 0.60, False


def gen_build_grid_tick() -> tuple[list[float], float, bool]:
    """Subtle wooden ruler / grid snap tick."""
    rng = random.Random("build_grid_tick")
    n = round(0.055 * RATE)
    bp = Biquad("bp", 860.0, 3.0)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        buf[i] = (math.sin(TAU * 820.0 * t) * 0.45 + bp.step(w) * 0.65) * math.exp(-t * 95.0)
    return buf, 0.52, False


def gen_build_rotate() -> tuple[list[float], float, bool]:
    """Tactile two-phase wooden/brass swivel click."""
    rng = random.Random("build_rotate")
    n = round(0.115 * RATE)
    bp = Biquad("bp", 980.0, 2.2)
    buf = [0.0] * n
    for start, freq, amp in [(0.0, 620.0, 0.72), (0.042, 840.0, 0.62)]:
        s0 = round(start * RATE)
        for k in range(round(0.055 * RATE)):
            if s0 + k >= n:
                break
            tk = k / RATE
            w = rng.uniform(-1.0, 1.0)
            buf[s0 + k] += (math.sin(TAU * freq * tk) * 0.52 + bp.step(w) * 0.48) * math.exp(-tk * 78.0) * amp
    return buf, 0.58, False


def gen_build_place_thud() -> tuple[list[float], float, bool]:
    """Solid satisfying wooden furniture placement thud."""
    rng = random.Random("build_place_thud")
    n = round(0.22 * RATE)
    lp = Biquad("lp", 380.0, 1.0)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        freq = 62.0 + 68.0 * math.exp(-t * 30.0)
        body = math.sin(TAU * freq * t) * math.exp(-t * 19.0) * min(1.0, i / 20.0) * 0.85
        grain = lp.step(w) * math.exp(-t * 42.0) * 0.48
        buf[i] = body + grain
    return buf, 0.66, False


def gen_build_store() -> tuple[list[float], float, bool]:
    """Soft upward pack-away cloth/air whoosh + tiny latch click."""
    rng = random.Random("build_store")
    n = round(0.20 * RATE)
    bp = Biquad("bp", 1000.0, 1.3)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        u = i / float(n)
        w = rng.uniform(-1.0, 1.0)
        bp.set_params("bp", 680.0 + 1300.0 * u, 1.4)
        whoosh = bp.step(w) * math.sin(math.pi * u) * 0.62
        click = 0.0
        if t >= 0.13:
            ts = t - 0.13
            click = math.sin(TAU * 920.0 * ts) * math.exp(-ts * 75.0) * 0.35
        buf[i] = whoosh + click
    return buf, 0.56, False


def gen_paint_brush() -> tuple[list[float], float, bool]:
    """Smooth bristle paintbrush swish across Cairo plaster."""
    rng = random.Random("paint_brush")
    n = round(0.30 * RATE)
    bp = Biquad("bp", 1200.0, 1.0)
    lp = Biquad("lp", 3200.0, 0.7)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        u = i / float(n)
        w = rng.uniform(-1.0, 1.0)
        bp.set_params("bp", 720.0 + 1150.0 * math.sin(math.pi * u), 1.1)
        texture = 0.75 + 0.25 * math.sin(TAU * 28.0 * t)
        buf[i] = lp.step(bp.step(w)) * math.sin(math.pi * u) * texture
    return buf, 0.54, False


# ---------------------------------------------------------------------------
# 5. DIALOGUE & TRANSITIONS
# ---------------------------------------------------------------------------

def gen_voice_blip_warm() -> tuple[list[float], float, bool]:
    """Soft warm resonant marimba/kalimba-like 46ms blip, gently low-passed."""
    rng = random.Random("voice_blip_warm")
    n = round(0.046 * RATE)
    lp = Biquad("lp", 1450.0, 0.75)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        u = i / float(n)
        # Smooth rounded bell-shaped envelope (no sharp click)
        env = math.sin(math.pi * u) * math.exp(-t * 24.0)
        # Warm fundamental + gentle 2nd harmonic + breath touch
        f = 345.0 * (1.0 + 0.04 * (1.0 - u))
        tone = (
            math.sin(TAU * f * t) * 0.78
            + math.sin(TAU * f * 2.0 * t) * 0.22
            + rng.uniform(-1.0, 1.0) * 0.03
        )
        buf[i] = lp.step(tone * env)
    return buf, 0.54, False


def gen_radio_tune() -> tuple[list[float], float, bool]:
    """Tactile dial click + 0.35s soft AM static sweep."""
    rng = random.Random("radio_tune")
    n = round(0.42 * RATE)
    bp_click = Biquad("bp", 1650.0, 2.2)
    bp_am = Biquad("bp", 1400.0, 1.6)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        w = rng.uniform(-1.0, 1.0)
        # Dial snap at start
        click = (bp_click.step(w) * 0.7 + math.sin(TAU * 460.0 * t) * 0.5) * math.exp(-t * 110.0)
        sweep = 0.0
        if t >= 0.028:
            ts = t - 0.028
            u = min(1.0, ts / 0.37)
            center = 1850.0 - 1150.0 * math.sin(math.pi * u * 0.85)
            bp_am.set_params("bp", center, 1.7)
            env = math.sin(math.pi * u) * 0.75
            # Faint nostalgic heterodyne tuning whistle sweeping across carrier
            whistle_f = 950.0 + 550.0 * math.cos(math.pi * u)
            whistle = math.sin(TAU * whistle_f * ts) * 0.07 * math.sin(math.pi * u)
            sweep = bp_am.step(w) * env + whistle
        buf[i] = click + sweep
    return buf, 0.56, False


def gen_sleep_rest() -> tuple[list[float], float, bool]:
    """Soft pillow/blanket settle + warm descending evening breeze chord."""
    rng = random.Random("sleep_rest")
    n = round(0.75 * RATE)
    bp_cloth = Biquad("bp", 820.0, 0.9)
    lp = Biquad("lp", 1600.0, 0.7)
    buf = [0.0] * n
    for i in range(n):
        t = i / RATE
        u = i / float(n)
        w = rng.uniform(-1.0, 1.0)
        cloth = bp_cloth.step(w) * math.sin(math.pi * min(1.0, u * 1.8)) * math.exp(-t * 5.0) * 0.38
        # Gentle descending warm hum (A3 -> F3 -> D3)
        c1 = math.sin(TAU * 220.0 * t) * math.exp(-t * 4.5) * min(1.0, i / 350.0)
        c2 = math.sin(TAU * 174.61 * t) * math.exp(-max(0.0, t - 0.14) * 3.8) * (1.0 if t >= 0.14 else 0.0) * min(1.0, max(0.0, (t - 0.14) / 0.06))
        c3 = math.sin(TAU * 146.83 * t) * math.exp(-max(0.0, t - 0.28) * 3.2) * (1.0 if t >= 0.28 else 0.0) * min(1.0, max(0.0, (t - 0.28) / 0.07))
        buf[i] = lp.step(cloth + (c1 * 0.35 + c2 * 0.38 + c3 * 0.45))
    return buf, 0.56, False


def gen_morning_wake() -> tuple[list[float], float, bool]:
    """Gentle dawn acoustic bloom + faint distant Cairo morning bird chirp."""
    rng = random.Random("morning_wake")
    n = round(0.85 * RATE)
    buf = [0.0] * n
    _mix_into(buf, _karplus_strong(293.66, 0.78, rng, damp=0.994, brightness=0.46), 0.02, 0.45)
    _mix_into(buf, _karplus_strong(440.00, 0.72, rng, damp=0.994, brightness=0.48), 0.10, 0.50)
    _mix_into(buf, _karplus_strong(587.33, 0.65, rng, damp=0.994, brightness=0.50), 0.19, 0.48)
    # Two very soft distant morning sparrow chirps
    for start, f_lo, f_hi, dur in [(0.32, 2150.0, 2950.0, 0.075), (0.45, 2300.0, 2780.0, 0.085)]:
        s0 = round(start * RATE)
        ln = round(dur * RATE)
        phase = 0.0
        for k in range(ln):
            if s0 + k >= n:
                break
            u = k / float(ln)
            f = f_lo + (f_hi - f_lo) * math.sin(math.pi * u)
            phase += TAU * f / RATE
            buf[s0 + k] += math.sin(phase) * math.sin(math.pi * u) * 0.09
    lp = Biquad("lp", 3400.0, 0.7)
    buf = [lp.step(x) for x in buf]
    return buf, 0.58, False


def gen_camera_click() -> tuple[list[float], float, bool]:
    """Crisp quiet vintage lens/shutter click."""
    rng = random.Random("camera_click")
    n = round(0.09 * RATE)
    bp = Biquad("bp", 2400.0, 2.0)
    buf = [0.0] * n
    for start, amp in [(0.0, 0.85), (0.032, 0.55)]:
        s0 = round(start * RATE)
        for k in range(round(0.032 * RATE)):
            if s0 + k >= n:
                break
            tk = k / RATE
            w = rng.uniform(-1.0, 1.0)
            buf[s0 + k] += (bp.step(w) * 0.72 + math.sin(TAU * 1350.0 * tk) * 0.28) * math.exp(-tk * 130.0) * amp
    return buf, 0.56, False


def gen_floor_switch() -> tuple[list[float], float, bool]:
    """Two gentle wooden stairwell steps + soft air transition."""
    rng = random.Random("floor_switch")
    n = round(0.24 * RATE)
    lp = Biquad("lp", 440.0, 1.1)
    bp_air = Biquad("bp", 900.0, 1.1)
    buf = [0.0] * n
    for start, freq, amp in [(0.01, 158.0, 0.80), (0.11, 184.0, 0.72)]:
        s0 = round(start * RATE)
        for k in range(round(0.085 * RATE)):
            if s0 + k >= n:
                break
            tk = k / RATE
            w = rng.uniform(-1.0, 1.0)
            buf[s0 + k] += (
                math.sin(TAU * freq * tk) * 0.65 + lp.step(w) * 0.45
            ) * math.exp(-tk * 36.0) * min(1.0, k / 20.0) * amp
    for i in range(n):
        u = i / float(n)
        buf[i] += bp_air.step(rng.uniform(-1.0, 1.0)) * math.sin(math.pi * u) * 0.16
    return buf, 0.58, False


GENERATORS = {
    # Ambience loops
    "river": gen_river,
    "sizzle": gen_sizzle,
    "kettle": gen_kettle,
    "fan": gen_fan,
    "radio": gen_radio,
    "market_bed": gen_market_bed,
    "apartment_bed": gen_apartment_bed,
    # UI & Tactile
    "ui_tap_wood": gen_ui_tap_wood,
    "ui_confirm": gen_ui_confirm,
    "ui_denied": gen_ui_denied,
    "ui_tab_paper": gen_ui_tab_paper,
    "panel_wood_open": gen_panel_wood_open,
    "panel_close": gen_panel_close,
    "bag_open": gen_bag_open,
    "page_turn": gen_page_turn,
    "pen_scribble": gen_pen_scribble,
    "ui_save": gen_ui_save,
    "order_note": gen_order_note,
    # Economy & Hospitality
    "coin": gen_coin,
    "coin_gain": gen_coin_gain,
    "coin_spend": gen_coin_spend,
    "receipt_stamp": gen_receipt_stamp,
    "hospitality_warm": gen_hospitality_warm,
    "kiosk_open_bell": gen_kiosk_open_bell,
    "kiosk_close_latch": gen_kiosk_close_latch,
    # Cooking & Build
    "pour": gen_pour,
    "chime": gen_chime,
    "chop_crisp": gen_chop_crisp,
    "cookware_clank": gen_cookware_clank,
    "gas_ignite": gen_gas_ignite,
    "oven_bell_ding": gen_oven_bell_ding,
    "mastery_chime": gen_mastery_chime,
    "burn_warning": gen_burn_warning,
    "build_grid_tick": gen_build_grid_tick,
    "build_rotate": gen_build_rotate,
    "build_place_thud": gen_build_place_thud,
    "build_store": gen_build_store,
    "paint_brush": gen_paint_brush,
    # Dialogue & Transitions
    "voice_blip_warm": gen_voice_blip_warm,
    "radio_tune": gen_radio_tune,
    "sleep_rest": gen_sleep_rest,
    "morning_wake": gen_morning_wake,
    "camera_click": gen_camera_click,
    "floor_switch": gen_floor_switch,
}


def main() -> None:
    total_bytes = 0
    for name, fn in GENERATORS.items():
        samples, peak, is_loop = fn()
        size = _normalize_and_write(name, samples, target_peak=peak, is_loop=is_loop)
        total_bytes += size
    print(f"Generated {len(GENERATORS)} WAV files in {ROOT} ({total_bytes / (1024 * 1024):.2f} MB / {total_bytes} bytes)")


if __name__ == "__main__":
    main()
