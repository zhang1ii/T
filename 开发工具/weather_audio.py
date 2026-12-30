"""Build Driftown's non-musical environmental Foley with Python 3 and NumPy.

    python3 开发工具/weather_audio.py /tmp/sea-audio
    python3 开发工具/weather_audio.py assets --check

The four beds use periodic noise, wrapped grains and coprime lengths in
hundredths of a second. Import as uncompressed PCM with forward looping.
Thunder, hull strain and line friction are single events. No recordings are needed.
"""
import argparse
import math
from pathlib import Path
import wave

import numpy as np

RATE = 24000
TAU = 2 * np.pi
RMS = 10 ** (-18 / 20)
# Name -> (duration in hundredths, random seed). Each read is independent.
BEDS = {"rain": (1361, 350), "wind": (1871, 513), "swell": (2357, 709), "foam": (863, 812)}
HITS = {"thunder": (683, 903), "strain": (89, 105), "line_strain": (58, 107)}


def band(samples, low, high):
    """Circular filtering preserves both amplitude and slope at the wrap."""
    f = np.fft.rfftfreq(len(samples), 1 / RATE)
    shape = 1 / np.sqrt((1 + (low / np.maximum(f, 1)) ** 8) * (1 + (f / high) ** 8))
    shape[0] = 0
    result = np.fft.irfft(np.fft.rfft(samples) * shape, len(samples))
    return result / np.std(result)


def pulse(t, attack, release):
    age = np.maximum(t, 0)
    return -np.expm1(-age / attack) * np.exp(-age / release)


class Foley:
    def __init__(self, duration, seed):
        self.size = RATE * duration // 100
        self.t = np.arange(self.size) / RATE
        self.rng = np.random.default_rng(seed)

    def noise(self, low, high):
        return band(self.rng.standard_normal(self.size), low, high)

    def motion(self, count):
        """Independent irregular envelopes with smooth joins and zero end slopes."""
        phase = np.arange(self.size) * count / self.size
        i = phase.astype(int)
        weight = (1 - np.cos(np.pi * (phase - i))) / 2
        v = self.rng.random(count)
        return v[i] * (1 - weight) + v[(i + 1) % count] * weight

    def drops(self, per_second, limits, decay, dry):
        """Short impact plus a rising, damped air-cavity resonance per droplet."""
        g = self.rng
        size = int(6 * decay * RATE)
        result = np.zeros(self.size + size)
        t = np.arange(size) / RATE
        for start in g.integers(0, self.size, int(per_second * self.size / RATE)):
            scale = g.random()
            frequency = limits[0] * (limits[1] / limits[0]) ** scale
            life = decay * (1 - .52 * scale) * g.uniform(.55, 1.0)
            phase = TAU * frequency * (t + .14 * (t - life * -np.expm1(-t / life)))
            cavity = np.sin(phase) * pulse(t, .00022, life)
            tap = g.standard_normal(size) * pulse(t, .00006, .0011)
            result[start:start + size] += (.12 + g.random() ** 3) * (dry * tap + cavity)
        result[:size] += result[self.size:]
        return band(result[:self.size], 260, 8150)

    def rain(self):
        # Fine sheets across open water, scattered larger drops on the deck.
        sheet = .43 * self.noise(290, 1400) + .56 * self.noise(1600, 6250)
        patter = self.drops(530, (1200, 5800), .004, 1.7)
        deck = self.drops(48, (580, 2400), .009, .9)
        return (.78 + .3 * self.motion(10)) * (sheet + .34 * patter + .15 * deck)

    def foam(self):
        # Low body displaced beneath the board, with separate streams of bubbles above it.
        rush = .53 * self.noise(155, 750) + .27 * self.noise(2400, 8400)
        pops = self.drops(265, (390, 2580), .011, .65)
        spray = self.drops(388, (2300, 6600), .004, 1.1)
        return (.48 + .65 * self.motion(61)) * (rush + .43 * pops + .24 * spray)

    def wind(self):
        gust = self.motion(9)
        turbulence = self.motion(72)
        air = self.noise(55, 240) * (.38 + .66 * gust)
        air += self.noise(225, 630) * (.21 + .32 * self.motion(17))
        air += self.noise(480, 1200) * (.05 + .17 * gust ** 2)
        air += self.noise(1150, 4200) * (.045 + .08 * gust)
        return air * (.82 + .29 * turbulence)

    def swell(self):
        # Low pressure arrives first. The following wash crests and recedes more slowly.
        front = np.zeros(self.size)
        for start in (.61, 6.27, 10.94, 17.51, 21.63):
            age = (self.t - start) % (self.size / RATE)
            front += self.rng.uniform(.64, 1.02) * pulse(age, .63, 1.88)
        wash = np.roll(front, int(.75 * RATE))
        trough = self.noise(40, 163) * (.17 + front)
        roll = self.noise(145, 435) * (.17 + .43 * front + .31 * wash)
        hiss = self.noise(470, 2200) * (.07 + .48 * wash ** 2)
        return (trough + roll + hiss) * (.83 + .24 * self.motion(70))

    def thunder(self):
        # Multiple paths through the cloud. High frequencies recede before the low roll.
        t = self.t
        crack = self.noise(132, 1340) + .27 * self.noise(720, 3170)
        result = np.zeros(self.size)
        for onset, level in ((.042, .72), (.114, 1.), (.238, .54), (.395, .38), (.736, .16)):
            result += level * crack * pulse(t - onset, .003, .09)
        roll = np.zeros(self.size)
        for onset, level in ((.03, .9), (.26, .65), (.97, .46), (1.27, .52), (2.61, .35), (4.04, .19)):
            roll += level * pulse(t - onset, .067, .89)
        result += (self.noise(28, 83) + .52 * self.noise(79, 217)) * roll * (.61 + .47 * self.motion(38))
        result += self.noise(185, 450) * .39 * roll * np.exp(-t / 1.8)
        return result

    def strain(self):
        # Stress builds, wood fibres slip, the adjacent planks resonate and settle.
        force = np.zeros(self.size)
        for burst, length, amplitude in ((.019, .152, .75), (.173, .257, 1.), (.456, .097, .34)):
            age = self.t - burst
            at = 0.
            while at < length:
                envelope = pulse(age - at, .0006, self.rng.uniform(.003, .009))
                force += amplitude * envelope * self.rng.uniform(.46, 1.)
                at += self.rng.uniform(.005, .016) * (1 + .7 * at / length)
        flex = self.noise(75, 195) + .64 * self.noise(225, 445) + .19 * self.noise(530, 1420)
        return force * flex + .19 * self.noise(63, 168) * pulse(self.t - .13, .026, .22)

    def line_strain(self):
        # The line rubs over the guide, tightening as the pull accelerates.
        t = self.t
        tension = np.clip((t - .03) / .37, 0, 1) ** 1.4
        rub = self.noise(780, 2150) * (1 - tension) + self.noise(1840, 3950) * tension
        fibres = .37 * self.noise(3320, 6200) + .15 * self.noise(260, 540)
        pull = pulse(t - .022, .047, .22) + .68 * pulse(t - .205, .06, .096)
        return (rub + fibres) * pull * (.42 + self.motion(78)) * np.clip((.474 - t) / .075, 0, 1)


def render(name, params):
    foley = Foley(*params)
    raw = getattr(foley, name)()
    samples = band(raw, 24, 8600)
    if name in BEDS:
        # Soft knees preserve transients, while matching the four beds' nominal RMS.
        gain = RMS
        for _ in range(5):
            signal = .61 * np.tanh(gain * samples / .61)
            gain *= RMS / np.std(signal)
        signal -= np.mean(signal)
        # Rotate the circular buffer to an unobtrusive near-zero join. No silence or fade.
        weight = abs(signal) + abs(np.roll(signal, 1)) + .1 * abs(np.roll(signal, -1))
        signal = np.roll(signal, -int(np.argmin(weight)))
    else:
        signal = np.tanh(samples * .19)
        fade = min(.27, len(signal) / RATE * .1)
        signal *= np.sin(.25 * TAU * np.clip(foley.t / .009, 0, 1)) ** 2
        signal *= np.sin(.25 * TAU * np.clip(foley.t[::-1] / fade, 0, 1)) ** 2
        signal *= .65 / max(abs(signal))
    return np.rint(signal * 32767).astype('<i2')


def verify(path, duration):
    with wave.open(str(path), 'rb') as stream:
        assert (stream.getnchannels(), stream.getsampwidth(), stream.getframerate()) == (1, 2, RATE)
        assert stream.getnframes() == RATE * duration // 100
        x = np.frombuffer(stream.readframes(stream.getnframes()), '<i2') / 32768
    peak = 20 * math.log10(np.max(abs(x)))
    rms = 20 * math.log10(np.sqrt(np.mean(x * x)))
    join = abs(x[0] - x[-1])
    assert peak <= -2.5 and rms > -35 and abs(x.mean()) < .001, path
    if path.stem in BEDS:
        assert abs(rms + 18) < .01 and join < .003, path
    else:
        assert x[0] == x[-1] == 0, path
    print(f"{path.name:14} {len(x) / RATE:5.2f} s  peak {peak:6.2f}  RMS {rms:6.2f} dBFS  seam {join:.6f}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("--check", action="store_true", help="Verify existing samples without writing them")
    args = parser.parse_args()
    if not args.check:
        args.output.mkdir(parents=True, exist_ok=True)
    for name, params in {**BEDS, **HITS}.items():
        path = args.output / (name + '.wav')
        if not args.check:
            data = render(name, params)
            with wave.open(str(path), 'wb') as stream:
                stream.setparams((1, 2, RATE, 0, 'NONE', ''))
                stream.writeframes(data.tobytes())
        verify(path, params[0])


if __name__ == "__main__":
    main()
