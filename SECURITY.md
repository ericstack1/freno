# Security

Found a way to make Freno read, send or control something it shouldn't? Please don't open a public issue. Use **Security › Report a vulnerability** on this repository, so it can be fixed before others learn about it.

Only the latest version gets fixes.

The parts most worth a look:

- `scripts/*.entitlements`: everything macOS lets Freno do.
- `Sources/Freno/BrowserReader.swift`: the only code that talks to a browser.
- `Sources/FrenoIconos/main.swift` and `Sources/FrenoCore/SiteIcon.swift`: the only code with internet access.
