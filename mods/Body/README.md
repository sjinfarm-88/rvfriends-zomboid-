# Body and characters

Who your character is: heritage, implants, armour and the character creator. Versions are on the [front page](../../README.md#our-mods).

## [RVF Body](RVFBody)

Our own Lua mod for bodies: anatomy slots kept on the server, four elf lineages as character-creation traits (genetics levels, a path at level 5, a drawback each, Reverie), 6 machine implants and 3 grown grafts in tiers, installed and removed by surgery and limited by body capacity, and a Body page plus an Implants and Genetics page (inside RVF UI's Health tab when it runs, else from the right-click menu). Limbs stay with The Only Cure+; it reads them and changes none of its files.

## [RVF Body Model](RVFBodyModel)

Our own player body, a ZombieBuddy jar mod with its source in `42/src`: men and women in five builds (Slim, Average, Athletic, Heavy, ElfSlender) on the game's own skeleton and texture layout, with a neck, shoulders and stance checked against measured people. Players only; zombies keep the game body. Clothes, armour, hair and hats are reshaped to the build while the game loads them (a sandbox option turns that off), each body has a bare-foot and a shoe-foot version, elf ears replace the human ear, and each player has a height. It reads each player's look from RVF Body; players who picked no body keep the game's, unless the sandbox option "New body for everyone" (off by default) gives them the Average one of their sex.

## [RVF Creator](RVFCreator)

Adds an Elf and implants button to the game's character creation: pick human, elf or half-elf heritage and the implants you start with, priced in the game's own trait points. Works beside the other creator mods. The full RVF creator is still there: switch it on in Options > Mods > RVF Creator.
