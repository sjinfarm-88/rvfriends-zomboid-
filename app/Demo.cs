namespace RVFriends;

// Preview screens with made-up numbers: they read and change nothing on the PC.
static class Demo
{
    public static readonly string[] Names =
    {
        "welcome", "install", "models", "modelsleft", "update", "ready", "hosthome", "readynotes", "readylast", "cantjoin", "endmod", "endmemory", "endcrash", "endunknown", "endcharacter", "start", "inworld", "checking", "steam", "later", "nogame", "gameopen", "noopen",
        "offline", "nointernet", "problem", "askundo", "undone", "mods", "news", "help", "settings", "graphics", "hosting",
        "hostfine", "hostlooking", "hostchecks", "hostmore", "hostopen", "hoststart", "hosttests", "hoststeam", "hostloader",
        "hostnews", "hostguests", "hosttries", "hostsign", "hostguestsign", "hostrestart", "hostslow", "hostsaves", "hoststuck", "hostnosave", "hostworld", "hostworldopen", "hostgoback", "hostgoesback", "hostwentback", "hostkeptworld",
    };

    public static bool On, IsHost;
    public static string LastGame = "";
    public const string Version = "2026.12.23.1", InviteCode = "RVF-SC07-21R3";

    public static readonly Work.JoinCheck Join = new()
    {
        Total = 512,
        Wrong =
        {
            new() { Title = "Viewpoint 3D Basebuilding", IsMissing = true, Bytes = 21 << 20 },
            new() { Title = "Viewpoint KI5 Materials", IsMissing = true, Bytes = 9 << 20 },
            new() { Title = "Texture Fix (Viewpoint)", IsMissing = true, Bytes = 4 << 20 },
            new() { Title = "KI5 Disappearing Panels Fix", IsMissing = true, Bytes = 2 << 20 },
            new() { Title = "Viewpoint Thicker Walls", IsMissing = true, Bytes = 2 << 20 },
            new() { Title = "Clip Space", Bytes = 1 << 20, Updated = new DateTime(2026, 12, 28) },
            new() { Title = "Guns of Marz", Bytes = 3 << 20, Updated = new DateTime(2026, 12, 27) },
        },
    };

    public const string ChangeNotes = @"2026.12.23.1  RVF Radial 1.2.2: every vehicle action is on the wheel
  - You need this update to join: our mods changed, so server and players must have the same versions
  - The tour coach's own actions come first: step aboard, the door, seats, beds and more
  - Standing inside the coach shows them too
2026.12.22.1  RVF Body 1.9.0: elven boots, gauntlets and gorget
  - You need this update to join: our mods changed, so server and players must have the same versions
  - A full elven set now covers the whole body
  - Some zombies carry an implant you can cut out
2026.12.21.6  RVF UI 1.9.4: one settings window for the HUD
  - Moodles, XP feed, compass strip and warning arcs each get a page
";

    public const string Mods = @"{""sections"":[
{""id"":""Body"",""mods"":[{""id"":""RVFBody"",""name"":""RVF Body"",""version"":""1.9.0"",""what"":""Elf and half-elf heritage, implants and surgery, elven arms and armour""},{""id"":""RVFCreator"",""name"":""RVF Creator"",""version"":""2.6.0"",""what"":""Heritage and starting implants on the character creation screen""}]},
{""id"":""Interface"",""mods"":[{""id"":""RVFUI"",""name"":""RVF UI"",""version"":""1.10.0"",""what"":""Skills, Health and Map notes tabs, minimap, compass, moodles and other HUD pieces""},{""id"":""RVFRadial"",""name"":""RVF Radial"",""version"":""1.2.2"",""what"":""A radial menu on Caps Lock with every right-click action""}]},
{""id"":""Vehicles"",""mods"":[{""id"":""RVFDrivingView"",""name"":""RVF Driving View"",""version"":""1.0.3"",""what"":""See-through trailers, seat height and a look-back key""},{""id"":""RVFWiperMenu"",""name"":""RVF Wiper Menu"",""version"":""1.0.1"",""what"":""Windshield wipers and washer on the vehicle menu (V)""}]},
{""id"":""Weapons"",""mods"":[{""id"":""RVFMarz"",""name"":""RVF Marz"",""version"":""1.6.1"",""what"":""Brings every other mod's guns up to the Guns of Marz standard""}]}]}";
}
