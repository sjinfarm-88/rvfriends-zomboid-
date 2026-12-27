# RVF Body Model, part by part

What each part of the body mod does and which facts about the game it rests on. The code itself carries no comments (see [CHECKS.md](CHECKS.md)); a name in `code` is a function, field or class in that file.

## Ears.lua

- `coversHair`: a balaclava sits in the mask slot; the game calls whatever covers the hair a hat
- `pieceFor`: A head brings its own ears, so a player wears either a head or a pair of ear pieces.

## Choice.lua

- `heightIn`: rec is the player's record from RVF Body; the answer is in percent.
- `markBody`: An unseen piece names body, height and elven tone, which the game doesn't save with a dead player; nil takes it off. True when something changed.
- `wornTone`: The elven tone a dressed character is drawn in, or nil.

## HairStyles.lua

- `fitsOwnHair`: Our hair is made for the size of our own heads.
- `ownHair`: Every style of ours somebody can choose, without the versions for under a hat.

## Heads.lua

- `TONE_COLOURS`: Red, green and blue at the neck of every elven tone that is painted. A tone that is missing here is drawn as the game's nearest skin.
- `HEADS`: "default" lists the peoples who get this head when nothing was picked; without a match the first head with their kind of ears.
- `elvenTone`: The elven tone from the creator and its place among an elven head's pictures, which start with the game's five skins.
- `headFor`: painted: the player chose a drawn or photo face, which only shows on the body's own head. A head they picked themselves still wins.
- `wearPiece`: Puts one head or pair of ears on in the player's skin tone and takes any other off; nil takes all off. True when something changed.

## Affine.java

- `multiply`: a * b for 3x4 matrices whose last row is 0 0 0 1.
- `inverseTimes`: inverse(a) * b as a full 4x4, row by row.

## BackSheet.java

- How far something stands out behind the trunk of a body in its bind pose, cell by cell. Long hair lies on it.
- `sheets`: The game keeps a mesh's first bone matrix for as long as the mesh, so it leads from the mesh to its sheet.
- `worn`: What a garment on our body stands out, without its sleeves, and only the part from a height on when the rest swings.
- `spread`: Grows by one cell all round, so that a rim does not cut into the hair; true while something is still empty.
- `lift`: How far a point at x, y has to move to lie this far outside; false when it does or when nothing is there.

## Bodies.java

- How a body with all its limbs was loaded, to load it again with a cut.
- `complete`: False while the version of this body that goes with the worn head, ears and limbs is still loading.
- `cut`: Starts loading the cut body when it is asked for the first time.
- `withHead`: Without its own head while one of our heads is worn, or with its ears folded away under elf ears.
- `head`: One of our heads goes on the wearer's neck. It stays away from bodies it does not fit and from under closed helmets.

## Carried.java

- Where somebody stands inside our driving coach. Its miles are not their own steps. Without the coach's mod nobody is carried.
- `by`: The coach that carries them, or null. Fills in their place aboard, in tiles along the coach and to its side, and the coach's heading.

## Clearance.java

- Pushes a garment out of the visible skin, in the bind pose and as it hangs in the standing pose.
- `HAIR_GAP`: Hair has large flat faces, and our heads differ from each other by a millimetre at the crown.
- `run`: g: bind positions, moved in place. p: where the garment sits on the game's body. share: how much of a point's weight our body carries. stand: each point's blend into the standing pose. onShoulders: a neck or shoulder piece.
- `shows`: 1 for a spot that shows on the game's body, 0 for one that its maker sank into it.
- `mayStay`: How deep a spot may stay in our skin: any depth if it is sunk on the game's body, less the more of it shows there.
- `over`: How high a point stands over the skin below it, and which way that skin faces.
- `nowNeeded`: An arm that hangs down has left the plate it was next to in the bind pose; only the skin that is nearest now can press on it.
- `need`: A spot too deep to come out at all does not drag the rest of the plate with it, nor on a shoulder piece does a long face through a round shoulder. The long faces of trousers and sleeves have to rise, or the skin shows through them.
- `claim`: A rim inside the arm stays there, instead of coming out through the armpit when that is nearer than its own side.
- Signed distance of a spot from its nearest skin points, and the blended normal there.
- `shown`: How much of the skin around the spot is drawn, 0 to 1.
- `openFaces`: Leaves out the discs that close a waistband, hem or cuff. They cut through the body and never show, so they must not push the edge out.
- `copiesOf`: For each point, the first ok point at exactly the same raw position.

## Cuts.java

- `text`: What stands in the name of a mesh that is cut, bones in order, so that the same cuts always have the same name.
- `leaveOut`: Collapses the triangles past each cut and draws the last ring onto the cut, so the edge is straight. The skirt sheets, keep, stay whole.

## Drape.java

- The outside of a swinging cloak as it hangs now, seen from the bind pose of the trunk: long hair lies on it and follows it.
- `at`: At a part of the frame. follow: how much of its own way hair near the cloak gives up for the cloak's in this step.
- `takeAlong`: Hair up to this far above the cloak moves along with it instead of being tossed up.

## ElfEars.java

- A body worn with elf ears folds its own ears away, under the skin of the elf ear piece.
- `fold`: Moves the matching vertices in raw and returns how many; they keep their normals, so the skin around the ear shades as before.

## FingerParts.java

- The game's hand is a mitten and ours has free fingers, so a glove's finger plates and tubes each move as one piece and keep their shape.
- `keepWhole`: p are the points on the game's body, g where they follow our skin to; first names one point for all that touch.
- `keepGloves`: A glove that hides the whole hand need not follow it: from the wrist on it moves as one piece and bends as its maker meant. Returns how much each point does so, 0 to 1.
- `pieces`: One number for all points that faces or touching copies join.

## GameSkin.java

- keep: how much of each dot is more than the game's skin.
- `nearest`: The skin that most of the picture's dots are taken from, null when hardly any are.

## GarmentLoad.java

- `changed`: Makes the change the tag asks for and says what was done.
- `turned`: Directions through the turning part of m, each brought back to length 1.
- A mesh with bone weights as the game has read it, in plain arrays.
- `SuppressWarnings`: Adds the swinging bones to the mesh's own skeleton; the game sizes the mesh's bone list by it.

## GarmentRig.java

- Where the garment's own rig places each of our bones, for garments that were bound in another pose than our body.
- `main`: The bone that carries most of the garment, or -1. A bone the garment never used is placed like this one.

## Garments.java

- `AS_MADE`: Set beside the hidden parts, which use the low 16 bits, and Hair.HAIR: made for this body, so it is not fitted.
- `tagOnHead`: For a piece that has a shape of its own for the head that is worn.
- `tagChanged`: The same mesh with a change made while it loads, or null when this body has no data for that change.
- `tagCut`: A body that ends where a limb is replaced, with or without another change.
- `tagGone`: The mesh with nothing to see in it.
- `beside`: A body's file in one of the other folders of our data.
- What is done to a mesh of our own while it loads.
- `head`: Our separate head, only for a piece with a shape of its own for heads.
- `ownMesh`: Changed as the tag says, not fitted.
- `fits`: True for clothes that are fitted to one of our bodies while they load.
- `onOurBody`: The same points on our body in the bind pose, only for a garment with bone weights of its own.
- `fitSkinned`: snug: how a piece of armour is drawn in towards our body, or null.
- `onShoulders`: Neck pieces, shoulder plates and scarves: hardly any of them lies below the chest.
- `together`: Points that touch in the file share the mean of their moves, so a hood stays on its cloak.
- `onlyOnTheHead`: Hair, beards and masks that hang on the head bone alone keep their shape and their weights, like hats.
- `onBody`: Where the garment sits on the game's body in the bind pose, or null with the reason to leave it alone in r.
- `solve`: Back to the file's own space, or null when a point has no valid position.
- `follow`: Cloth moves with the skin it lies on. Cloth that hangs well clear of the skin goes with both legs, so a skirt's halves stay together.
- `eitherLeg`: Each bone's own number; a right leg bone has its left twin's.
- `standing`: Our skin points and normals in the standing pose.
- `gameStanding`: The same for the game's own skin.

## Hair.java

- Long hair rides on the skull, falls straight below it at its own length and keeps its own bones; with our skin's it spread over the arms like a cape.
- `onTheGamesBody`: Our hair is made for our heads. Somebody with the game's body shows the game's style that comes closest; null where nothing changes.
- `madeAgain`: Our own version of one of the game's cuts, by the name its mesh and its picture share; null where the game's stays.

## HairBed.java

- Keeps long hair outside of the clothes its wearer has on: every point looks up, in the bind pose of the trunk, how far cloth stands out below it.
- `HairBed`: skin: hair that is combed onto the back lies no higher on clothes than it does on this; null for a tail, which lies on them with its whole thickness and does not follow the cloak.
- `frame`: Once a frame: the clothes and the swinging cloak, or null for none, and how the body stands now.

## HardItem.java

- Fits hats, watches, plates and other items carried by one bone. They keep their shape and only bend where they lie on the skin.
- `fit`: p: where the item sits on the game's body. g: where our skin carries each point, changed in place to the final fit.
- `stiffen`: The item turns, scales and shifts as one piece; the parts near the skin also follow its shape, except for loose points. Returns the move of the whole piece.
- `clear`: Pushes the item out of the visible skin. Every spot on a face asks its corners to move, and neighbours move together.
- `careAt`: 0 for a spot that lies deep under the game's skin, where nobody sees it.
- `ask`: False when this spot needs no room. How much it counts is looked up once, and only for spots that need room.
- `spread`: Lets each point move at least as far as its close neighbours do, so straps and rims stay straight. False when nothing has to move.

## HeadLift.java

- `angle`: The face looks along the bone's third axis and the first one runs up through the crown. A head that lies or looks up stays as it is.

## Heads.java

- A head of its own, worn as a body visual. The body leaves its own head out, and the head's neck follows the wearer's.
- The wearer's own head points, and how the neck around the join differs from the one heads are built on.
- `skin`: Six numbers each: where the point was, how far it moved.
- `wornOn`: The name of the head without its prefix, such as F_HighElf or F_HighElf_Tucked, or null.
- `covered`: True when something worn, such as a closed helmet, hides the whole head.
- `covered`: The preview's own getItemVisuals answers nothing, so its field is read.
- `leaveOut`: Collapses the triangles of the body's own head and returns how many. p: points in the bind pose.
- `toNeck`: Brings a head's neck onto the wearer's: full at the join, nothing from 46 mm above it. p and n change in place.
- `openJoins`: How many places on the wearer's neck ring no point of the head reaches.
- `turn`: Turns each normal as far as the surface under it has turned. A point without one gets the surface's own.
- `facing`: Which way the surface faces at each place, 0 where two sides cancel out, as on a sheet drawn from both sides.

## Heights.java

- `lay`: The game draws many dead with one and the same model, so a height must not stay behind for the next.

## Masks.java

- `headWorn`: Our separate head on whoever is being dressed, or null.

## Neighbours.java

- Plates, straps and relief keep their form: every point moves and bends as its neighbourhood does, instead of going its own way.
- `bound`: 1 for a point that follows its neighbourhood, down to 0 on the fingers, which stand too close together.
- `start`: near[start[v]] to near[start[v + 1]] are the spots around point v.
- `of`: p: where the garment sits on the game's body. Null when out of time.
- `spots`: One spot for all points of a small cell that hang on the same bone.
- `keepShape`: g: where each point was carried to. It turns, scales and shifts as its neighbourhood does.
- `average`: Gives each point the mean of its neighbourhood, for a list with width numbers for each point.

## OwnFit.java

- A mesh can bring its own shape for each of our bodies and heads, in a .fits file beside it. Then it is worn exactly as it was made.
- `fitsHeads`: True for a mesh with shapes of its own for some of our heads.
- `wanted`: The shape for the head that is worn, with its ears back or as they are, else the one for the body.
- `read`: head: our separate head that is worn, or null. Null when there is no such file for this mesh, or neither head nor body is in it.
- `apply`: Moves the points in raw. The game may turn a file's z round while it reads it. Says what is wrong and moves nothing when a point is not in the list.

## PointGrid.java

- `sorted`: The points in the order of items, so that a search reads memory in one run.
- `inside`: How far a point sits, along one axis, inside the block of cells that the rings before this one covered.
- `nearest`: As above, but finds nothing when no point lies within close.
- `gap`: The least distance along one axis from a point to cell i.

## Shoulders.java

- Clothes that replace the chest or the arms rest on the shoulders, instead of standing off them like pads.
- `rest`: Where the skin below faces up, takes away most of the air above EASE. Outer layers stay outside inner ones.

## Similarity.java

- The turn, single scale and shift that carry one set of points closest to another (Horn 1987, unit quaternions).
- `between`: Points are weighted by weight + floor. Returns a 3x4 matrix, row by row.
- `largest`: Largest eigenvalue of a symmetric 4x4 matrix by Jacobi rotations; its unit eigenvector goes to vector.

## SkeletonSwap.java

- `LONGEST_WAIT_MS`: A new body may have to wait for the render thread, which must not wait here for long.

## SkinWeights.java

- Garment points near our skin bend with it. What rides on the head alone stays there: first person hides the head by that bone.
- `ALIEN`: Skin that hangs on other bones than the garment point is another limb: below ALIEN it is not followed, from KIN on fully.
- `apply`: Returns how many points changed, or -1 when out of time. A bone the garment never used gets its main bone's offset.
- `roundTheNeck`: Our neck is longer than the game's, so cloth that hangs on the head there can lie on skin that goes with the chest. neck: its own bone first.
- `heaviest`: The four largest entries and their weights, scaled to a sum of 1.

## Skins.java

- Skin pictures made for our bodies. The game's own skin number picks the tone, so saves and servers keep the game's names.
- `forBody`: Our picture for this body in its elven tone or that of the game's skin, or the game's skin when we have none.

## SkirtPanels.java

- The two sheets between the legs that painted skirts lie on. They span the hollow between the thighs and would stand out of a coat, so what a coat covers stays empty.
- `AROUND`: A coat covers a point only with these places beside it, as its hem swings more than its sides. A point that touches the coat or stands out of it is left out at once.
- `on`: Which of these points of the body, in the bind pose, are on a sheet.
- `remember`: Called while a garment loads. mesh: its path with our tag; p: its points on our body in the bind pose.
- `coveredBy`: Where a garment covers the sheets, in the skin's layout; null when it covers nothing.

## SmallerCopies.java

- `lookAgain`: Viewpoint remembers for every picture whether it has smaller copies, from the first time it draws it.

## Snug.java

- Draws armour in towards our body, which is thinner than the game's. One rule for all pieces keeps the layers in order; snug.txt says which.
- `draw`: g: the garment on our body in the bind pose, moved in place. False when out of time.
- `skinUnder`: The skin under a point: near it, on the bones it moves with, and not on the head.

## Spread.java

- A push takes the points around it along: less the further away they are, and less the further out they already stand, so that layers worn over each other draw closer and never change places.
- `run`: wish: how far each point itself has to go. out: how far it goes, once it follows the points around it too.

## StainPainter.java

- Paints blood, dirt, stubble and make-up onto a finished skin picture, with outlines as sharp as that picture, and cleans up the edges of painted clothes. Render thread only.
- `FACE_SPOTS`: Forehead, both cheeks, nose and chin in the game's skin layout.
- One body part's share of the blood or dirt. mask: texture id.
- What happens to a picture's outline on the way. The numbers go to the shader.
- One picture. map: where it goes when it has a layout of its own, null for the game's layout.
- Everything on one skin. Texture ids; 0 where there is none.
- `ready`: False when this graphics driver does not take our shaders.
- `lastError`: The latest graphics error, with all of them cleared. The game leaves some of its own behind.
- What a picture in the game's layout has for a mesh: nothing, some marks, or a complete face with its own eyes and nose.
- A picture read back from the graphics card.
- `apart`: How far a dot of another picture is from the colour here at the same place, by its worst channel.
- `cloth`: Draws a garment's picture larger, with clean edges. Texture ids; size: of the target; underCoat: what a coat hides of the skirt panels, or null.
- `cover`: Joins all parts into one picture of how much lies where: blood in red, dirt in green.
- `stain`: Each texel is painted once. The shifted rounds only fill the rim outside the triangles, so no clean line shows along a seam.
- `columns`: Seven columns of two bytes for each corner: place in our picture, place in the game's layout, place in space in 0.1 mm.

## StainShaders.java

- `COVER`: The same sum as the game's own blood: the picture's outline times the part's mask, cut off by the amount.
- `CLOTH`: A garment's picture drawn larger, its outline along the middle line through the picture's steps. Straps of one texel keep their width, sheer cloth stays sheer.

## Stains.java

- `compile`: Our heads have their own eyes and brows, so the creator's drawn ones stay off them.
- `compile`: Lines, freckles, make-up: the creator has them once in the game's layout and once more in the layout that all our heads share.
- The game keeps what it is about to paint in private fields.
- `giveBack`: The game puts the clean picture back on a head without freeing the painted one.
- A garment that is painted on the skin. skin: texture id of the clean skin; underCoat: what the coats over a skirt hide of its panels, or null.
- `onOurSkin`: What the game is about to paint on our own skin, null for an item with its own mesh or on a skin that isn't ours.
- Something the game paints on our own skin that may be a face, with the graphics number of its picture.
- `underCoat`: The game lists the outermost piece first.
- `pictureOnItsWay`: The game calls a picture ready as soon as it has read the file. The graphics card gets it, and gives it a number, a frame later.
- `redrawnOnItsWay`: The game only asks for the pictures it knows of, so this also asks for the ones that take their place on our heads.
- `redrawn`: The picture that takes this one's place on our heads, null when there is none.

## StandOff.java

- Gives a garment back the air it has over the game's skin. Our shoulder blades and hips are rounder, and what only follows them sinks in. What stands further off keeps its place, or a breastplate would rise past the shoulder plates over it.

## Swing.java

- A hanging sheet or tail that swings: a grid of points hung from the body, solved in small steps, read back as bones. Lengths in body units, y up.
- What one piece is made of. Points are row by row, row 0 hangs on the body.
- `rest`: In the mesh, and the same points as the body carries them at rest, which differs on a build that widens its bones.
- `inward`: How far the mesh reaches in from each point towards the body, and out from it.
- `pastBoneRow`: 0 on this row with bones, 1 on the next.
- A rounded cone between two places on the body; room is the least that cloth keeps from it, for the clothes worn there; sewn, where set, is each point's own.
- `bundle`: Keeps every point this part of its own distance from where the piece hangs: a tied bundle of hair does not crumple.
- `inner`: Calms the movement against the wearer, where damping calms it against the ground and so works like wind.
- `bed`: The clothes a head of hair lies on, for hair alone.
- `shorten`: Brings a stretched thread back to length without giving it speed.
- `seenFrom`: The wearer went from the ground to a floor that travels, or back: the same cloth around the same body, told from the new place.
- `elsewhere`: The wearer is somewhere else altogether: the cloth hangs anew at the next step.
- `step`: bones: rest place to posed place, 12 numbers each, by rows; root: x, y, z and turn of the whole body; wind may be null.
- `still`: Hangs the cloth where its bones hold it, without any swing.
- `snap`: Nobody turns or travels faster than this: the game sets a wearer down facing another way within one frame, and the cloth goes along with what is beyond.
- `carry`: Takes part of the body's own travel and turn along, so a sudden start or turn does not whip the cloth.
- `foldsBelow`: How far the folds hang below a point as the sheet lies now: nothing upright, their whole depth flat on the ground.
- `limbsAt`: Every limb's start, direction and squared length at this part of the frame.
- `frame`: How grid point (c, r) sits in the given points, as an axis frame: down, across and out, then the place.
- `read`: Rest place to swung place in the body's own space, 12 numbers per bone.
- `untwist`: A tail is a rope: its sides keep their place round the middle and turn no further than it bends, however the three threads have wound round each other.
- `closer`: Shifts the bones so that the mesh they carry also passes through the points between them. The hung row stays where the body holds it.
- `carried`: Where the swung bones carry what lies this far outside of a grid point.
- `drawOn`: Draws the outside of the sheet as it hangs, as seen from the bind pose of the trunk. After read.

## SwingKind.java

- Which meshes swing, and how: one line per mesh in swing.txt.
- `boneRows`: The rows of the grid that have bones, closer together where the piece bends most.
- `pin`: In body units: hangs free below pin and further back than behind (the hair on the skull stays), with room for what is worn below.

## SwingLimbs.java

- What swinging cloth may not pass through: rounded cones measured on the skin of one of our bodies. All our bodies share the game's joints.
- `of`: Armour makes the trunk thicker, but hardly the arms and shins. Deep folds need more room behind the body, or what is worn below shows in them.
- `asCombed`: Hair lies as close to the neck and the shoulders as it was combed, never closer.
- `asSewn`: Every point of a cloak may lie as close to the trunk as it was sewn, so standing still it falls the way it was cut.
- `edge`: The skin's largest (way 1) or smallest (way -1) z in a patch, all in millimetres.
- `hollowOfTheBack`: Clothes go straight over the small of the back.

## SwingPiece.java

- One loaded mesh with bones of its own for the part that swings. The mesh's bone names lead back to it.
- `MOST_BONES`: The most bones the game's shaders hold for one mesh.
- `toBind`: From the mesh file's own space to the bind pose.
- `fromBind`: Out of the bind pose into the bone's own space, widened as Girth does.
- `bed`: For hair, what keeps it outside of the clothes; null for a cloak.
- `hang`: Lets the loose part of a fitted mesh swing. g holds its points on our body in the bind pose, offsets lead from the file's space to each mesh bone.
- `write`: Writes a swung place of new bone k into the game's matrix, taller or smaller with the wearer.

## SwingRig.java

- Lays the swinging grid into a mesh that hangs down the back, and shares the mesh out to the grid's bones.
- `bones`: Per vertex four bones and shares; bones from the first new one on are the swinging ones.
- `swings`: The vertices whose bones have changed.
- `sheet`: A sheet hanging behind the body. Only what the back bones carry below pin is let go.
- `loose`: How much of each vertex is carried by the back and not by an arm or the head.
- `folds`: How far the folds reach in towards the body from the grid that stands for them.
- `mix`: In the seam the two strongest body bones share the vertex with the two bones of the hung row.

## Swinging.java

- How lively cloth is. Off: it hangs from its bones as if it were stiff. Heavier cloth falls back sooner after a heel has kicked it up.
- `set`: A tail of hair is thin and heavy: hardly any air, and it settles sooner. A plait is rope: the air of a run barely lifts it.
- `hairBones`: How many swinging bones of a mesh carry hair, which goes with the head when a player sees with their own eyes.
- `clothes`: What the hair lies on: every garment drawn until just before the hair was last drawn.
- `hanging`: A cloak as it hangs now, for the hair above it.
- `place`: Where the whole body stands and which way it faces, aboard our coach seen from inside it; false for somebody who only moves within a seat or a picture.
- `frame`: The game's own time for this frame, which is what the wearer moved by. After a pause in drawing, the time that really went by.

## Tones.java

- What each colour of the picture becomes in one tone: a cube of colours for every box of the picture, a later box over an earlier one.
- `paint`: Every box starts from the colours of the file, so the boxes are set aside before the first one is painted.
- The part of a picture's memory that a box covers.

## Trunk.java

- The way back from a posed trunk to its bind pose, blended from hip to chest by height as the skin of the back is.
- `back`: posed: each bone's way from the bind pose to where it is, 12 numbers by rows.

## WorkClock.java

- Counts only the time this thread really works. A loader thread that waits for a busy computer must not lose its piece of clothing for it.
