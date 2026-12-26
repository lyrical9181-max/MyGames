using System;
using System.Globalization;
using System.Text;
using HeyLoser;

public static class Program
{
    public static int Main(string[] args)
    {
        int seed0 = 1, count = 200;
        if (args.Length > 0) int.TryParse(args[0], out seed0);
        if (args.Length > 1) int.TryParse(args[1], out count);
        RacerData[] racers = RacerCatalog.All;
        var sb = new StringBuilder();
        sb.Append("{\"races\":[");
        for (int k = 0; k < count; k++)
        {
            int seed = seed0 + k;
            RaceSimulation sim = RaceSimulator.Simulate(racers, seed);
            if (k > 0) sb.Append(",");
            sb.Append("{\"seed\":").Append(seed);
            sb.Append(",\"finishOrder\":[");
            for (int i = 0; i < sim.finishOrder.Length; i++) { if (i > 0) sb.Append(","); sb.Append(sim.finishOrder[i]); }
            sb.Append("],\"finishTimes\":[");
            for (int i = 0; i < sim.finishTimes.Length; i++) { if (i > 0) sb.Append(","); sb.Append(sim.finishTimes[i].ToString("R", CultureInfo.InvariantCulture)); }
            sb.Append("],\"duration\":").Append(sim.duration.ToString("R", CultureInfo.InvariantCulture));
            sb.Append(",\"events\":[");
            for (int i = 0; i < sim.events.Length; i++)
            {
                RaceEvent e = sim.events[i];
                if (i > 0) sb.Append(",");
                sb.Append("{\"t\":").Append(e.time.ToString("R", CultureInfo.InvariantCulture));
                sb.Append(",\"d\":").Append(e.duration.ToString("R", CultureInfo.InvariantCulture));
                sb.Append(",\"r\":").Append(e.racerIndex);
                sb.Append(",\"k\":").Append(e.kind == RaceEventKind.Ultimate ? 1 : 0);
                sb.Append(",\"code\":\"").Append(e.code).Append("\"");
                sb.Append(",\"m\":").Append(e.speedMultiplier.ToString("R", CultureInfo.InvariantCulture));
                sb.Append(",\"tp\":").Append(e.targetPasses);
                sb.Append(",\"p\":").Append(e.passes);
                sb.Append("}");
            }
            sb.Append("],\"samples\":[");
            for (int i = 0; i < sim.samples.Length; i++)
            {
                if (i > 0) sb.Append(",");
                sb.Append("[");
                float[] row = sim.samples[i];
                for (int s = 0; s < row.Length; s += 6) { if (s > 0) sb.Append(","); sb.Append(row[s].ToString("0.###", CultureInfo.InvariantCulture)); }
                sb.Append("]");
            }
            sb.Append("]}");
        }
        sb.Append("]}");
        Console.WriteLine(sb.ToString());
        return 0;
    }
}
