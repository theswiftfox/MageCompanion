# Mage Companion

Small World of Warcraft addon (Forever client) with quality-of-life helpers for
mages. It only loads for mages.

## Features

### Comprehension bar

Shows your Comprehension skill as a bar on screen.

![Comprehension bar](screenshots/comprehension-bar.png)

### Conjured water/food tracker

Two icons showing how much conjured water and food you carry. The tooltip
breaks the total down by rank. Click an icon to cast the conjure spell (only
outside combat).

![Conjured tracker](screenshots/conjured-tracker.png)

### "MC Food" macro

A character macro that always uses your highest known Conjure Water/Food rank:

- no modifier: drink/eat your conjured water and food
- `Alt`: cast Conjure Water
- `Shift`: cast Conjure Food

![MC Food macro](screenshots/food-macro.png)

### "MC Scroll" macro

A character macro that casts Comprehend Scroll on the first scroll in your
bags.

### Shield bar

Shows the absorb left on Ice Barrier, Frost Ward and Fire Ward, with a timer
strip underneath for Mana Shield.

## Installation

1. Download `MageCompanion-<version>.zip` from the
   [latest release](https://github.com/theswiftfox/MageCompanion/releases/latest).
2. Extract it into `World of Warcraft/_forever_/Interface/AddOns/`, so that
   you end up with `_forever_/Interface/AddOns/MageCompanion/MageCompanion.toc`.
3. Restart the game or `/reload`.

## Usage

`/mc` opens the options panel. Each frame can be dragged while unlocked.

| Command | Effect |
| --- | --- |
| `/mc food on\|off` | Toggle the "MC Food" macro |
| `/mc scroll on\|off` | Toggle the "MC Scroll" macro |
| `/mc bar on\|off\|reset` | Toggle / reset the comprehension bar |
| `/mc conjured on\|off\|reset` | Toggle / reset the conjured tracker |
| `/mc shield on\|off\|reset` | Toggle / reset the shield bar |

Turning a macro off leaves the existing macro alone. Settings are saved per
character.
