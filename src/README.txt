ED DEEP SKY — COSMOS
1.2.0 RC2 | Windows / Elite Dangerous Odyssey
=============================================
A standalone visual add-on for an existing compatible EDHM/3DMigoto hook.
512 real optical galaxy images, plus 1000 small catalogue-based galaxies.
Image credits: PS1 Science Consortium / MAST / STScI;
Legacy Surveys / D. Lang (Perimeter Institute); DSS / STScI / NASA;
CDS / CNRS / Universite de Strasbourg. Full credits: CREDITS.txt.
No original stars, Milky Way, built-in galaxies, HUD or game DLL replaced.
Works independently of Reactive Cockpit. EDHM or a compatible hook is
required; this package does not install a graphics injector.

QUICK INSTALL
1. Close Elite and graphics-mod helpers.
2. Extract the entire ZIP into a folder, then double-click Install.cmd.
3. Accept the detected Odyssey game folder or enter the folder containing
   EliteDangerous64.exe. Type INSTALL to confirm.
4. The installer checks the new small shaders in isolated Windows D3D
   compiler processes, then adds a single self-contained mod folder.
   No Python, download, background process or launcher is required.
5. Launch Elite as usual. On first install, 512 showcase galaxies are on.
   Select your preferred size and number using the four hotkeys below.

If access to the game folder is denied, use Run as administrator on
Install.cmd; do not disable Windows security. The script uses a process-
local execution-policy override for its own PowerShell script only.

FOR EXISTING 1.1.1 / 1.1.2 TESTERS
If the installer recognizes the exact banked test and its optional
smudge update, it preserves that directory as a backup next to the game
folder before installing 1.2.0. No earlier state or user config is erased.
It prints the backup path. If your test contains unexpected files or
modified configs, stop: use Restore_512_Only.cmd from 1.1.2 (if present)
and Remove_Catalogue.cmd from 1.1.1, then run Install.cmd again.
Do not install multiple Deep Sky versions simultaneously.

FOUR HOTKEYS (HOLD CTRL + MAIN ENTER, THEN TAP THE FINAL NUMBER)
4    Real angular size (still contrast-enhanced).
5    Showcase / play size (the tested enhanced compact presentation).
6    Cycle added galaxies: 128 -> 256 -> 512 -> 1512 -> 128.
7    Turn OFF the added galaxies, retaining your last size and count.

All four density levels work in both size modes. 1512 includes all 512
photographs and the 1000 smaller smudges. 4, 5 or 6 re-enables the mod.
Density affects the number of additive sky passes; choose 128 or 256
on slower systems. Original game sky remains on in every mode.

SET AND FORGET
3DMigoto's native persistent variables record the enabled state, size
and density in its existing user configuration upon normal game exit.
Your next launch should use the same preferences. No extra app or
manual file editing is needed. A forced termination/crash may lose
unsaved settings; changing the active hook/config include path can also
change the persistence namespace. Do not wipe shared user settings.

TESTING AND TROUBLESHOOTING
The existing 512 showcase banks and 1000 showcase smudge shader/texture
are byte-identical to the successful private VR test. The additional
real-size bank variants use the same bounded 128-galaxy rendering path.
The first startup may be longer due to compiling separate shaders.
1. Check 5, then press 6 to cycle all four density levels.
2. Select 4 and compare actual sizes in each density level.
3. Choose 5 and 1512 (or your preferred settings), exit Elite normally,
   restart, and verify your choice persists. Test 7 and restart too.
4. Compare VR FPS to 7. Reduce count if needed.
If startup freezes, do not repeatedly relaunch. Exit, preserve
d3d11_log.txt, then run Remove.cmd. If your old test was backed up,
after removing this release you can move that exact backup folder back
to the original active 3rdPartyMods/EDDeepSkyCosmosBankedV111 path.
Do not move it back while this version is installed.

REMOVE
Close Elite and helpers, run Remove.cmd and type REMOVE.
The uninstaller checks and removes only its own known files.
It does not erase the shared d3dx_user.ini or restore older tests
automatically. If the installer refuses over changed files, stop and
inspect rather than overwriting another mod. Advanced manual removal
is to move the single EDDeepSkyCosmos mod folder outside all active
recursive includes, with the game closed.

COMPATIBILITY
Auto-install supports the active EDHM-ini/3rdPartyMods or
RCAtmoHUD/3rdPartyMods include (not both). For an advanced custom
3DMigoto installation, manually copying EDDeepSkyCosmos into its
single active include_recursive directory is possible, but you must
verify compatibility, shader/hash and key conflicts yourself. Run the
installer on supported setups for its checks. No change to root
d3dx.ini or DLL chain; existing ReShade, ED-UP and other mods remain
untouched. Compatibility outside the tested setup requires testing.

ASTRONOMICAL DATA
512 photographed targets: real Pan-STARRS1, DESI Legacy and DSS2 optical
survey cutouts at catalogued directions. 1000 fainter galaxies use
catalogued position and apparent size/magnitude estimates represented
by procedural smudges, not photographs. The view is referenced to the
Solar neighbourhood; far-travel parallax is not modelled. Display
brightness/contrast is artistic, not scientific radiance. This is a
curated sample, not the complete observable universe.

CREDITS AND RELEASE STATUS
See CREDITS.txt, catalogue.json, smudge_catalogue.json, provenance.json
and source/source_catalogue for full source IDs/attribution. Source
cutout URLs and WCS are recorded in provenance.json. All survey data
license obligations remain in force. Free noncommercial public release candidate. Read CREDITS.txt and
observe the applicable third-party terms. Not endorsed by Frontier.
RC2 was tested successfully on the developer's VR setup; wider hardware
and clean-install validation is still welcome. See VALIDATION.json for
the original offline checks. The public ZIP updates documentation only.
