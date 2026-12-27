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
