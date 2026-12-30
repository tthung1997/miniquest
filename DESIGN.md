# Miniquest — Design Document (v0.1)

Status: agreed in session on 2026-07-27. Art direction (sections 5.6 and 9)
revised on 2026-09-28 to match the hero assets already drawn. Run structure,
difficulty and rewards (sections 3, 4, 6.3, 6.5, 6.6) revised on 2026-10-10:
fixed-length runs with a win, a level-shifted ramp, and banked rewards. The
arena's roster, elite, threat indicators, accessories, crits and drops (sections
5.6, 6.2 to 6.5) completed on 2026-11-01.

## 1. Concept

A persistent hero, built up over many short run-based quests. Quests are the
action layer; the hub is the build layer. You never lose the hero — you lose the
run, bank what you collected, and spend it on making the next run go further.

Reference points: Vampire Survivors / Brotato for the run, MapleStory for the
hero, class advancement and visible gear.

## 2. Pillars

1. **The hero is the save.** Runs are disposable; the hero is permanent.
2. **Difficulty lives inside the run, never outside it.** No difficulty tier to
   pick. The one thing that shapes a run's difficulty is the hero's level, and it
   only shifts where the run's ramp begins (section 4).
3. **Your gear is visible on your character.** Equipment is a visual reward, not
   just a stat line.
4. **Stats drive everything.** Class restrictions are emergent, never hardcoded.

## 3. Core loop

```
Hub (hero + buttons)
  → pick a quest
  → arena run (3 min, ends in a win, a death or a retreat)
  → collect exp / gold / item drops during the run
  → return to hub, spend, equip, advance class
  → repeat
```

## 4. Difficulty model

**Every run lasts the same time and ramps on a timer, along one curve shared by
every hero.** The hero's level only decides *where on that curve the run begins*.

A level 1 hero starts at the curve's first second. A higher-level hero starts
further along it, so it skips the trivial opening instead of idling through it.
Every run is the same length at every level (3:00, section 6.3), so a strong hero
still gets the whole run; it just meets denser, tougher enemies from the first
seconds and meets the lethal end of the curve at the finish line.

```
ramp start = min(START_CAP, START_PER_LEVEL × (level − 1))
run covers   ramp start → ramp start + 3:00
```

Starting values: START_PER_LEVEL 5 s, START_CAP 120 s (reached at level 25). Both
are placeholders, to be tuned by play. They live in the quest's `QuestData`
(`resources/quests/meadow_run.tres`) along with the ramp itself, so the ramp is
one file per quest.

The ramp is a few values that rise linearly from the start of the ramp (0:00) to
its end (START_CAP + 3:00 = 5:00): the seconds between spawns (1.2 s to 0.3 s),
the most enemies alive at once (8 to 50), and the multipliers on every enemy's
health (1× to 4×) and contact damage (1× to 2×). A `RunDirector` runs the
clock and spawns enemies to match. These are placeholders too.

Consequences relied on elsewhere in this document:
- Any hero can attempt any quest at any time. A weak hero is shorter-lived, not
  locked out.
- One curve per quest type, forever. No per-level balance tables: level only
  moves the start point.
- A weak hero still banks something, so a fresh build is never a wasted session.

**The shift must grow slower than hero power.** Levelling gives stats, gear and
class advancement; the start shift is deliberately small and capped, so a
levelled hero is still stronger relative to the enemies it meets. If playtests
show levelling feeling like nothing, shrink START_PER_LEVEL, not the stats.

**Explicitly rejected:** a global difficulty tier, and enemies that scale to hero
level in proportion to hero power. Both silently cancel out earned power.

## 5. Hero

### 5.1 Slots

- **Three hero slots**, fully isolated. Separate level, class, skills, equipment,
  gold, gacha and crafting materials. A second hero starts from absolute zero.
- Isolated slots *are* the respec system — see 5.4.
- Optional per-hero **hardcore flag** chosen at creation: the hero is lost if a
  run ends in death or a retreat, in exchange for increased gold. Opt-in only, never forced.

### 5.2 Stats

Four stats: **STR, DEX, INT, VIT**.

Each level grants:
- **Automatic class growth** — the majority of stat gain, applied without input.
  Every base class gains 4.0 points per level, distributed differently.
- **Two free points** allocated by the player. Points are staged on the hub's
  stats panel and only spent for good when the player applies them, since there
  is no respec.

Automatic growth deliberately dominates. With isolated slots and no respec, a
badly allocated hero must be *suboptimal*, never *broken*.

### 5.3 Class tree

Concrete classes, skills and numbers live in `design/classes.json` and
`design/skills.json`.

- **Tier 0 "Novice" from level 1.** Levels 1–4 are not classless: Novice is a
  real class that grows every stat slowly and grants two skills. Without it a
  level 1 hero has no defined growth and no skill to bring into a run.
- **Tier 1 at ~level 5**, three base classes. Short enough that nobody plays a
  Novice for an hour, long enough that the choice feels earned.
- **Tier 2 at ~level 15**, branching. **Tier 3 later**, once the game is known.
- Each advancement is permanent and adds stat growth and a skill list on top of
  what came before.
- **An advancement may have more than one prerequisite.** Hybrids list two, so
  they are reachable from either parent.

**A class never restricts anything.** It defines stat growth, scaling affinity
and `health_per_vitality`. Weapons and skills declare which stats they scale
off — a sword draws on STR, a staff on INT, a crossbow on DEX. A mage swinging a
sword deals poor damage *because they have no STR*, not because a rule forbids
it. Hybrids therefore cost nothing to express.

**Skills scale off a map of stats, not a single one.** A Spellblade's Rune Slash
draws on STR and INT together. With one stat per skill, half the investment that
defines a hybrid would do nothing on any given skill, and the class would be a
label rather than a playstyle.

**Durability is `health_per_vitality`, set per class** — Warrior 1.2, Mage 0.8,
Ranger 1.0, inherited from the nearest ancestor that sets it. VIT growth is
deliberately identical across all three base classes, because unequal VIT growth
was what broke the symmetry of advancement costs. This is the one place a class
carries a property rather than expressing it through stats, and it is a
concession, not a pattern to repeat.

Maximum health is `vitality × health_per_vitality × 10`, so a level 1 Novice has
50. The 10 is a placeholder until enemy damage exists.

**Tier-2 advancements are gated on stat thresholds**, which is what makes free
point allocation matter:

| Advancement | Requires | Reached by |
| --- | --- | --- |
| Berserker | STR 45 | A warrior spending points naturally |
| Spellblade | STR 25 + INT 25 | A warrior who invested INT, *or* a mage who invested STR |
| Archmage | INT 45 | A mage spending points naturally |

Verified against the growth numbers: by level 15 a hero has 28 free points, every
pure advancement costs 8 of them and every hybrid costs 13, from either parent.
Default allocation walks into the pure advancement; a hybrid takes ten levels of
deliberate off-class investment at a real cost to early power. The tree crosses
and converges rather than being three isolated columns.

Balance rule: hybrids are slightly weaker than pure builds at their specialty but
cover more situations. Otherwise nobody picks pure.

### 5.4 No respec

Not for stats, at launch. Isolated hero slots already serve that purpose, and a
respec would undermine the weight of the tier-2 stat commitment.

**Skill points can be reset, for gold, from the skill tree.** A hero earns only
one a level and has a capped number to spend, so an early choice would otherwise
be punished for good, and skills do not define a hero the way stats and class
do. The price is 5 gold for each point taken back (`SKILL_RESET_COST_PER_POINT`),
so a hero who has invested more pays more to change their mind, and a level-up
is worth spending carefully without being a trap. Resetting returns every point
and puts skills back to level 1; a class whose skills needed points in the one
before closes again until they are re-spent. It is a gold sink for the economy
(section 11), and the 5 is a placeholder.

### 5.5 Skills

- **Class-granted.** Each advancement unlocks its skill list; skill points level
  them up. Skills accumulate down the lineage, so a hero keeps everything earlier
  tiers gave them.
- **A run starts with one equipped skill.** More are acquired mid-run from the
  upgrade offers.
- **Maximum four active skills** at the end of a run.
- Skills have cooldowns. One **auto-cast / manual switch** covers every skill,
  and it is flipped in the run (a button on the skill bar, or `Tab`), not in the
  hub. Auto fires a skill the moment its cooldown is ready; manual waits for a
  key press, so a heal or panic button can be held for timing. A few reactive
  skills refuse auto-cast entirely and are always cast by hand — a panic button
  that fires itself is not a panic button. The switch starts on at each run.
- **Damage is split deliberately**: half from stats, a third from skill levels,
  the rest flat. Stats stay the largest contributor, maxing a skill roughly
  doubles it, and no skill is ever build-independent.
- Because skills accumulate, **Novice's skills must stay useful to every class**.
  Whirl therefore scales off STR, DEX and INT equally, so an Archmage is not
  offered a dead strength skill for the rest of the hero's life.

**Built.** A hero has every skill granted by a class in their lineage
(`resources/skills/`, one `SkillData` per skill, generated from
`design/skills.json` by `tools/build_skills.gd`, which also holds how each skill
is carried out in the arena: area, strike, projectile, delayed area, heal, buff
or trap). Each skill has a 16×16 icon, drawn by `tools/build_skill_icons.gd` and
shown in a chamfered square frame (`SkillFrame`) in the tree, on the skill bar
and on level-up cards. Each level gained earns **1 skill point**, spent in the
hub's skill tree to raise a skill one level for good, up to its max of 5.
**A class's skills open only after the hero has spent enough points on the
skills of the class before it** (3 for a base class, 6 for an advancement;
`skill_points_required`), so the lower skills cannot be skipped. A skill's top
level costs 4 points, so a pair of skills holds 8 at most.
Points are spent on the click, not staged: a point is small, and one mis-click
does not warrant a confirmation. **Skill points can be reset for gold**, all at
once, and spent again; see 5.4. The tree also picks the skill a run **starts
with**. Skills are cast with the keys `1`–`4` in the order of the on-screen skill
bar, whether or not auto-cast is on, and `Tab` switches auto-cast.

Auto-cast waits for a reason: an aimed skill needs an enemy in reach, an area
skill an enemy inside its radius, a self buff an enemy within its cast range,
and Second Wind a hero below 60% health. A manual press never wastes a cooldown
either; it does nothing when there is nothing to hit or heal. Skill damage
scales with the run's damage upgrades; healing and buffs do not.

Statuses the skills add to the hero are timed (`HeroBuffs`), and recasting one
refreshes rather than stacks it. Vanish makes enemies stop hurting the hero but
not stop chasing. Shadow Strike blinks behind its target but has no guaranteed
critical hit, though its damage can crit like any other (section 5.6). Skill cast ranges, area radii,
projectile counts and the buff durations are placeholders in the tool.

**Every skill has cast art.** The sheets are pixel-art effects drawn by
`tools/build_skill_effects.gd` into `assets/sprites/effects/skills/` (each with
an `.ase` beside it), built into `SpriteFrames` by `tools/build_sprite_frames.gd`
and wrapped in scenes under `scenes/effects/skills/`. A skill names them in its
`SkillData`: a `cast_effect` played on the hero (it follows them unless
`cast_effect_anchored`), a `target_effect` played on the enemy a strike hits or
the spot a delayed area marks, and a `projectile` scene for the aimed skills,
whose bursts are its `end_effect`. Sigil Trap's rune and burst belong to its own
scene. A skill with its own art draws no stand-in flash ring. Two sheets are
timed to the skill and need redrawing if it changes: Whirlwind's 2 s of spin and
Flurry's five thrusts, 0.12 s apart, and Meteor's blast lands 1 s after its fall
begins, so they must match `duration`, `hits` and `delay`. Sheets are scaled to
the skill's radius too. The timed buffs also keep a looping `aura_effect` on the
hero from the cast until the status ends (`HeroBuffs.ended`, which a consumed
Riposte and a reset fire too); it flickers for its last second, and a recast
replaces it.

### 5.6 Equipment

Four slots, each with a distinct job so no two ever compete for the same stat:

| Slot | Carries |
| --- | --- |
| Weapon | Damage, scaling type, attack speed |
| Armour | VIT, plus a stat its class leans on (Defence is not built) |
| Boots | Move speed, plus a few stat points |
| Accessory | Cooldown reduction, crit, pickup radius |

- **Armour is worn as a hat, shirt and pants.** One Armour item always carries
  all of its layers, and they are never equipped separately. Novice armour has no
  hat.
- **Armour looks are rolled per piece.** Each base class has its own pool of hat,
  shirt and pants art. When an Armour item is acquired, each piece is rolled
  separately from its class's pool, so two Mages rarely look the same. The pieces
  are stored on the item, by piece id, so adding art to a pool never changes what
  an existing item looks like. Advanced classes wear their base class's armour.
  Mage, Ranger and Warrior each have ten variants of every piece (Novice has
  one, so far).
- **Armour stats are rolled once per item.** Each Armour item rolls a few stat
  points when acquired and keeps them: 2 to 4 VIT, plus 1 to 3 points of the stat
  its base class leans on (Mage INT, Ranger DEX, Warrior STR). **Novice armour is
  plain clothes:** exactly 1 VIT at Common and nothing else, but it has rarity like
  any other armour. These are the Common values, saved on the item as
  `stat_points`; rarity multiplies them when read, so an item keeps its roll if
  its rarity changes. Armour gives no Defence: there is no such stat, and the
  existing four are all it uses. The rolls are placeholders. This is the one place
  an item has a random roll, because armour has no fixed template the way weapons
  and boots do. Saves from before this get a roll for their armour on load
  (`HeroData.upgrade()`).
- **Armour, Boots and Weapon are drawn on the hero** (see 9.2): Armour as its
  three layers, Boots as a layer over the feet, and the Weapon in the near hand,
  in front of the body: the sword and wand are held low, pointing forward and
  down, and the crossbow is
  held level.
  Whether an Accessory is drawn is undecided (section 11).
- **Accessories are fixed templates with one main effect.** There are 9, each one
  `AccessoryData` in `resources/accessories/`: three cut every skill's cooldown
  (Quick Feather 5%, Brass Hourglass 8%, Amethyst Charm 12%), three add critical
  hit chance (Steel Star 6%, Lucky Die 8%, Ruby Pendant 12%) and three widen the
  pickup radius (Coin Purse +24 px, Amber Magnet +40, Forager's Satchel +56), each
  with a point or two of a stat. Rarity multiplies the effect and the points like
  boots. They are shown by their icon alone, taken from the pack's items. A hero
  wears one. Worn cooldown reduction is capped at 40% and the skill cooldown floor
  of 0.2 s still holds. A **critical hit** deals 1.5x damage, is rolled once per
  attack or skill cast (the hero's own damage only, never healing or buffs) and is
  announced by a floating CRIT!. The hero has no crit chance of their own: it all
  comes from the accessory. All the numbers are placeholders.
- **Boots are fixed templates, and speed is their main stat.** There are 13
  pairs, each one `BootsData` in `resources/boots/` with its own art, its own
  move-speed bonus (6% to 22% of base speed) and a few points of STR, DEX, INT or
  VIT. The stat mix is what makes a pair a choice: Wind Walkers are the fastest
  and add almost nothing else, Iron Greaves are the slowest and add the most
  STR and VIT, and Mystic Boots lean on INT. Other pairs trade between the two.
  Worn gear's stat points count towards damage and health but are not part of
  the hero's own stats, so they never show up as spendable or permanent points.
  All the numbers are placeholders.
- **Boots are dropped like armour.** Boots are one of the four kinds of drop
  (section 6.5), rolled from all 13 pairs whatever the hero's class (boots are not
  class art). A hero starts with none.
- **Three base weapons: Sword (STR), Crossbow (DEX), Wand (INT).** A weapon's
  strength is purely its stat scaling, with no class bonus: a Warrior hits
  hardest with a sword only because Warriors grow STR, and a Novice, growing
  every stat evenly, favours none. Each weapon is a fixed template; its numbers
  are placeholders until enemies exist.
- **Ten weapons per type.** Sword, Crossbow and Wand are each the first of ten:
  a type is a way of attacking (slash, piercing bolt, bursting bolt), and each
  of its ten templates has its own name, art and numbers, so they differ in
  damage, attack speed and reach and none is strictly better than the others.
  Some add a small secondary scaling (a Katana's DEX, a Flamberge's INT). Every
  variant keeps its type's grip, tip and release point, so the shared slash
  and bolt effects line up. The extra templates are in the store, gacha packs,
  merges and run drops.
- **Every hero starts with all three weapons**, the Sword held and the Crossbow and
  Wand carried, so the first runs are a chance to find the one that suits the
  build. Heroes saved before weapons existed are given the same set on load.
- **The DEX weapon is a crossbow, not a bow.** A bow needs a second hand to
  draw, which a side-on hero with one visible arm cannot show; a crossbow is
  held and loosed one-handed. Bows in older saves load as crossbows.
- **Each weapon hits in its own shape**, so they differ by more than numbers.
  - **Sword:** slashes appear in front and behind, hitting every enemy within
    `attack_range` without turning the hero. All surviving targets are shoved
    away; the elite resists the shove and keeps its charge. While moving, the
    hero lunges before swinging if the nearest enemy ahead is up to 40 px beyond
    swing range (96 px total for the starter Sword). Nearby pursuers don't block
    that lunge, and releasing or steering away cancels it. Damage still uses
    the normal swing range when the attack lands.
    Swords carry a **melee premium**: their damage and
    scaling run about 1.3x what they were, and their range 8px longer (still
    inside the slash art), since the wielder must close in and eat contact hits
    that crossbows and wands avoid.
  - **Crossbow:** a fast bolt that pierces, hitting every enemy in a line.
  - **Wand:** a slower bolt that bursts in a small area where it first hits an
    enemy, or at the end of its range. It **homes gently**: the bolt turns up to
    180° a second towards the nearest enemy within 90 px and 70° of where it is
    heading, so it can curve onto a target that moved (`Projectile.homing_*`, set
    on the magic bolt scene).
- **Fixed templates with rarity tiers.** An Iron Sword is always the same item; a
  higher rarity is strictly better. No rolled affixes at launch.
- **Five rarities: Common, Uncommon, Rare, Epic, Legendary.** Each is a
  `RarityData` in `resources/rarities/` and an item stores only its id (saves
  from before rarities load as Common). A rarity sets a stat multiplier (x1.0,
  1.25, 1.5, 1.8, 2.2), a drop weight (60, 25, 10, 4, 1) and how it looks; all
  placeholders. The multiplier scales a weapon's damage and scaling, a pair of
  boots' speed and stat points, and an armour's rolled stat points (points round
  up, so a 1-point bonus still improves). Every item a run drops rolls its rarity
  by weight. All four kinds drop in runs (section 6.5); the store sells them at
  Common and gacha packs and merges give any rarity.
- **Rarity is shown three ways.** Menus draw a frame in the rarity's colour
  around the item (none for Common, so a full inventory is not a wall of
  borders), and the tooltip names the rarity. Behind menu icons sits a glow in
  the same colour, drawn in a few hard bands to suit the pixel art
  (`RarityData.glow_texture()`). On the hero, worn non-weapon gear (Armour and
  Boots) composites the body and clothing layers through a `CanvasGroup` to
  draw a crisp one-doll-pixel outer silhouette rim in the highest worn
  non-weapon rarity's colour (`shaders/hero_rarity_outline.gdshader`) without
  painting over interior layers, while the held weapon stays on top with its
  own one-pixel outline (`shaders/item_outline.gdshader`). Uncommon and Rare
  show a steady rim; Epic and Legendary pulse with a subtle upward sheen and
  sparse rising pixel motes (`RarityMotes`), with Legendary adding a soft
  second-pixel outer halo and occasional cross-glint sparks. Glow and rim are
  additive/edge highlights, not a recolour: a plain recolour of the art was
  tried first and did not read as special. It needs no new art.
- One weapon slot only. Weapon proficiency lives in the scaling numbers.
- **Rejected:** a secondary weapon slot. Alternating auto-attacks between two
  weapons felt fussy and the fantasy doesn't hold up.
- **Each hero carries up to 25 items** in an inventory to begin with, and the
  store sells upgrades that add more (see 5.7). Unworn items live there. The hub
  shows them in a grid that scrolls once it is longer than the panel.
- **An item's icon is stacked from its pieces.** Every Armour piece variant has
  a 16×16 icon, drawn on a shared canvas with a fixed zone per piece (hat on
  top, shirt, pants below), and the item's icon is its pieces' icons layered.
  Two items differ wherever any piece does.

### 5.7 Acquisition

- **Crafting materials** have their own stash in each hero save and never take
  gear slots. Iron Ingot, Leather Hide and Linen are the first three material
  definitions in `resources/materials/`, each with a permanent ID that saves
  use for its quantity. Heroes from older saves start with an empty stash.
- **Crafting** uses reusable, per-hero recipe unlocks saved by ID. The starter
  recipes in `resources/recipes/` are Sword, Leather Shoes and Mage Armour.
  Weapons and boots retain their template stats; armour uses the selected
  pieces from one class pool and rolls its stats as one item. The result goes
  into one free gear cell, and inputs are spent only when the item is granted.
  Recipes set the rarity weights; an optional Briar Amber Chip, Shard or Heart
  costs one material and raises the higher-rarity odds without fixing the
  outcome. Preview and crafting use the same distribution. The hub UI and
  ways to acquire recipes, materials and catalysts are separate work.
- **Items drop during runs**, randomly, and must be physically picked up.
- **Gold buys gear in two places.** The store sells chosen items, always Common;
  gacha packs sell a random roll at any rarity. Both pay out into the
  inventory, so both need free cells.
- **The store is a shop with shelves.** Clicking the gold count in the hub opens it.
  Weapons (30), Boots (13), Armour (a class's art at a time) and Trinkets (the 9
  accessories) stand on wooden
  shelves under a striped awning, each with a hanging price tag with a coin;
  what the hero cannot afford is dimmed and its price shown in red. Picking
  anything puts it on the hero's doll in place of what they wear, with WALK and
  ATTACK buttons to see it move, and RESET to dress the doll as the hero again.
  Beside the doll, rows set what the item gives against what the hero wears in
  that slot, with the change in green or red: damage, attack speed and range for a
  weapon (damage uses the hero's own stats), move speed and stat points for boots,
  and the range of points an unbought armour can roll against the worn armour's
  (`ItemCompare`). It also says how many of that weapon or boots the hero already
  has. BUY pays the price and puts a new **Common** copy in the inventory
  (disabled, with the reason on hover, when the hero lacks gold or room), with
  coins flying from the gold count, the count running down, and SOLD on the tag.
  Armour is priced by the piece and sold as a set the player assembles from one
  class's pieces, with its stat points rolled on purchase, which is a
  placeholder: it lets a player choose an Armour item's look, which the
  rolled-look design above and the open question in section 11 do not yet settle.
- **Selling happens in the store's Sell tab** (under a green awning), and from the
  hub by right-clicking a carried item. The tab lists everything carried, each with
  what it fetches on its tag. Tick any number of items (or ALL COMMON) and press
  SELL; coins fly into the gold count. Hovering an item shows what it gives next
  to what is worn, so a keeper is easy to spot. An item sells for its Common store
  price times its rarity's `sell_fraction` (25%, 35%, 50%, 70%, 90% from Common to
  Legendary), so selling rises with rarity yet always pays less than the store
  charges for the same item. Rare and above ask first. Worn items must be taken
  off to be sold.
- **Inventory upgrades are sold by the store** too. A button in the store's top bar
  buys the hero's next upgrade, which adds 5 slots, after a confirmation; each costs
  more than the last (400, 800, 1,600, 3,200, 6,400 gold), up to 50 slots. They are
  held in `resources/store/bag_upgrades.tres`, and the hero's count is saved
  (`HeroData.bag_upgrades`). All placeholders: a gold sink for a hero with gold to
  spare, and a way out of a full inventory besides selling.
- **The gacha is advertised on a poster** under the shelves: a golden chest, some
  sparks, and "Packs from 200 gold", or "A guaranteed Legendary awaits!" when some
  pack's next pull is the guaranteed one. Pressing it opens the gacha, a slot
  machine; Back returns to the store. The Slots tab has a shelf of three
  packs on the left, each a chest recoloured in the pack's colour (`PackData.color`,
  via `ChestArt`) with a gem per tier and its price, and the machine on the right: a
  marquee of chasing light bulbs round the cabinet, the pack's odds as a stacked
  colour bar, a grid of reels, and a meter for the guarantee. Every pull is a reel
  that spins and stops, left to right, on its item, flashing in the item's rarity
  colour; one pull is one big reel, ten are a grid of ten. SKIP stops them all at
  once. An Epic or Legendary makes the marquee blink in its colour. The result is
  decided and paid for the moment the button is pressed; the reels only reveal it.
  The packs (`resources/packs/`, a `PackData` each) can all give weapons, armour,
  boots and accessories of any rarity, a quarter each; they differ only in price, odds and
  guarantee: Traveller (200 gold, 60/28/9/2.5/0.5% Common to Legendary, a
  Legendary within 100 pulls), Adventurer (400, 25/40/22/10/3%, within 75) and
  Champion (900, no Common, 0/15/45/30/10%, within 50). Pull one at a time, or
  ten for 10% off. A pull needs a free inventory cell for each item, so a
  ten-pull needs ten. **Each hero counts pulls since their last Legendary from each
  pack** (`HeroData.pity`); the pull that reaches the pack's limit is a Legendary
  whatever the dice say, and any Legendary resets the count. The meter fills as
  pulls go by and its star lights when the next pull is the guaranteed one. Armour
  pulled comes from a random class's art (mage, ranger or warrior, never Novice's
  plain clothes), whoever pulls it, as do forge results. All numbers are placeholders;
  selling pulls back less than a pack costs on average, so packs cannot be farmed
  for gold.
- **Merging happens in the Forge tab.** Tick five carried items of the same rarity,
  of any kinds, in the stash; they sit in the five sockets, and Merge turns them
  into one random item (a weapon, armour, boots or accessory, rolled like a pull) a rarity
  higher, which stops on a reel of its own. Free; Legendary cannot be merged. It is
  how gear the hero cannot use becomes something better.
- **Starting prices** (a won run pays about 100 gold, so 100 is about one run):
  weapons run from 100 for the three originals up to 900 for the fanciest of
  each kind, with the secondary-scaling and special designs at the top; boots
  run from 100 for Leather Shoes to 1,200 for Wind Walkers, priced mostly by
  move speed; armour pieces cost 60 for a hat, 90 for a shirt and 60 for pants
  whichever variant, so a full set is 210. All are placeholders, held in the
  weapons' and boots' own `price` fields and in `resources/store/armour_prices.tres`.

## 6. The arena run (quest type 1)

The first quest type to build. Chosen over the platformer because combat is the
only thing that can *test whether the build layer works* — a mage and a warrior
jump identically, so the platformer would validate nothing about classes, scaling
or items. It also generates infrastructure the platformer later reuses (pickups,
upgrade overlay, damage, run-end summary, ramp timer); the reverse is not true.

### 6.1 Control

**Move only.** Four-direction movement, already bound as `move_left/right/up/down`.
Auto-attack triggers whenever an enemy is within the weapon's `attack_range`,
once per `attack_interval`. Crossbows and wands turn to aim at the nearest enemy;
swords slash on both sides without turning and can lunge a short distance toward
an enemy in the direction of movement. Skills fire on cooldown per their
auto/manual toggle. No manual aiming or attack button.

### 6.2 Arena

**Bounded, roughly two to three screens across, camera follows the hero.**

- Walls keep difficulty honest — running is a delaying tactic, not an exploit.
- Enough room to kite, so being swarmed has counterplay. A single fixed screen was
  rejected because with move-only controls, being cornered removes the player's
  only verb at the worst possible moment.
- Still one tiled map — no streaming, no procedural terrain.
- Off-screen threat indicators to recover the visibility a static screen would give.
  **Built** as `ThreatIndicators` in the HUD: a triangle on the screen's edge
  towards enemies out of view. Enemies in the same direction (16 slices) share one
  arrow that grows with their number and brightens as the nearest closes in; ones
  more than 700 px off-screen are ignored. The elite always has its own larger red
  arrow.

The first arena is a **meadow**: a grass field 48×27 tiles of 32px
(1536×864, about 2.4 screens each way) with scattered dirt patches and
decorative tufts and flowers that never collide, ringed by a tree line four
tiles deep. It uses the pack's darker green grass, dirt and trees rather than the
lime set, and a slightly dark, cool tint over every map layer (not the hero or
enemies), so the field stays quiet and the characters stand out. The walls are one plain rectangle per side at the field's edge,
not per-tree shapes, so kiting along an edge is predictable. Trees are y-sorted
with the hero: the hero passes in front of the top row and behind the canopies
of the bottom row, which stands a tile back so only the feet are covered. The
camera stops at the map's edge. The map is generated, not painted, by
`tools/build_arena_map.gd` from a fixed seed, so it is the same on every run
and every clone.

### 6.3 Run structure

- **Fixed length: 3:00 for every hero.** Survive to the finish line and the run is
  won; a final elite arrives near the end of the curve. Dying
  ends the run early. Opening the pause menu offers **Retreat**, which asks to
  confirm and then ends the run exactly like a death, so there is always a way
  out and never a reason to stall. Whichever way it ends, a results panel shows
  how it went before the hero returns to the hub.
- **A weak hero is expected to die before the finish.** The score for a lost run
  is how long it lasted; a won run needs no score.
- **The final elite** is the Elder Bear (`resources/enemies/bear.tres`): a large
  Bear that chases and hits hard (500 health, 22 contact damage). It pauses and
  turns orange before charging toward the hero, then commits to that direction
  so a sidestep can avoid it. The charge uses its normal contact damage.
  It spawns at 2:30
  (`QuestData.elite_spawn_time`), announced by a warning and a health bar at the top
  of the screen, and is not scaled by the ramp. It does not decide the win: the run
  is won at 3:00 whether or not it is dead. Killing it earns its experience and gold
  and drops **one extra item** (`elite_item_count`), on top of the cap on kill drops
  and the win bonus. Like any drop it counts only once picked up in a won run. It
  does not count towards the quest's cap on enemies alive.
- **The roster** is the quest's list of `SpawnEntry` (enemy, weight, and the ramp
  progress from which it joins), picked by weight among those available:
  Bamboo (the baseline), Blue Bat (from 10%: fast and fragile), Red Spider (from
  25%: quicker and tougher) and Panda (from 40%: large, slow and tanky).
  `tools/build_enemy_frames.gd` builds their native-pixel animations.
  `body_scale` controls the body and contact area without scaling the artwork.
- **Two progression tracks:**
  - *In-run levels* — earned during the run, grant upgrade picks, reset at the end.
  - *Permanent* exp, gold and items — banked when the run ends (section 6.5).

### 6.4 Upgrade offers

Presented as a choice of options on in-run level up.

- The pool is **the hero's unlocked skills** plus **generic upgrades** (move speed,
  heal, damage, pickup radius).
- Skills offered are drawn *only from what that hero has unlocked*, so permanent
  progression widens the possibility space rather than only raising numbers.

**Built.** Kills feed the run's own levelling, which starts at level 1 each run
and is forgotten at the end: leaving level L takes `round(8 × L ^ 1.3)` of the
experience earned in the run, so a full run is worth roughly eight to ten
levels (`QuestData`; placeholders). Each level pauses the run behind a choice of
three separate cards, each clickable as a whole, or picked with the arrow keys
and Enter, or `1`–`3`. The
cards ignore input for 0.4 s so a skill key pressed as the level lands does not
pick one by accident. Levels earned together are offered one after another.

An offer is one of:

- **A skill the hero carries, one level higher** for the rest of the run, until
  it reaches its max (5). The level is shared with the permanent one: a skill
  trained to 3 at the hub starts the run at 3 and can be offered up to 5.
- **A skill the hero has unlocked but is not carrying**, while they carry fewer
  than four. It joins at its permanent level and follows the hero's auto/manual
  setting for it.
- **A generic upgrade**, which can be taken again and again: *Light Feet* (+10%
  speed), *Sharpened* (+10% damage), *Second Helping* (heal 30%) and *Magnet*
  (+16 px pickup radius), as `GenericUpgrade` files in `resources/upgrades/`.

Three distinct options are drawn evenly from that pool. Level-ups are the only
source of upgrades: there are no upgrade pickups in the arena.

### 6.5 Rewards

**Kills and pickups feed the run's tally; ending the run banks it.** Nothing is
awarded for time survived directly.

| | Won | Died or retreated |
|---|---|---|
| **Exp** | Banked | Banked |
| **Gold and item drops picked up** | Banked | Lost |
| **Win bonus** | Extra gold and exp, plus one extra item | None |

Every run pays exp, so a fresh build is never a wasted session, but a win is
clearly worth more. A win adds 60 exp, 40 gold and one item, the same for every
hero. **The amount of loot never depends on the hero's level; its quality does**:
a hero who starts further along the ramp (section 4) rolls higher rarities more
often (`QuestData.start_difficulty`, 0 at level 1 up to 1 at the level shift's
cap, and `RarityData.DIFFICULTY_GAIN`). All of these are starting values, to be
tuned.

**Drops.** Each kill can leave gold on the ground (a Bamboo: 35% for 1 to 3) and,
rarely, an item (2%), though never more than 2 items a run (`max_item_drops` on
the quest), however lucky the rolls. With the win bonus that is at most 3 items
in a won run, for every hero, and 4 when the Elder Bear is also killed. An item
is one of four kinds by weight (`Drops.KIND_WEIGHTS`): armour 35%, weapons 25%,
boots 20% and accessories 20%, each at a rarity rolled by weight. Armour is
rolled from the art pool of a random class (mage, ranger or warrior, equally;
any hero can wear it, and what does not suit the build is for selling or
forging); weapons, boots and accessories come from every template whatever the
hero's class, so a drop is often something the build cannot use well, which is
what the store's Sell tab and the forge are for. All the weights are placeholders.
The hero collects a drop by
getting within its pickup radius (28 px). A won run's pickups and bonus are
banked, and any item that does not fit the inventory is lost, which the
results panel warns of. A death or retreat shows what was forfeited.

This keeps greed a real mechanic: diving toward a drop while swarmed is a genuine
decision, because a drop only counts if you live (or win) to bank it. Pickup
radius becomes a meaningful stat.

Nothing about the hero itself is lost on death (except a hardcore hero).

### 6.6 Levelling (placeholder numbers)

```
exp to leave level L = round(40 × L ^ 1.25)        MAX_LEVEL = 30
```

| Level | Total exp |
|---|---|
| 2 | 40 |
| 5 (first class advancement) | 519 |
| 10 | 2,811 |
| 15 (second class advancement) | 7,286 |
| 20 | 14,198 |
| 25 | 23,734 |
| 30 (max) | 36,048 |

Each level needs a little more than the one before, so the climb is gradual. At
roughly 100 exp a run, rising as the ramp starts later, that is about 4 runs to
level 5, about 37 to level 15 and about 117 to the cap. Those run counts are
guesses until enemies give real exp, so tune the curve by play.

A hero's `experience` is a running total and their level follows from it. **At
the max level experience stops accumulating**; if the cap is raised later (the
curve itself does not change) it resumes from where it stopped. Each level
gained grows the hero's stats by their class's `stat_growth` and gives 2 free
points. Growth is fractional (Novice gains half a point of each stat a level),
so the leftover is carried in the hero between level-ups.

**Built so far:** kills give their enemy's `experience` (Bamboo: 2), a finished
run banks the total, and levelling, stat growth, free points, the cap and
spending free points (on the hub's stats panel, section 8) work.

**Class advancement is built** for tiers 0–2 (section 5.3). A hero's growth each
level is the sum over their lineage, which is saved as `past_classes` plus the
current `class_id`. Advancing is done by clicking the class tag under the hero's
name, which gains a cue (`!` when a class can be taken now) while there is
somewhere to advance to; the dialog lists what the hero can become
and what they still lack. Requirements count earned stats only, so gear cannot
unlock a class, and staged points must be applied first. Skills are built
(section 5.5), and tier 3 is not: it only needs new `ClassData` files naming the
tier below as their prerequisite. Each level also earns a skill point
(`SKILL_POINTS_PER_LEVEL`); heroes saved before skills existed are given the
points their levels earned.

`armour_pool` and `health_per_vitality` are inherited from the nearest class in
the lineage that sets one, so a Spellblade wears the armour of whichever parent
the hero came through.

## 7. Quest selection

The player **picks the quest from a list**. Not randomised — it respects the
player's time and lets them practise a specific mode.

**Start Quest** opens the list in the hub. Arena starts the Meadow run;
Platformer starts a three-minute Briarwood climb scored by the highest ledge
landed on. Use A/D or Left/Right to move and hold W or Up for a full jump.
The base ledge layout is rolled anew each run. Set a nonzero `course_seed` to
repeat the base layout, and set both `course_seed` and `variant_seed` to
replay the same layout with the same variants.
The first 40 ledges are forgiving. Landings then narrow and the gaps between
ledge edges grow, rewarding takeoff near the edge rather than from the center.
Past ledge 220, harder jumps appear in short sequences with occasional
22–24-pixel landings and wide recovery ledges between them. Jump geometry stops
tightening at ledge 320, but the route keeps varying. Ledges crumble from the
bottom up on a clock, even when
the hero is standing still. Each ledge flashes before losing collision and
fading; there is less time between crumbles
as the hero climbs higher. Falling into the void ends the run early; neither
ending changes the hero's progress or equipment.

Starting at ledge 24, nine types share one pool: sticky, single-use,
reversal, moving, spring, kickback, rhythm, reveal, and counterweight. Each run
draws every type once before shuffling again. The climb aims for two variants
per 20 ledges through 119, three through 219, and four thereafter, with at least
two standard ledges between variants. Milestones, recovery ledges, and
pinpoint jumps stay standard. Ledge badges distinguish the mechanics: sticky
caps running at 30% of normal speed and brakes harder. The approach and exit
sit on opposite sides of a sticky ledge, so a player must cross its surface
before the next jump. Reversal swaps left
and right without changing speed. The swap continues through the jump off
the ledge and ends on landing elsewhere. Both have a gap that requires moving
toward the takeoff edge. Single-use ledges crumble on first landing. Moving
and kickback ledges carry the hero 320 pixels across the shaft, half the
viewport width. Moving ledges cycle as soon as they appear; kickback ledges
wait for a landing, cross once, and stop. Their badges indicate motion
without rails. On the main route, spring auto-launches the hero toward
an exit above normal jump height that requires midair steering, and rhythm
requires timing a landing while solid. An eye on the approach warns that the
next ledge is hidden without revealing its direction. It sits well to one side,
so the hero must commit to a takeoff edge instead of jumping from the middle.
A jump from the approach reveals it until the hero lands. It stays visible
while stood on and hides on departure without losing collision.

Counterweights appear only through the shuffle. Both decks, A and B, move only
vertically. The exit is beyond A's reach and too high to reach from B at rest.
Ride A down to raise B, jump across, then jump from B to the
exit before B sinks. If you get onto B too early or miss the exit window, jump
back to A and retry. Matching arrows identify the pair. The decks hold briefly
after dismounting and crumble together after a first-crossing grace period.
Each shuffled pair counts as one variant and reserves space for both decks
and its exit without replacing a milestone, recovery ledge, or pinpoint jump.

After the warm-up, a wall-mounted crossbow appears near the top
of the view and flashes before each round of three arrows. Each round aims at
the hero's current position when it begins, then flies straight without tracking.
The crossbow stays fixed to the wall and stops firing when the climb scrolls it below the camera.
Arrows already in flight keep going. A hit knocks the hero sideways in the
direction of travel.

Occasional brass side-wall vents warn with a 0.35-second amber cue as the hero
jumps toward the takeoff ledge. The jet waits for the hero to land, then fires
across the full row for 1.2 seconds. It keeps knocking the hero away while they
remain in the fire. Each burst is followed by a one-second break and another
warning, repeating until the vent scrolls below the camera. The lower takeoff
ledge only holds through the first clear window or until the hero climbs higher.
Vents do not overlap boulder or crossbow encounters.

The shaft backdrop, mossy ledges, and signature milestone structures standing on
widened platforms every 50 ledges (50 through 500, cycling beyond) are original
Briarwood SVGs.

Back closes the list without changing the hero's staged stat points; choosing
a quest still prompts about any staged points before leaving the hub.

## 8. Hub

**The hero stands on the left in a warm glow, between their four equipment
slots, with their name and level above and their stats below; their inventory
fills the right.** Start Quest, Inventory and Skills sit in the top bar, with
Start Quest first. Inventory and Skills are two views of the same right-hand panel,
and the panel keeps one size whichever is up (a view that runs long scrolls
rather than resizing the screen). Skills is marked with an exclamation mark
while the hero has points to spend. The gold count opens the store, which leads
on to the gacha (section 5.7).

The skill tree shows only skills the hero can learn: a coloured box for each
class on their path (each class has its own colour in its file), oldest first,
holding its name and its pair of skills. A class they did not take never
appears. A box that is not open yet says how many skill points the hero has
spent on the class above out of the number it needs
(`ClassData.skill_points_required`), and its skills are padlocked: they cannot
be trained, started with or offered in a run. Picking a skill (click, or arrow
keys) shows its details below, with **Level up**, **Start with** and **Reset**
buttons; Reset shows its gold price and asks to confirm.

The hero is rendered with full visible equipment at integer scale (2×). 3× would
look better but leaves no room for the stats beneath on 360 lines. This is
where the player admires their character, so it's worth the screen space.

- **Stats are always visible, not behind a button.** Under the hero: the free
  points left with Reset and Apply, each stat with −/+ buttons, then a three-column
  grid of everything the hero comes to: HP, DMG, SPD and RNG
  (the held weapon's damage, attack speed and range), CRIT, CDR (cooldown cut),
  MOV (move speed), PICK (pickup radius) and GEAR (the stat points worn equipment
  adds, itemised on hover), each with its full name on hover. Equipping a
  different weapon and staging points both update those numbers at once, and a
  change that is still pending shows in the accent colour (`HP 50 → 60`).
- **Points are staged, then applied.** −/+ only change a pending allocation;
  **Apply** spends it for good (there is no respec, section 5.4) and **Reset**
  drops it. Leaving the hub with points still pending asks to apply or discard
  them.
- Equipment slots and inventory cells share one tile size, so the two panels
  read as one system. Empty inventory cells are faded so items stand out.
- Items move between the inventory and the slots by **drag-and-drop**, a
  **right-click menu** (Equip / Unequip), or by activating a cell with Enter,
  Space or a double-click. Arrow keys move between cells.
- Equipping swaps: whatever was worn takes the new item's place in the
  inventory, so a swap never needs a free cell. Taking an item off needs one,
  and is refused when the inventory is full.
- A slot whose items do not exist yet is shown but locked.

## 9. Art and rendering

### 9.1 View

**Side-view sprites on a top-down field** — Vampire Survivors / Brotato style.
The hero is drawn in profile facing right and flips horizontally when moving
left. Vertical movement reuses the same walk, keeping whichever way the hero last
faced. The character never rotates, while the field is top-down.

Chosen over true 4-directional top-down because it quarters the art requirement
forever, and keeps MapleStory's readable profile charm — true top-down mostly
shows the top of everyone's head.

Cost: less facing clarity. Irrelevant here, since the player never aims.

### 9.2 Character rig — frame-by-frame paper doll

**The hero is a paper doll**: a base body drawn frame by frame on a 64×64
canvas, with every visible piece of equipment as a layer drawn over it on the same
frame. Each layer is driven from the body's frame index, so the layers never drift
apart.

Frame-by-frame means every layer is redrawn for every body frame — the cost a
cut-out (skeletal) rig would avoid. It was chosen anyway because the hero already
exists in this form and reads well, and because the cost is contained:

- **Garments are generated from the body, not hand-drawn per frame.** Shirts,
  pants and boots are traced from each body frame's own silhouette and shading,
  recoloured to the item's palette, with trim added by rule. A new garment is
  mostly a palette and a few trim decisions.
- **The head does not move between frames**, so a hat is drawn once and reused on
  every frame.
- **The weapon is drawn once** and placed at a per-frame hand position, rather
  than redrawn. It is held in the near hand, pointing the way the hero faces,
  on the top layer; each frame redraws the body's fist over the grip, so the
  hand holds it without a separate hand layer and the weapon swings with it.
- **The body's animation set covers locomotion, per-weapon-family attacks, and
  death:** `idle` (1 frame), `walk` (4 frames), three 3-frame attack clips —
  `attack_sword`, `attack_crossbow`, and `attack_wand` (10 fps, non-looping) —
  and a 4-frame `death` clip (7.5 fps, non-looping: hit recoil, one-knee drop,
  forward collapse onto hands, and prone rest). Hurt remains a brief
  whole-doll red flash; death plays the frame-by-frame `death` clip across the
  body and every worn layer (hats, shirts, pants, boots, and dropped weapons)
  on one clock at crisp unrotated pixel density, paired with a brief impact
  flash, rarity rim fade-out, and a Briarwood ground-dust and spirit-wisp puff
  (`assets/sprites/effects/hero_death_puff.png`), then holds the fallen pose
  until the results panel opens. Defeated enemies pause on a warm white-gold
  impact squash, dissolve through an ordered 4×4 Bayer-dither ember shader
  (`shaders/enemy_death_dissolve.gdshader`), and burst into a Briarwood twilight
  smoke-and-ember puff (`assets/sprites/effects/enemy_death_puff.png`).
- **Full-body weapon attacks driven on one clock.** When `PaperDoll.attack()`
  fires, the body plays `attack_<family>` (`attack_sword`: overhead wind-up,
  forward lunge strike, low follow-through; `attack_crossbow`: braced level aim,
  sharp kickback recoil, ready recovery; `attack_wand`: lifted channel, forward
  spell thrust, wrist-flick follow-through) while all 31 shirts, 31 pants,
  30 hats, and 13 boots follow frame-for-frame on the body's clock — keeping
  hats locked to head lean, sleeves articulated with the attacking arm, and
  boots grounded at row 56. Each weapon keeps a single 3-frame `*_attack.png`
  aligned directly to its family's moving hand position (with body fist pixels
  redrawn over the grip and >=2px margin for `shaders/item_outline.gdshader`),
  and locomotion resumes automatically when the attack finishes. What the attack
  throws is an effect: the sword's slash crescent is drawn on the hero, and the
  crossbow bolt and magic bolt fly ahead for the weapon's range, carried along
  by the hero's own speed so a shot fired on the run is never overtaken. The
  crossbow bolt trails a speed streak; the magic bolt ends in a burst.

In Godot: a `CharacterBody2D` with an `AnimatedSprite2D` body and one
`AnimatedSprite2D` per equipment layer. `tools/build_sprite_frames.gd` builds each
layer's `SpriteFrames` from its sheets. Equipping an item swaps a layer's
`SpriteFrames`.

**Consequences:**
- The body is a compact, heroic **2.5-head pixel adventurer** (~44px tall on its
  64×64 frame, head rows 13–27, feet grounded at row 56 so `PaperDoll` offset
  `Vector2(0, -24)` stands squarely on the mossy `hero_dais`). It is shown at 1×
  in the arena and at **integer scale** in the hub. Pixel art scaled by whole
  numbers stays crisp; it cannot be scaled down, so the hero's size is fixed.
- **One body type.** Hair and colour provide variety. Every additional body
  doubles the wardrobe cost permanently.
- **All classes share one silhouette.** Classes differ by colour, headgear, hair
  and effects — never by body shape. This is nearly unfixable later.
- Every layer must share an identical canvas and registration point. This is a
  discipline problem, not a difficulty one, and it is what actually breaks
  projects.
- Empty slots need defaults (bare arms, plain slate-linen tunic and dark
  trousers, ankle boots).
- **The hero sets the pixel density.** Briarwood terrain and monsters are drawn
  at 1×, with each monster's size drawn directly into its frame.

### 9.3 Art sourcing

- **Hero and all equipment: custom**, unified under **Briarwood Ink & Brass**
  with a universal 1px deep ink-plum outline (`#181425`) and rich multi-tone
  shading ramps. The base hero (`assets/sprites/chibi/body_idle.png`,
  `body_walk.png`, `body.ase`) is a 2.5-head side-profile adventurer with locked
  head stability across idle and all four walk frames so hats never jitter.
- **Armour wardrobe (30 hats, 31 shirts, 31 pants)** preserves every existing
  piece ID across `novice`, `mage`, `ranger`, and `warrior`:
  - All 30 class hats (10 Mage, 10 Ranger, 10 Warrior) are bespoke pixel-art
    headgear anchored to the 2.5-head rig's head bounds and reused across idle
    and walk, with crisp quantized `32×32` top-zone (rows 0–11) inventory icons.
  - All 31 shirts and 31 pants are traced cleanly from the base hero's exact
    per-frame torso and leg masks so garments never drift or clip during stride,
    with class details (pauldrons, tabards, arcane stoles, ranger baldrics,
    belts and brass buckles) and zone-aligned `32×32` icons (shirt rows 10–22,
    pants rows 21–31).
- **Weapons (30 templates: 10 Swords, 10 Crossbows, 10 Wands)** are custom
  Briarwood Ink & Brass pixel art with crisp quantized `32×32` inventory icons,
  in-hand idle and walk sprites anchored to the hero's forward fist (with body
  fist pixels redrawn over the grip), and three-frame `*_attack.png` animations
  aligned via `PaperDoll.hand_offsets` and per-family `release_point`s so 1px
  rarity outlines and attack effects stay clean and unclipped.
- **Boots (13 templates), Accessories (9), Class Icons (10, with 36×36 tier
  plates and 6×6 pips), Skill Icons (20), Upgrade Icons (4), and Empty Slot
  Placeholders (4)** are authored as crisp quantized native `32×32` pixel art
  (`EquipmentItem.ICON_SIZE = Vector2i(32, 32)`, `SkillFrame.ICON_SIZE = 32`,
  `ClassBadge.ICON_SIZE = 32`, `ItemIcon.icon_scale = 1`,
  `Pickup.ITEM_SCALE = 1.0`) with strict color ramps and 1px `#181425` ink-plum
  outlines so inventory cells, Store shelves, Gacha reels, Hero Select cards,
  Class Advancement cards, skill bars, and level-up cards render razor-sharp
  without low-res upscaling blur.
- **Briarwood is the visual treatment for Meadow.** Its 32px tiles
  (`assets/sprites/arena/briarwood/{ground,decor,canopy}.png` + `.ase`) feature
  dense, seamless tufted twilight meadow grass with darker shaded forest-floor
  tiles under the border trees, an organic meandering mossy packed-earth trail
  with feathered grass-tuft edges, rich floor decor (foliage tufts, clover,
  weathered blue-slate pebbles, mossy boulders, and fallen briar leaves), a
  densely overlapping wall of layered deep-spruce pine trees, chunky mossy
  blue-slate boulder/cliff outcrops and rune monoliths nestled around the
  perimeter, and a monumental 5×4 (`160×128`) mossy ruined stone archway draped
  with a royal-blue and antique-brass banner along the northern edge. The gate,
  outcrops, and floor decor are decorative; the existing arena bounds and quest
  roster are unchanged.
- **The Meadow bestiary is custom Briarwood Ink & Brass pixel art.** Layered
  LibreSprite files and right-facing 4-frame walk strips live in
  `assets/sprites/enemies/`, preserving all five internal enemy IDs at chunky
  native square frame sizes matched to the 64×64 hero, with genuine alternating
  locomotion cycles (`contact -> pass -> contact -> pass`) on all grounded
  creatures and crisp 1px `#181425` ink-plum outlines: 48px for `bamboo` (Briar
  Sproutling), 44px for `blue_bat` (Lantern Glow-Moth, flapping hover), 56px for
  `spider_red` (Moss Briar Spider, alternating multi-leg scurry), 64px for
  `panda` (Moss Bramble Brute, heavy stomping stride), and 116px for `bear`
  (Antlered Elder Timber-Bear, heavy quadruped lumber leaving >=2px transparent
  margin so `shaders/charge_outline.gdshader` renders a crisp pulsing
  ember-orange silhouette outline during charge windup and dash without
  clipping).
- **Briarwood Ink & Brass is the unified art direction** across UI, icons,
  props, backdrops, hero, equipment, bestiary, VFX, and the Meadow arena: a
  shared 1px deep ink-plum outline (`#181425`), hammered blue-slate surfaces
  (`#131726`–`#222940`), tarnished antique-brass corner brackets and trim
  (`#5e4320`–`#ebca75`), and warm parchment text (`#f0e8d8`), reserving peak
  saturation for rarity frames, gold, HP/danger bars, and combat/skill VFX.
  The arena HUD frames Vitals (with a live cropped `PaperDoll` hero bust
  portrait in its top-left brass-trimmed socket reflecting the hero's worn
  armour and class tint, separated HP/level header, bold crimson HP bar, and
  thin emerald EXP bar), the compact top-center Clock pill, top-right Counters,
  and the bottom-center SkillBar dock with native `32×32` skill icons.
- **UI, icons, accessories, dais, and backdrops are custom**, stored under
  `assets/sprites/ui/theme/`, `assets/sprites/ui/icons/`,
  `assets/sprites/accessories/`, `assets/sprites/ui/`, and
  `assets/sprites/props/` (with `.ase` sources beside backdrops and the stone
  dais).   Backdrops (`title_backdrop`, `character_select_backdrop`, `hub_backdrop`,
  `gacha_backdrop`, `hub_alcove`, `store_fitting_room`) are authored at native
  1× `640×360` pixel density, with the Title Screen pairing the twilight
  Briarwood archway clearing backdrop with a brass-accented `MINIQUEST` lockup
  and Slate & Brass `START` button, and Character Select framing its three
  uniform-width hero cards against a symmetrical lantern-lit Briarwood stone
  gate backdrop. `resources/ui/wood_theme.tres` carries the Slate & Brass theme
  (preserving its resource UID across scenes).
- Pack: **Ninja Adventure by Pixel-Boy** — CC0 (commercial use allowed,
  attribution appreciated not required). All pack sprites, UI textures, tiles,
  and monster sheets have been replaced with custom art; only
  `assets/packs/ninja_adventure/ui/NormalFont.ttf` and `LICENSE.txt` remain.
- **Boots art is custom and traced from the body.** Each of the 13 pairs is
  traced from the new 2.5-head hero's lower-leg and foot masks on every frame,
  so it cannot drift from the walk, then differs by cuffs, straps, plate shine,
  fur trim, winged accents, and Briarwood palette. Each pair's `.ase` and
  `16×16` icon sit beside its sheets under
  `assets/sprites/chibi/equipment/boots/`.
- **Weapon attack effects and skill VFX/icons are unified under Briarwood Ink &
  Brass**: `assets/sprites/effects/` holds the bold luminous electric-cyan/white
  `sword_slash`, crisp `#181425`-outlined steel-and-brass `crossbow_bolt`,
  cyan-violet `magic_bolt` and `magic_burst`, and cool dark-indigo `hero_shadow`
  (all with synced `.ase` sources) at the hero's pixel density. All 20 skill
  icons (`assets/sprites/ui/skill_icons/*.png`) and 4 upgrade icons
  (`assets/sprites/ui/upgrade_icons/*.png`) are custom jewel-toned Briarwood
  Ink & Brass pixel art with `#181425` outlines, and
  `tools/build_skill_effects.gd` builds all 32 layered Briarwood skill effect
  sheets (25 active cast/target/projectile effects + 7 looping buff auras) with
  selective 1px `#181425` ink-plum rims on impactful silhouettes, 4-band jewel
  shading ramps, faceted crystal shards, jagged shockwaves, magma/frost cracks,
  and Bayer-dithered fades.
- **Class icons are custom 16×16 Briarwood Ink & Brass pixel art**, one per
  class, in `assets/sprites/ui/class_icons/<class>.png` with `.ase` sources
  beside them and `#181425` ink-plum outlines. Each is set as `ClassData.icon`
  and shown on the hub nameplate, the hero slot cards, and the advance dialog.
  Sword-like classes are told apart by silhouette: Spellblade has arcane sparks
  and a purple grip, Duelist a thin rapier with a red-and-gold swept guard, and
  Assassin crossed daggers.
- **Tier is marked on the icon** by a `ClassBadge`: a bronze, silver, or gold
  beveled Slate & Brass plate around it (tier 0, 1, 2) on the hub and the
  advance dialog, or the bare icon with a faceted brass gem pip per tier under
  it on the hero slot cards, where a plate would crowd the card. Plate and gem
  art is in `assets/sprites/ui/tier/` (with `.ase` sources and `#181425`
  outlines). A tier past the art shows as gold until it gets its own plate.
- Code can proceed immediately with placeholder layers. The architecture is
  what matters; art drops in later without code changes.

### 9.4 Engine settings

Unchanged: 640×360 base (1280×720 windowed), `canvas_items` stretch, Nearest
filtering, `gl_compatibility` renderer. Desktop keyboard first, web export kept
working.

## 10. Version 1 scope

In:
- Paper-doll hero with its Armour layers (hat, shirt, pants), Boots layer and
  Weapon layer wired.
- Arena run: movement, auto-attack, auto-target, a roster of four enemies and a
  final elite ramping, damage, critical hits, death, retreat, off-screen threat
  indicators, a fixed-length win, run-end summary.
- In-run level ups and the choose-an-upgrade overlay.
- Item and gold drops with pickup, in all four equipment kinds.
- Gacha packs, the store and selling (section 5.7).
- Hub with hero, equipment and start-quest.
- Platformer run: timed vertical climb, quickening ledge crumble and a score summary.
- Save with three hero slots.

Out until later:
- Tier-3 class advancements.
- Hardcore heroes.
- Audio.

## 11. Still undecided

- **Whether a Spellblade reached via Warrior and one reached via Mage should be
  the same class.** Growth accumulates along the lineage, so today they are not:
  the Warrior route carries STR and VIT growth, the Mage route INT and VIT. Same
  name, different character. Possibly a feature, possibly confusing — the
  alternative is for an advancement to normalise growth rather than add to it.
- The final shape of the difficulty ramp (it starts linear), and the
  START_PER_LEVEL and START_CAP values in section 4. Whether four enemy types are
  enough variety for the meadow, and whether later quests want their own rosters.
- The generic in-run upgrade pool is four placeholders (section 6.4): speed,
  damage, a heal and pickup radius. Screen clears and the like are not built.
  Run-to-run variety before tier 2 still leans mostly on it.
- Whether an in-run skill level should be able to pass the max a hero has trained
  the skill to; today the cap is the skill's own (5) for both.
- Whether `health_per_vitality` alone is enough to make a Mage feel fragile.
- Cooldown reduction stacks from skill levels, the accessory slot (capped at 40%)
  and Arcane Surge against only a 0.2s floor. Still a place for a build to break
  the game.
- Whether single-target skills survive contact with a real swarm. The balance
  numbers assume an area skill touches three enemies and a single-target skill
  one; if a swarm is denser, single-target skills are dead.
- Item list. (The xp curve is in 6.6.)
- **What keeps a hero playing at the max level.** XP stops at level 30, so the
  endgame has to come from elsewhere: the gear chase (rarity tiers and gacha), build
  variety (hybrid classes, skills), and fresh heroes in the other slots. None of
  these exist yet. Difficulty tiers, which many games use here, are ruled out by
  pillar 2. Whether the cap should rise, and whether a post-cap track is needed,
  waits on seeing play.
- Gacha pack prices, odds and guarantees are placeholders (section 5.7), as are
  the sell fractions and the five-item merge. Whether packs should be split by
  slot, or offer a rate-up on one item, is open.
- Whether gold has sinks other than gacha, the store and skill resets.
- Whether the Elder Bear is the right elite and whether it deserves more than one
  item, or a different attack than walking into the hero.
- Whether the way difficulty shifts loot rarity (section 6.5) rewards high-level
  heroes too much, given that they also start further along the ramp.
- Whether an Accessory is drawn on the hero, given that visible gear is a pillar.
- Whether a player can re-roll an Armour item's look, and at what cost. The store's
  armour tab already lets a player pick pieces, so this and the store's
  assembled sets should be decided together.
- Whether weapons of one type should be restricted by hero level now that every
  template can drop in runs, or whether a drop should lean to the hero's build.

**None of the balance numbers are anchored.** `tools/smoke_arena.gd` plays the
arena headless with a crude bot (it advances class, splits free points between STR
and VIT, spends skill points, closes in on enemies and backs away from them) and
gives a baseline with no gear: a level 1 hero dies at about 1:40, level 5 at
2:00, level 10 at 2:20, level 20 at 2:45 (sometimes killing the elite) and level
30 mostly at about 2:30, sometimes winning. That matches the intent that levelling
helps without trivialising the run, but a bot says nothing about how it feels to
play, or how gear changes it, so every number here still wants real play.
