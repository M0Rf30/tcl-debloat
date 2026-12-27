# TCL Debloat
**_NOTE: This script (tcl.sh) is only for TCL Android TVs._**

This script is intended to optimize TCL Android TVs by removing applications that are present on the TV which aren't required and slow down the TV. 

This script is based on the work from https://github.com/mickaelmendes50/optimize_android_tv/

## How to run
```
curl -s https://raw.githubusercontent.com/M0Rf30/tcl-debloat/main/tcl.sh -o tcl.sh; bash tcl.sh --disable
```

## Options
| Option | What it does |
|---|---|
| `--disable` | Disables the packages that are currently enabled, after saving their names |
| `--enable` | Enables only the packages that `--disable` turned off on this TV |
| `--enable-all` | Enables every package known to the script, even those that were already off |
| `--extras` | Installs Kodi and SmartTube |
| `--list` | Lists the installed packages (default) |

The names are saved on the computer, in `~/.local/state/tcl-debloat/`, one file per TV.
Packages disabled by older versions of the script are not recorded: use `--enable-all` for those.

## Launcher
`launcher/` rebuilds the [CleanYourTV](https://github.com/Gathin23/cleanyourtv) launcher from a fixed upstream commit and installs it with the settings in `launcher/config.json`: dock, remote buttons and TV guide. The settings are tested on `G03_4K_GB`, firmware `V8-R51MT05-LF1V652`.

The patches in `launcher/patches/` are applied before building. `epg-toggle.patch` lets the EPG button close the TV guide as well as open it.

Building needs git, a JDK from 17 to 22, and the Android SDK with `platforms;android-34` and `build-tools;34.0.0`:
```
ANDROID_HOME=~/Android/Sdk launcher/launcher.sh build
launcher/launcher.sh install <TV IP>
```

Installing needs adb and Python 3. It makes the launcher the default Home, disables the stock one and turns on the accessibility service that reads the remote buttons.

The APK is signed with `~/.config/.android/debug.keystore`, created by the first build if missing. Back it up and do not commit it: an update signed with another key only installs after removing the launcher.
