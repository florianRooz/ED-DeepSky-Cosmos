# ED Deep Sky — Cosmos

A free, noncommercial deep-sky visual add-on for **Elite Dangerous: Odyssey** — a Christmas project from VRFlorian.

Cosmos adds 512 real optical galaxy images at catalogue-based directions, plus an optional layer of 1,000 faint catalogue-based galaxies. It preserves the game's stars, Milky Way and original background. The project is independent of Reactive Cockpit.

## Current build

**1.2.0 RC2** — successfully tested on the developer's VR installation. Further hardware, flat-screen and clean-install validation is welcome. This is an independent visual add-on, not an official Frontier product.

Use the versioned installer ZIP from [Releases](../../releases), rather than GitHub's automatically generated source archive.

## Installation

1. Close Elite Dangerous and any graphics-mod helpers.
2. Extract the entire release ZIP to its own folder.
3. Run **Install.cmd**, confirm the Odyssey folder and type `INSTALL`.
4. Launch Elite as usual. On first installation, 512 galaxies are enabled in showcase mode.

Windows and an existing compatible EDHM/3DMigoto hook are required. No extra injector, launcher, Python or background process is installed. The installer targets a single recognized active 3rdPartyMods include, including the compatible Atmospheres setup. It makes no changes to the game DLL chain or root configuration. ReShade, ED-UP and Reactive Cockpit were present in the developer's testing environment; other configurations still need validation.

To remove Cosmos, exit the game and run **Remove.cmd**. Read the included [installation and troubleshooting guide](src/README.txt) before updating from the earlier test builds.

## In-game controls

Hold **Ctrl + main Enter**, then tap the number.

| Shortcut | Action |
|---|---|
| Ctrl + Enter + 4 | Real angular size (contrast enhanced) |
| Ctrl + Enter + 5 | Showcase size |
| Ctrl + Enter + 6 | Cycle 128, 256, 512 and 1,512 added galaxies |
| Ctrl + Enter + 7 | Disable the added galaxies |

Your chosen mode, density and enabled state persist on normal game exit. Lower densities are recommended on slower hardware; the first startup can take longer as shaders compile.

## Science and credits

The 512 photographed galaxies use real Pan-STARRS1, DESI Legacy Imaging Surveys and DSS2 optical survey cutouts at catalogue-based sky positions. The optional 1,000 faint galaxies are procedural representations of catalogue entries rather than individual photographs. Contrast is enhanced for visibility; the sky is referenced to the Solar neighbourhood and does not model far-travel parallax.

The full installer contains the survey provenance, original catalogue, credits, data licenses, textures and validation information. See [CREDITS](src/CREDITS.txt). Survey and catalogue data remain subject to their own terms; the code and original assets are distinct from third-party data. The repository is initially private pending the final public redistribution and code-license review.

## Repository layout

- `src/`: installer source, rendering shaders, configuration and build/validation scripts. Binary atlas and catalogue/provenance files are included in the exact versioned release archive, not in this source-only tree.
- Releases: complete tested Windows installer ZIP.

For bug reports, include the Cosmos version, whether you use VR or a monitor, GPU, other graphics mods, and the behavior of the four hotkeys. Do not post personal paths or private logs without checking them first.

Fly safe, commanders. o7
