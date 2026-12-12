# Random Map Ladder

A game mode for Trackmania (2020), as an Openplanet plugin.

A ladder of random maps from Trackmania Exchange. Every map gets a timer and a
medal you need. Drive it in time and you climb (two levels if the medal was two
better than needed), run out of time and you fall. Below level 1 the run is
over. The plugin only reads from the game.

## Why

RMC hands you a random map and no reason to drive it properly. I wanted the
opposite: something that makes you read the map, warm up, and then beat it
against a clock. The medal ladder keeps that honest at every skill level, and
the timer shrinking past level 10 is there because maps above level 10 should
feel riskier than the ones below them.

## Rules

The medal you need goes up with the level:

- 1 to 3: Bronze
- 4 to 6: Silver
- 7 to 9: Gold
- 10 and up: the author time

The window spells out the rest under "How it works" so nobody has to memorise
any of this, but it helps to know a few things before your first run.

Every map gets a timer of 6 times the author time, never shorter than 2:00 and
never longer than 10:00. All three numbers can be changed under Settings >
Time per map. A run keeps the settings it started with, so turning them down
does nothing to the run you are already in.

If the time runs out one medal short of what you needed, from level 4 you get
a hold: the level stays, the map changes. Further down, or missing by more
than one medal, you drop a level. Past level 10 the timer shrinks by half an
author time per level, down to twice the author time. The world record of a
map shows from level 10 and beating it gives a crown, but a crown never pulls
you up a level, you can climb to 40 without ever touching one, they only count
in the score once the run is done.

You start with one skip token and get another for every 5 maps cleared, three
at most. A map that cannot be driven at all, a corrupt download for example,
is skipped for free. Loading another player's ghost spoils a map, and a
spoiled map can only be skipped or fallen off. Your own PB ghost does not
spoil anything.

The run goes to disk after every map. A crash mid-map counts as a fall when
you continue, which is harsh, but nobody knows what happened on a map you
didn't finish. Runs rank by highest level, then crowns, then maps cleared,
then total time. Your best run on this PC is kept, with its climb chart.

## Maps

The search is RMC Standard's: race maps only, author time up to 3 minutes,
uploaded a while back, with records, none of the tags RMC leaves out, no
impossible, low effort or untagged maps, none twice per run. Medal times the
mapper made easy fall back to the Trackmania defaults.

## Install

Grab `RandomMapLadder.op` from the releases and drop it in `OpenplanetNext\Plugins`,
restart the game, and open it from Plugins > Random Map Ladder. Openplanet
has to run in Developer signature mode (it's unsigned) and you need Standard
or Club access, since the plugin loads downloaded maps.

Saved runs and your personal best live in
`OpenplanetNext\PluginStorage\RandomMapLadder`; deleting that folder is the
only way to clear them.

### From source

For poking at the code: `install.ps1` copies the current folder into the
Plugins folder (hot-reload it with Developer > Reload plugin instead of
restarting), and `pack.ps1` rebuilds the `.op`.

## Data

Only map lookups leave your machine: one TMX search per candidate map, the
impossible-map list once per session, an occasional WR lookup at Nadeo.
Nothing is uploaded anywhere, everything it keeps are two JSON files in
PluginStorage.
## Status

Works in game as of 11/12/2026. If something explodes, open an issue.

## Known bugs

- I edit those save files by hand more than I should. Most of a file shrugs
  off a bad edit, but an outcome or medal number bigger than the list it gets
  indexed against makes the run window throw on every draw, and only deleting
  `OpenplanetNext\PluginStorage\RandomMapLadder` clears it. Haven't made that
  one fail nicely yet.
- Starting a run right after alt-tabbing back in, before the Nadeo sign-in
  has settled, gives you a "This account can't load maps" and nothing
  happens. Wait a moment, press start again.
- When TMX is down the window admits it, but it won't retry on its own. Once
  the site recovers you have to press start yourself.

## What's next

An online leaderboard. The ranking rules and the run files are already written
for it; the server and the window for it are not.

## Credits

The map search, the filters and the way the game is read follow
[RMC](https://github.com/GreepTheSheep/openplanet-MXRandom) by Greep and
contributors, GPL-3.0; parts of `src/Game.as` and `src/Maps.as`, the medal
pictures and the Digital-7 Mono font are taken from it, which is why this is
GPL-3.0 too, see `LICENSE`. Maps from
[Trackmania Exchange](https://trackmania.exchange).
