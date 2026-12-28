<p align="center"><img src=".github/dps-logo.svg" alt="DelPerroSands" width="360"></p>

# dps_gangwars

Gang presence for Qbox servers on FiveM for GTAV Enhanced.

**Status:** Starts clean. Not yet tested in game.

Rewritten from dps-gangwars 2.3.1.

## What it does today

Presence only. A crew has fixed posts and short beats. The server spawns it, so every player sees the
same people in the same places.

There are no wars, no corners and no drive-bys yet. There is nothing to click, no
blip and no key.

- A crew member behaves like a person (`dps_npc`): two of them talk in turns, others look around, rub their hands, check the time.
- Some walk a beat. Sal goes round his tables, Vinnie checks the club door, two soldiers walk their block.
- When somebody has a gun out in Little Italy, the soldiers within 60 m turn to it, step forward and draw. They do not shoot unless it comes to a fight.
- A member who gets pushed off the post walks back.
- Soldiers leave players alone. Hit one and up to three of them beat you up with their fists.
- They warn you before they shoot: when you have a weapon in your hand, a soldier goes down, or one is losing badly, they put their guns on you and say so. You get 6 seconds.
- The warning is spoken (`dps-voice`, recorded once) and floats over his head (`dps_chat`). Without those two you hear the shout of the game itself.
- Back off or put the weapon away and they let you go. Hit one again, or stay close with a weapon, and every soldier within 60 m shoots.
- Hurt a soldier with a weapon and there is no warning. A punch alone never gets you shot.
- They stop when you are down, when you get 80 m away, or when you have not hit anybody for 40 seconds. The server decides all of this, so every player sees the same fight.
- Contacts are the named faces. You can hit them but not kill them. They do not flee and do not fight: the soldiers do that for them. Rocco is the exception, he fights.
- Hit the boss and every soldier within 90 m comes for you. Nobody warns you when that escalates.
- Crew peds are registered with `dps_npc`, so `dps_lootpeds` will not let anyone rob them.

## The Little Italy crew

Twelve members of the Italian Mob, in five places.

| Where | Who | Kind |
|---|---|---|
| Pizza shop tables | Sal, pizza shop owner | Contact |
| Pizza shop tables | Frankie Numbers, bookie | Contact |
| Pizza shop tables | Paulie, capo | Contact |
| Pizza shop tables | Aldo Marchetti, boss | Contact |
| Pizza shop tables | One soldier | Soldier |
| Night club | Vinnie, club manager | Contact |
| Night club | Doorman | Soldier |
| Point 1 | Two soldiers | Soldier |
| Point 2 | Two soldiers | Soldier |
| Point 3 | One soldier | Soldier |

At the pizza shop Frankie and Paulie talk, and so do Aldo and his soldier. Sal walks between the tables.

The capo and one soldier use stock ped names that never spawn on the street: `u_m_m_vince` and `u_m_y_proldriver_01`. On the DPS server a model pack streams mob suits over those names. Without such a pack they show as the stock peds. Change `model` in `config.lua` to use any other ped.

## How spawning works

1. The server checks every 2 seconds how far each player is from the crew centre.
2. A player within `SpawnRange` makes the crew spawn.
3. The server first asks `dps_npc` for ped budget. It spawns as many members as it is granted,
   in list order. Contacts are first in the list.
4. Each ped is registered with `dps_npc`.
5. A member who dies or goes missing is replaced after `RespawnAfter` seconds, while the crew
   is spawned. The body is removed at that moment.
6. When nobody has been within `DespawnRange` for `DespawnAfter` seconds, the crew is removed
   and the budget is handed back.
7. When the resource stops, every crew ped is removed.

A member whose ped does not appear is skipped. The console gets one line, and the server tries
that member again after `RespawnAfter` seconds.

A player's game only does one thing: when it controls a crew ped, it puts that ped on its post.
It sends nothing to the server.

A crew ped carries one state value, `dps_gang`. It only says which crew and which member the
ped is. The post, the beat, the behaviour and the weapon are read from the config on the player's game.
A ped whose model does not match that member is ignored.

## Settings

All in `config.lua`.

| Option | Default | Meaning |
|---|---|---|
| `SpawnRange` | `120.0` | A player this close to the crew centre, in metres, spawns the crew |
| `DespawnRange` | `200.0` | Nobody this close, in metres, starts the removal clock |
| `DespawnAfter` | `60` | Seconds with nobody near before the crew is removed |
| `RespawnAfter` | `600` | Seconds before a dead or missing member is replaced |
| `Crews` | one crew | The crews, by key |

### A crew

The key, here `mob_little_italy`, is also the area name for the ped budget.

| Field | Meaning |
|---|---|
| `gang` | A gang id from `dps_npc`, for example `'mob'` |
| `label` | The name staff see in `/gangstatus` |
| `centre` | A `vector3`. Ranges are measured from here. |
| `members` | The members, in spawn order |

### A member

| Field | Meaning |
|---|---|
| `coords` | A `vector4`: the post, and the heading. Heading 0 faces north, 90 faces west. |
| `model` | The ped model name |
| `does` | A role from `dps_npc`: `mob`, `guard` or `talker` |
| `talk`, `side` | For a `talker`: the number of the pair, and side 1 or 2 |
| `beat`, `stay` | Places to walk to in straight clear lines, `{ vector4, milliseconds }`, and how long to stay on the post in between |
| `role` | A short text, for example `'soldier'` or `'Capo'` |
| `contact` | `true` for a named face. Leave out for a soldier. |
| `name` | The contact's name |
| `person` | The id of a back story in `dps_ainpcs`. With it players can talk to them, when that script runs. |
| `weapon` | A weapon name for a soldier. Leave out for no weapon. |

### Add a member

Add a line to the crew's `members` list. Put contacts first, so they keep their place when the
budget is short.

`dps_npc` allows 12 script peds in one area by default (`dps_npc_area_cap`). The Little Italy
crew uses all 12. Raise that number before adding a member there.

### Add a crew

Add a block to `Crews` with a new key. Give it `gang`, `label`, `centre` and `members`. A crew
with an unknown gang or a broken member is left out, and the console says why.

## The staff command

| Command | What it does |
|---|---|
| `/gangstatus` | Staff only (`group.admin`). Shows for each crew whether it is spawned, how many members are alive and the ped budget granted. |

It also works from the server console.

## Install

1. Put this folder in your server's `resources`.
2. `ensure dps_gangwars` after `ox_lib` and `dps_npc`.
3. Look for this line in the console:

```
[dps_gangwars] v3.0.1 ready: 1 crews, 12 members
```

## Needs

- `ox_lib`
- `dps_npc`
- OneSync

## Planned

- Fights every player sees the same
- Wars
- Corners
- Talking contacts with trust

## Credits

Made by [DaemonAlex](https://github.com/DaemonAlex) for DelPerroSands. Built on the ox and Qbox stack.

## Licence

MIT. See `LICENSE`.

## Recent changes

- **3.5.0** Lenny is on the street, in sight of the pizza shop. Not yet seen in game.
- **3.4.0** Hit the boss and every soldier comes. Rocco can be talked to. Named people can be hit, not killed. Not yet seen in game.
- **3.3.0** Fists first, then a warning, then guns (`server/fight.lua`). Not yet seen in game.
- **3.2.3** Rocco has another face. Not yet seen in game.
- **3.2.2** Tells `dps_ainpcs` who a contact stands with, so that one can say a line too. Not yet seen in game.
- **3.2.1** The man who stands with the boss is Rocco. Not yet seen in game.
- **3.2.0** The boss has a name and is a contact now. Aldo, Paulie, Frankie, Sal and Vinnie can be talked to through `dps_ainpcs`. Not yet seen in game.
- **3.1.2** The crew no longer starts half in the ground: held still at the right height until the floor under them has loaded. Not yet seen in game.
- **3.1.1** One soldier at the pizza shop has another face; the old one now guards the restaurant terrace. Not yet seen in game.
- **3.1.0** The crew moves: conversations, beats, and soldiers who step forward when a gun is out. `scenario` in the config is now `does`. Not yet seen in game.
- **3.0.1** All 12 members have a face of their own, and the five at the pizza tables stand on clear floor. Not yet seen in game.
- **3.0.0** Rewritten from dps-gangwars 2.3.1 as a small server-owned resource. Presence only: the Little Italy crew. The framework bridge, the wars, the corner events and the drive-bys are gone for now.
