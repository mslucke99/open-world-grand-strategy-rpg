"""Inspect PCM16 masters or prepare a mono loop using only the Python standard library."""

import argparse
import array
import hashlib
import json
import math
import sys
import wave
from pathlib import Path


def read(path):
    with wave.open(str(path), 'rb') as source:
        if source.getsampwidth() != 2 or source.getcomptype() != 'NONE':
            raise ValueError('Expected uncompressed PCM16 WAV')
        rate, channels = source.getframerate(), source.getnchannels()
        raw = array.array('h', source.readframes(source.getnframes()))
    if sys.byteorder != 'little':
        raw.byteswap()
    mono = [sum(raw[i:i + channels]) / (32768.0 * channels) for i in range(0, len(raw), channels)]
    if not mono:
        raise ValueError('The WAV is empty')
    return mono, rate, channels


def db(value):
    return 20.0 * math.log10(max(value, 1e-12))


def measure(samples, rate):
    peak = max(abs(x) for x in samples)
    rms = math.sqrt(sum(x * x for x in samples) / len(samples))
    jump = max(abs(a - b) for a, b in zip(samples, samples[1:])) if len(samples) > 1 else 0.0
    return dict(seconds=len(samples) / rate, rate=rate, peak_db=db(peak), rms_db=db(rms),
                crest_db=db(peak) - db(rms), dc=sum(samples) / len(samples),
                onset_10pct_seconds=next((i / rate for i, x in enumerate(samples) if abs(x) >= peak * 0.1), None),
                clipped=sum(abs(x) >= 32767 / 32768 for x in samples),
                boundary_jump=abs(samples[-1] - samples[0]), largest_sample_jump=jump)


def prepare(samples, rate, overlap, rms_db, peak_db, highpass, loop=True):
    if loop and not 0 < overlap < len(samples) / rate / 2:
        raise ValueError('Overlap must be positive and shorter than half the recording')
    if not rms_db < 0 or not peak_db < 0 or not 0 <= highpass < rate / 2:
        raise ValueError('Invalid level or high-pass setting')
    dc = sum(samples) / len(samples)
    samples = [x - dc for x in samples]
    if highpass:
        alpha = math.exp(-2 * math.pi * highpass / rate)
        previous, last = samples[0], 0.0
        for i, x in enumerate(samples):
            last = alpha * (last + x - previous)
            previous = x
            samples[i] = last
    trim = 0
    if loop:
        count = round(overlap * rate)
        length = len(samples) - count
        output = samples[:length]
        for i in range(count):
            mix = i / count
            output[i] = samples[i] * math.sqrt(mix) + samples[length + i] * math.sqrt(1 - mix)
    else:
        peak = max(abs(x) for x in samples)
        first = next((i for i, x in enumerate(samples) if abs(x) >= peak * 0.1), 0)
        trim = max(0, first - round(0.012 * rate))
        output = samples[trim:]
        attack, tail = round(0.002 * rate), round(0.02 * rate)
        for i in range(min(attack, len(output))):
            output[i] *= i / attack
        for i in range(min(tail, len(output))):
            output[-1 - i] *= i / tail
    rms = math.sqrt(sum(x * x for x in output) / len(output))
    peak = max(abs(x) for x in output)
    if rms < 1e-12:
        raise ValueError('The recording is silent')
    gain = min(10 ** (rms_db / 20) / rms, 10 ** (peak_db / 20) / peak)
    return [x * gain for x in output], db(gain), trim / rate


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('input', type=Path)
    parser.add_argument('--output', type=Path)
    parser.add_argument('--overlap', type=float, default=1.0)
    parser.add_argument('--rms', type=float, default=-26.0)
    parser.add_argument('--peak', type=float, default=-6.0)
    parser.add_argument('--highpass', type=float, default=40.0)
    parser.add_argument('--report', type=Path)
    parser.add_argument('--oneshot', action='store_true')
    args = parser.parse_args()
    samples, rate, channels = read(args.input)
    result = dict(input_channels=channels, before=measure(samples, rate))
    if args.output:
        if args.input.resolve() == args.output.resolve():
            raise ValueError('Keep the source master and choose a separate output')
        samples, gain, trim = prepare(samples, rate, args.overlap, args.rms, args.peak, args.highpass, not args.oneshot)
        args.output.parent.mkdir(parents=True, exist_ok=True)
        data = array.array('h', (round(max(-1, min(1, x)) * 32767) for x in samples))
        if sys.byteorder != 'little':
            data.byteswap()
        with wave.open(str(args.output), 'wb') as output:
            output.setparams((1, 2, rate, 0, 'NONE', 'not compressed'))
            output.writeframes(data.tobytes())
        # Measure decoded exports to include quantisation and the actual boundary.
        decoded, actual_rate, _ = read(args.output)
        result.update(after=measure(decoded, actual_rate), gain_db=gain, trim_start_seconds=trim,
                      edits=dict(overlap=args.overlap if not args.oneshot else 0, rms=args.rms, peak=args.peak, highpass=args.highpass, loop=not args.oneshot),
                      sha256=hashlib.sha256(args.output.read_bytes()).hexdigest())
    if args.report:
        args.report.parent.mkdir(parents=True, exist_ok=True)
        args.report.write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
    print(json.dumps(result))


if __name__ == '__main__':
    main()
