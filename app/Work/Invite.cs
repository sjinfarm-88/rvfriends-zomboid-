using System.Net;
using System.Net.Sockets;

namespace RVFriends.Work;

static class Invite
{
    const string Letters = "0123456789ABCDEFGHJKMNPQRSTVWXYZ";
    const int UsualPort = 16261, ShortLength = 8, LongLength = 12;

    public static string Make(string addressAndPort)
    {
        var parts = (addressAndPort ?? "").Trim().Split(':');
        var port = UsualPort;
        if (parts.Length > 2 || !Regex.IsMatch(parts[0], @"^\d{1,3}(\.\d{1,3}){3}$") || !IPAddress.TryParse(parts[0], out var address) || address.AddressFamily != AddressFamily.InterNetwork) return null;
        if (parts.Length == 2 && !(int.TryParse(parts[1], out port) && port is > 0 and <= 65535)) return null;
        var bytes = address.GetAddressBytes().ToList();
        if (port != UsualPort) { bytes.Add((byte)(port >> 8)); bytes.Add((byte)port); }
        return Write(bytes);
    }

    static string Write(List<byte> bytes)
    {
        var length = bytes.Count == 4 ? ShortLength : LongLength;
        var bits = WithCheck(bytes, length * 5 - bytes.Count * 8);
        var code = "";
        for (var i = length - 1; i >= 0; i--) code += Letters[(int)(bits >> i * 5 & 31)];
        return "RVF-" + string.Join("-", Regex.Matches(code, ".{4}").Cast<Match>().Select(m => m.Value));
    }

    // CRC-8 or CRC-12 behind the address: it catches every single wrong letter.
    static ulong WithCheck(List<byte> bytes, int checkBits)
    {
        var polynomial = checkBits == 8 ? 0x107UL : 0x180FUL;
        var address = bytes.Aggregate(0UL, (sum, b) => sum << 8 | b) << checkBits;
        var rest = address ^ 0x5AUL << checkBits;
        for (var bit = bytes.Count * 8 + checkBits - 1; bit >= checkBits; bit--)
            if ((rest >> bit & 1) == 1) rest ^= polynomial << bit - checkBits;
        return address | rest;
    }

    public static string Address(string code)
    {
        var text = Regex.Replace((code ?? "").ToUpperInvariant(), "[^0-9A-Z]", "");
        if (text.StartsWith("RVF") && text.Length is ShortLength + 3 or LongLength + 3) text = text.Substring(3);
        text = text.Replace('O', '0').Replace('I', '1').Replace('L', '1');
        if (text.Length != ShortLength && text.Length != LongLength || text.Any(c => Letters.IndexOf(c) < 0)) return null;
        var bits = text.Aggregate(0UL, (sum, c) => sum << 5 | (uint)Letters.IndexOf(c));
        var count = text.Length == ShortLength ? 4 : 6;
        bits >>= text.Length * 5 - count * 8;
        var bytes = Enumerable.Range(0, count).Select(i => (byte)(bits >> (count - 1 - i) * 8)).ToList();
        if (Regex.Replace(Write(bytes), "^RVF|-", "") != text) return null;
        var port = count == 6 ? bytes[4] << 8 | bytes[5] : UsualPort;
        return $"{string.Join(".", bytes.Take(4))}:{port}";
    }
}
