# RustyFiles Sonoma
Experimental port of upstream v1.1.4 for macOS 14 on Intel. It keeps the upstream Rust file engine and uses an opaque AppKit surface instead of Tahoe's Liquid Glass. The test app has a different bundle ID and does not install or apply upstream updates.

## Build, then test
With Swift 6, macOS SDK 15, Rust 1.95 or newer and Python available, run `bash macos/build.sh debug` at the repository root. The local output is `macos/build/RustyFiles Sonoma.app`. No installer or Finder defaults are involved.

Run the upstream scratch-file tests before opening the app against real files:

```sh
RF_SELFTEST=1 RF_NOFERRY=1 "macos/build/RustyFiles Sonoma.app/Contents/MacOS/RustyFiles"
```

Then open the separate app, verify rendering, open a second tab, enable dual panes, and copy a synthetic file between two scratch folders. Test SMB from a dedicated test folder only after the local copy succeeds.
