# Aurorae v2 — checked-state backport for Kubuntu 26.04

[Русская документация](README.ru.md)

A small, unofficial backport of KDE's [fix for bug 516227](https://bugs.kde.org/show_bug.cgi?id=516227) to Ubuntu's Aurorae 6.6.6 package. Toggle buttons such as **Keep Above** and **Keep Below** retain their checked-state appearance after the mouse button is released, including in custom SVG window decorations such as Violet Glass 1.5.

This is a packaging and build-helper project, not the upstream Aurorae source repository, not a KDE release, and not an Ubuntu package archive. No official KDE source tree or prebuilt binary is duplicated here.

| | Version |
| --- | --- |
| Distribution | Ubuntu / Kubuntu 26.04 LTS (resolute) |
| Ubuntu source package | `aurorae=6.6.6-0ubuntu0.1` |
| Binary package | `kwin-style-aurorae` |
| Local build version | `6.6.6-0ubuntu0.1+local1` |
| Upstream fix | [955751185aa8d2f515c599c73d37c1cc47c398de](https://invent.kde.org/plasma/aurorae/-/commit/955751185aa8d2f515c599c73d37c1cc47c398de) |

## Build on Kubuntu 26.04

The script checks the OS and installed Aurorae version. It obtains the exact authenticated Ubuntu source package, saves the official DEB for rollback, applies the upstream change through the Debian quilt patch series, builds using Ubuntu's packaging, checks the resulting metadata and simulates installation. It does **not** install the resulting DEB automatically.

1. Make sure the Ubuntu source indexes are enabled. Check:

   ```bash
   apt-cache showsrc aurorae | grep '^Version:'
   ```

   If source indexes are unavailable, open `/etc/apt/sources.list.d/ubuntu.sources` using `sudoedit`, add `deb-src` to the official Ubuntu `Types: deb` entries (giving `Types: deb deb-src`), and run `sudo apt update`.

2. Download or clone this repository:

   ```bash
   git clone https://github.com/ndrco/Aurorae.git
   cd Aurorae
   ```

3. Run **without sudo**:

   ```bash
   bash build-aurorae-6.6.6.sh --install-build-deps
   ```

   The optional flag permits interactive APT installation of build tools and dependencies. Review APT's proposed changes before confirming. The script disallows package removals. If build dependencies are already present, omit the flag.

   The default is eight compiler jobs; for example, use `JOBS=16 bash build-aurorae-6.6.6.sh --install-build-deps` to change it. Work is saved in a fresh `~/src/aurorae-fix/build.XXXXXXXX/` directory, or under the directory in the environment variable `AURORAE_BUILD_ROOT`.

4. Review the installation simulation and use the exact installation command printed by the script. It also prints the downgrade command for the saved official DEB. Save your work, log out of Plasma and back in after either replacement. Do not forcibly restart `kwin_wayland`.

Check the installed version and selected decoration engine:

```bash
dpkg-query -W kwin-style-aurorae
kreadconfig6 --file kwinrc --group org.kde.kdecoration2 --key library
```

The version should be `6.6.6-0ubuntu0.1+local1` and the engine should be `org.kde.kwin.aurorae.v2` if Aurorae v2 is selected. Test the Keep Above/Below buttons in an Aurorae theme that provides their SVG artwork.

## Patch and verification

The standalone [DEP-3 patch](patches/kde-516227-visualize-checked-state.patch) is the same patch embedded in the build script. It changes two areas of `v2/decorationbutton.cpp`: recognizing the checked state (except Maximize, which has a different icon), and updating the SVG frame when the checked state changes.

Run the lightweight repository checks:

```bash
bash tests/check-backport.sh
```

The patch was checked against upstream Aurorae v6.6.6 and applied using Debian's quilt mechanism. The local DEB was successfully built and installed on Kubuntu 26.04 (amd64). The build targets the exact package version above; stop if APT no longer provides that source version rather than mixing Plasma releases.

## Licensing and attribution

The upstream fix is by Vlad Zahorodnii and retains its GPL-2.0-or-later license. The backport/build helper is distributed under GPL-2.0-or-later. See [LICENSE](LICENSE). Upstream Aurorae is maintained by [KDE](https://invent.kde.org/plasma/aurorae). This repository is independently maintained.
