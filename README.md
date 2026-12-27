# NET widget

A Serpantinum desktop widget with **Default**, **Circle**, and **Graph** faces,
matching the built-in CPU widget. It reads
`plugin.system.netRx` and `plugin.system.netTx` from the documented System
capability; both values are bytes per second. The widget does not read or patch
Serpantinum's source files and does not install an external system service or timer.

The plugin requests the **System** permission because that capability includes
network rates alongside other system statistics. Without that permission the
rates are shown as unavailable. The Graph face samples both rates at the
configured updates-per-minute interval; the Circle face compares each rate to
the recent peak because network links have no universal capacity scale.

## Install

Link this folder while developing:

```sh
serpantinum plugin link ./plugins/network
```

Once this plugin has been submitted to and accepted by the marketplace, install
it there with `serpantinum plugin search net` and
`serpantinum plugin install phazmalist.network`.

To install directly from GitHub before marketplace approval, use
`serpantinum plugin install phazmalist/scripts` in a terminal. An unchecked
repository install requires typing `yes` twice; inspect the repository and the
commit shown by Serpantinum before confirming.

Validate the folder with `serpantinum plugin validate ./plugins/network`.
