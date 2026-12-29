# Hex war

A small simultaneous-turn war game with BAR's numbers: one ground unit (Incisor), growth tiles, lab tiles, no fog.  It is for finding out
**where units should stand, how to get them there, and what that looks like**.  Plan and the user's decisions: 2026-12-28.

```
python hexwar/play.py                                   the page: play, watch bots, replays, the three pictures
python hexwar/online.py [--local]                       two people: prints your link and the one to send
python hexwar/check.py [part ...]                       does it do what is written here?  ~100 s for everything
python hexwar/position.py compare lump halves           two placements against each other
python hexwar/position.py best | whatif                 the pictures as text
python hexwar/study_fronts.py                           the first study
hexwar/.venv/Scripts/python hexwar/check.py gym reward  the gymnasium part (needs the venv)
```
The venv: `python -m venv hexwar/.venv`, then `hexwar/.venv/Scripts/python -m pip install gymnasium numpy`.  Everything else needs only numpy.

## Two players (`online.py` + `online.js`)
Each sees the board turned so they are blue on the left.  Orders are given at the same time and hidden from the other side; a turn is played when both press Space or the clock (default 3 s; the host picks it under New game) runs out.  P pauses, and the game waits while a page is closed.
It runs on this PC, which has to stay on; Tailscale Funnel gives the public link (switched on once in the Tailscale account).  Links are new each start, and whoever has the second one takes that seat.  No bots, what-if or placement pictures here; the turn-back map works.

## Rules
- **Hexes, 258 elmos apart** (the area of the 30x30 mex grid).  An Incisor crosses one in 3.03 s = **1 turn**; 400 turns = 20 min.  Maps: `small` 17x13, `fmp` 48x55.
- **Money is meq** (metal + energy / 13.6).  Incisor 201, con 299, growth 4 quarters of 359, lab 4 quarters of 636 (`python bar_values.py` prints all).
- **Growth is built in quarters**, each earns once it stands.  Build time = work / build power: the con 95, finished quarters 50 each, a lab next door 800.
- **What a con spends on growth a turn** (way there included, `HexWar.con_work`): 126 beside a lab, 168 beside a lab and two full growth tiles, 52 / 78 / 103 beside one / two / three full growth tiles, 21 alone 3 hexes out.
- **Labs are built in quarters too** (user): one quarter makes a unit or a con every 4 turns, a full lab one a turn.  While a lab is being built, its finished quarters either make units or help build the next one (200 build power each), not both.  They always help tiles next door.  Shot-down quarters are gone until built again.
- **Cons are one number:** that many tiles can be under construction at once.  A lab turn makes an Incisor or a con (more turns if it is not full).  An enemy on a tile being built kills the con and the open quarter.
- **Each turn:** orders, move, shoot, build.  Any part of a stack goes to any neighbour hex.
- **10 units of a hex shoot,** at neighbouring hexes; more units on it are only health.  Units first, or buildings first if told so.
- Both sides never share a hex.  You may enter one they fully leave.  Swapping places: both stop.  Both into an empty hex: the larger gets it, a tie nobody.
- **Buildings are in the way of the enemy.**  You can step onto the edge of their growth or lab tiles, but not from one of their tiles to the next until the one you stand on is dead (user).  Your own tiles are open to you.
- An enemy on a lab stops it.  No lab and no growth left = lost.  At the last turn 10% ahead on phi wins.

## No raids, only fronts
Every group is a front with a strength.  It may go wherever it can be, shoot, and still get home before enough of theirs are in the way.  A weak front is the same thing with fewer units (user).

## Position
- **Worth** = our phi lead after 50 turns, played out many times by three kinds of bots.  Each pair of players plays the position from both sides, so the better player cancels out.
- **What-if map:** a group stands somewhere else; each hex is averaged with its neighbours.  Outlined = the three kinds agree and it is more than two errors.
- **Best placement:** moves our units about against a fixed enemy, then plays the best again with new luck.
- **Best growth spot:** starts the next growth tile on the 12 free hexes where it is full soonest and plays it out (~20 s).  It mostly agrees with "where it is built fastest" (correlation 1.0 at the start, 0.8-0.85 at turn 40 in one game).
- **Turn-back map:** exact, no playing out.  Checked against an enemy that knows the whole way.
- **Threat bands (user):** on the page the dark of that map is graded 1-5 by nearness to their base; green = gets there first and can get away (not: all the way home; their labs' future units not counted).  Ring = if they let us stand there a way in opens; cross = no way out if they come now.  `studies/2026-12-28_hexwar_dark_ground.md`.
- **Limits:** a worth is only as good as the bots.  They are careful, so equal armies often just face each other, and one placement seldom moves phi by more than 0.05.

## Reward (`value.Reward`)
Discount x lead after - lead before, + 1 / 0 / -1 at the end; the lead counts as 0 once the game is over, so it does not change which play is best.
- **phi:** on.  In bot games to 10:00 the later winner is ahead on it 81% of the time.
- **reach** (who holds the valuable places): **weight 0.**  It followed the played-out worth with 30 units a side (correlation 0.41-0.47 on two sets of 86-90 positions; 0.15 in a smaller check) but not with 60 (-0.08).

## Training (`env.py`, `net.py`, `ppo.py`)
Full games with building on (user: without eco to kill and protect there is nothing to learn).  Needs PyTorch; `ppo.py` says how to run it.
- **Sees** (`env.facts`): per hex, for each side: units, guns, hurt, growth quarters, lab quarters, unit being made, health, what is being built, turns left; per game: money, income, army, cons, phi lead, time left.  Always from its own corner.
- **Chooses** (`env.masks`), only where it changes something: a move per stack (stay, or 6 ways x all / half / quarter / one); units or buildings first, only where both are in reach; what each lab makes; one new tile a turn, at most 4 hexes from our buildings, or none.  Before, 83% of an untrained player's openness was the units-or-buildings choice on empty hexes.
- **Extra pictures did not help** (`net.GROUPS`, off): who can shoot or be here in 3 / 6 turns, eco near, turns to build.  Judging a position 30 turns ahead 0.68 explained with and without; copying the front bot's moves 74% with and without.  Of the plain inputs only the totals (army, income, phi lead) mattered in the blanking test: 0.62 without them against 0.67.  Six blocks, small map; a larger map may differ.
- **Starts** from turn 0 or from the middle of bot games seen from either side.
- **First runs (2026-12-28, 10 min each, one run each, 32 test games a bot), won against eco / rush / front / fronts2 / weak:** from scratch 6 / 0 / 0 / 0 / 0; copy of the front bot 6 / 75 / 3 / 6 / 3; copy + PPO (`better2`) **100 / 100 / 97 / 100 / 97**.  With `--warm`, only the value part learns first; before that fix the copied play was scrambled (`better`: 100 / 100 / 22 / 9 / 9).
- **How it wins:** early pressure in stacks of 1.9 (the bot it copied: 6.5), 6.5 guns firing against 3.1, no eco lost, over by turn ~70 with one lab and 1.5 cons.  It has only met these bots, which guard their eco badly: not yet shown to be good play in general.
- **Self-play (`own`, 10 min from `better2`):** beats better2 1023 of 1024, but only 75 / 72% against front / weak (better2: 97 / 97), eco and rush 100, fronts2 88.  Another early all-in, not positioning: it ends with 0.5-1 cons and 10 growth quarters.  **Small groups out in the bands (`study_split.py`): the user 64% of turns, own 7-14%, better2 2%, front bot 0%.**
- **Watch them:** `play.py`, players "trained: better2", "trained: own".

- **On the graphics card:** `gpu.py` is the rules, the view and the choices again in PyTorch, about 77,000 turns/s (rules, view and random choices, no network); in training a round of play takes 2 s and learning from it 6 s; `check.py gpu` plays the same orders in both and compares.  Change a rule in `core.py` and it must be changed there too.

### The strongest player (`selfplay.py`, `colab/`)
Against itself, older selves and the players in `games/ppo`, all on the graphics card, no steering towards a style (user: "as strong as it can be").
- **In Colab:** `python hexwar/colab/bundle.py` makes `hexwar_bundle.zip`; open `colab/train_hexwar.ipynb` in Colab and follow it.  It saves to Drive and carries on after a disconnect.  Put `strong_best.pt` in `games/ppo/`: the page lists it.
- **Here:** `python selfplay.py train --hours 1`, then `python selfplay.py pick`.
- **It starts from `strong0`**: 64 x 6, taught by `own` for 2.5 min, then about 25 min of play here on the small map.  Beats own 96-100 of 100, and each kept version beats the older ones.  Against eco / rush / front / fronts2 / weak: 100 / 100 / 100 / 100 / 91.  A network of another size first learns from it for 5 min.  One network fits both maps: train on small, carry on with `--size fmp`.
- **Big map:** about 12 times slower per turn.  Play carries over: trained only on small, it already beats own 81% there; 10 more minutes on fmp gave 14 won, 84 drawn, 2 lost of 100 against itself before.
- **Change per round (kl) 0.03, not 0.1:** the careful one won 76% against the bold one after 4 min each (one run each).
- **Opponents:** about 65% of the games against itself; the rest on four tables, those that still beat it drawn more often.
- **Sharp choices:** always near the likeliest choice (x3) froze both sides: 94% draws in games to 20:00, while the same two players choosing normally had 3% draws.  So training and tests choose normally, and `pick` measures how sharp the finished player should choose.
- **Memory:** a card that runs out does not stop, it gets 7 times slower.  Games and batches are sized by what is free.

## Files
`bar_values` numbers and knobs, `core` rules (many games at once), `value` phi / reach / reward, `routes` races and move-to orders, `bots`, `position`, `env` gymnasium (`facts` is where fog would go), `net` the network, `ppo` first training, `selfplay` + `colab/` the strongest player, `gpu` the rules on the graphics card, `study_*` studies, `play` + `play.html`, `check`.

**Fitted or guessed:** `GROWTH_SHARE` 0.55 (income doubles in 1.73 min; BAR 1.7-2.5), `FIRE_SHARE` 0.6, `GUNS` 10 (the user).
