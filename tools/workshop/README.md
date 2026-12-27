# Workshop packs

Our mods, sorted into packs that each work alone, and a tool that turns a pack into a folder the game can upload. It uploads nothing: that is always done by hand, in the game's own Workshop screen, by the owner of the mods.

```
python3 tools/workshop/pack.py check
python3 tools/workshop/pack.py build relief --out /path/to/Zomboid/Workshop
```

Add `--from FOLDER` once for each folder that holds mods of ours (the RV engine lives in another repository). Without it, only this repository's `mods` folder is read, so mods still in a pull request count as not found.

Add `--source MOD=FOLDER` when a mod's Java source lies outside the mod, as the engine's does: `build` copies that folder into the mod's `src`, without jars. Take jar and source from the same commit.

Add `--models FOLDER` for mods whose big models live in our RVF-Models repository: FOLDER is a copy of it. The tool takes the files that `installer/models/<Mod>.txt` names and says `FIX` when one is missing or isn't the version on that list.

`check` says `FIX` for what would break a lone download: a requirement or a Lua file from outside the pack, a jar without its source, Viewpoint used but not required, a description written for our friends, and any `todo` in `packs.json`. It says `look` where a mod mentions another of ours: usually a link that is only used when the other mod is there, which a person has to confirm.

`build` copies the mods of every pack that is ready. It adds the `common` folder the game wants (this repository can't hold an empty folder, and the friends app makes it for players), the poster, the preview picture and `workshop.txt` with the description. The upload starts as private.

- `packs.json`: which mods go in which pack, what they need from other authors, texts, tags and credits, and which files stay out (`leaveOut`, for test menus).
- `PERMISSIONS.txt`: what others may do with our mods (play and read freely, ask before reusing). It goes into every mod of a pack.
- `covers/`: one 256 x 256 cover per pack.

Mod ids never change here, because saves, mod lists and the friends app know them. Only the titles on the Workshop are new.
