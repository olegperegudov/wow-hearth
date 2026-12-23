<p align="center">
  <img src="docs/logo.png" width="160" alt="Hearth logo" />
</p>

<h1 align="center">Hearth</h1>

<p align="center">See how much rested XP every alt has, and who is ready to level at double XP.</p>

<p align="center">
  <b>Level your alts on rested XP only</b><br/>
  <b>Just log in the one on top</b>
</p>

## Get it

<p align="center">
  <a href="https://github.com/olegperegudov/wow-hearth/releases/latest/download/Hearth.zip"><img src="https://img.shields.io/badge/Download-Hearth.zip-c8901a?style=for-the-badge" alt="Download Hearth.zip" /></a>
</p>

1. **Unzip** it into `World of Warcraft/_forever_/Interface/AddOns/`. You should end up with `AddOns/Hearth/Hearth.toc`.
2. **Restart the game**, or type `/reload` if you are updating.
3. **Type `/hearth`, then log in each alt once so Hearth can read it.**

Or hand it to your AI agent: *"Install the WoW addon github.com/olegperegudov/wow-hearth"*. Updating is the same request again. Every version is on the [releases page](https://github.com/olegperegudov/wow-hearth/releases).

## Who is ready, at a glance

One row per character: rested XP as a share of a level, where the character sleeps, and how long until it is ready or full. Most rest on top. Anyone left outside an inn is marked, because rest builds four times slower there.

![The rested list](docs/screenshots/rested.jpg)

## You decide what "ready" means

One full level of rest by default. Size of the window, hiding top level characters and the key are here too.

![Settings](docs/screenshots/settings.jpg)

## Good to know

- The game tells an addon the rest of the character you are playing, nobody else's. For the others Hearth estimates it by the Classic rules: 5% of a level per 8 hours in an inn or a city, four times slower outside, 150% at most. The exact rate on WoW Forever has not been measured yet, so log in to see the real number.
- Only characters on the realm you are playing on are shown.
- `/alts` opens it too. A key: Esc > Options > Keybindings > AddOns > Hearth. Right-click a row to forget a character.

## Something wrong, or missing?

[Open an issue](https://github.com/olegperegudov/wow-hearth/issues/new/choose). A screenshot and one line on what you expected are plenty. Issues are read, and they decide what comes next.

## More

What changed: [CHANGELOG.md](CHANGELOG.md). Made for WoW Forever, free, MIT license.

<sub>World of Warcraft is a trademark of Blizzard Entertainment. This is a fan-made addon, not affiliated with Blizzard.</sub>
