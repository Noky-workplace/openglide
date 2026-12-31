namespace OpenGlide.Core;

/// <summary>
/// The same filter as <see cref="AudioMath.Resample"/>, for sound that arrives in pieces: 16 kHz mono while the owner still talks.
/// A result needs about 0.4 ms of sound after it, so the newest bit comes with the next piece or with <see cref="Flush"/>.
/// </summary>
public sealed class Resampler
{
    private const int Crossings = 16;
    private readonly long up, down;
    private readonly int reach;
    private readonly double cutoff, half;
    private readonly Dictionary<long, double[]> phases = new();
    private readonly List<float> kept = new();
    /// <summary>The place of kept[0] in the whole recording, the number of samples given out, and of samples taken in.</summary>
    private long start, made, taken;

    public int Rate { get; }

    public Resampler(int rate)
    {
        if (rate <= 0) throw new ArgumentOutOfRangeException(nameof(rate));
        Rate = rate;
        var g = AudioMath.Gcd(rate, AudioMath.SpeechRate);
        up = AudioMath.SpeechRate / g; down = rate / g;
        cutoff = Math.Min(1.0, (double)AudioMath.SpeechRate / rate) * 0.95;
        half = Crossings / cutoff;
        reach = (int)Math.Ceiling(half);
    }

    public float[] Add(ReadOnlySpan<float> more)
    {
        if (up == down) return more.ToArray();
        foreach (var v in more) kept.Add(v);
        taken += more.Length;
        return Make(taken - reach);
    }

    /// <summary>The last samples, when no more sound comes.</summary>
    public float[] Flush() => up == down ? Array.Empty<float>() : Make(taken);

    private float[] Make(long before)
    {
        var output = new List<float>();
        while (true)
        {
            long whole = made * down / up, phase = made * down % up;
            if (whole >= before) break;
            if (!phases.TryGetValue(phase, out var w))
            {
                w = new double[2 * reach + 1];
                for (var t = 0; t < w.Length; t++) w[t] = AudioMath.Weight(t - reach - (double)phase / up, cutoff, half);
                if (phases.Count < 4096) phases[phase] = w;
            }
            double sum = 0, weight = 0;
            for (var t = 0; t < w.Length; t++)
            {
                var k = whole - reach + t;
                if (k < start || k >= taken) continue;
                sum += kept[(int)(k - start)] * w[t]; weight += w[t];
            }
            output.Add(weight > 1e-9 ? (float)(sum / weight) : 0f);
            made++;
        }
        var need = made * down / up - reach;
        if (need > start) { kept.RemoveRange(0, (int)Math.Min(need - start, kept.Count)); start = need; }
        return output.ToArray();
    }
}
