# Controller Mapper V2 — input and layout prototype

ARM64 iOS 15+ source. Upload repository contents including .github/workflows/build.yml to GitHub, run Build Controller Mapper, download artifact and extract dylib. Sign an authorized test IPA with the library using E-sign.

Pair a supported controller in iOS Settings. Launch the test app, select Xbox or PlayStation, test buttons, edit markers, reopen the floating icon and select Save / Play. Saved layouts lets you name multiple local profiles and reload them into edit mode. Profiles store game display name, bundle ID, controller type, normalized positions and slider settings. Data is local to the host app. Slider values are saved but do not affect gameplay. No community server, actual touch synthesis, or gameplay bridge is included. Not compiled or device-tested in this environment. Test only on an app you are authorized to modify.
