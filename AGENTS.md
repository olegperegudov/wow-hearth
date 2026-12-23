# Hearth, for AI agents

A World of Warcraft addon for the **WoW Forever** client (interface 16001). Plain Lua, no build step.

## Install or update for a player

1. Download https://github.com/olegperegudov/wow-hearth/releases/latest/download/Hearth.zip
2. Find the game folder. The addon goes to `<World of Warcraft>/_forever_/Interface/AddOns/`.
3. Replace the folder `Hearth` there with the one from the zip. Settings live in `WTF/`, do not touch them.
4. Check that `AddOns/Hearth/Hearth.toc` exists. Its `## Version` is what is installed now; compare it with the latest release tag.
5. The player types `/reload`, or restarts the game after a first install.

## Read the code

- `Hearth/Hearth.toc` lists the files in load order.
- `CHANGELOG.md` says what changed in each version.

The code here is a copy made at release time. A pull request is welcome as a proposal: the change is applied at the source and comes out with the next release.
