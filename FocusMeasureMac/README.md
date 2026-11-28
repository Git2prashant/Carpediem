# Stilltime Focus for macOS

This native macOS shell opens the same focus timer interface as `index.html`.
The SwiftUI window hosts it in WebKit; session history and timer state are kept
in WebKit's persistent website data store for this app.

## Build

From this directory run:

```sh
./build-app.sh
open "build/Stilltime Focus.app"
```

The build requires Swift 6 and the macOS SDK. The generated app is unsigned for
distribution; a Developer ID signing and notarization step is required before
sharing it with other Macs.
