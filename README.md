<p align="center"><img src="site/freno/icon.png" width="96" alt=""></p>
<h1 align="center">Freno</h1>
<p align="center">A garden between you and the scroll. A free Mac menu bar app that makes you stop and choose before the sites and apps that eat your day.</p>
<p align="center"><a href="https://ericyanez.vercel.app/freno">See it in action</a></p>

![A bird comes down over x.com, two flowers are pulled out by hand, and the page opens](docs/demo.gif)

*Freno* is Spanish for *brake*.

## How it works

1. **You open a limited site.** A bird flies down from the menu bar, covers the page and tells you the price: "5 min on X costs 2 flowers".
2. **You pull the flowers out yourself**, one by one. Each site gets ten a day, its daily limit split in ten. Close the tab instead and you keep them.
3. **You get five minutes.** They show in the menu bar as a flower with five petals. One falls every minute.
4. **Done early?** Say so in the menu. The tab closes, and what you didn't use grows back.

Out of flowers? You can borrow from tomorrow, and tomorrow's garden opens with fewer. Flowers left at the end of the day buy hats for the bird. Opening or closing sites never earns any.

It is friction, not a lock. **Quit Freno** is on every pause and on the menu's main screen, and never asks why.

| The hat shop | Running low, the light changes |
|---|---|
| <img src="site/freno/hats.jpg" width="260" alt="The bird trying on a witch hat"> | <img src="site/freno/dusk.jpg" width="520" alt="The pause at dusk, with fewer flowers"> |

## Install

You need macOS 26 or later, and Apple's Command Line Tools (`xcode-select --install`).

```bash
git clone https://github.com/ericstack1/freno.git
cd freno
./scripts/build-app.sh --install
open ~/Applications/Freno.app
```

There is no ready-made download yet: it will come once it is signed and notarized by Apple. Until then, don't trust a Freno.app that somebody else built.

Works with Safari, Chrome and Aside. It has been tested on Apple silicon.

## Privacy

- **No accounts, no analytics, no server.** The app runs in the macOS sandbox, without internet and without access to your files. See [`Freno.entitlements`](scripts/Freno.entitlements).
- **Site icons** come from a separate helper, the only part with internet. It asks the site you add, over https and without cookies, and nobody else. See [`FrenoIconos`](Sources/FrenoIconos/main.swift).
- **One permission: Automation**, only for the browsers you turn on. Freno uses it to read the address of the front tab and to close it when you ask. The macOS permission is broader than that: it lets an app control that browser. The code that uses it is short, in [`BrowserReader.swift`](Sources/Freno/BrowserReader.swift). Limiting an app needs no permission.
- **What it saves**, only on your Mac: domains, minutes, visits, the reasons you wrote today, and how many flowers were left in the last days. Never addresses.

## Limits

It doesn't cover other browsers, background audio, floating video, or windows you can see but that aren't in front. If Freno ever freezes, it ends itself in about eight seconds, so nothing stays covered.

## Uninstall

Turn off "Open at login", quit Freno, and delete `~/Applications/Freno.app` and `~/Library/Containers/local.freno`. Then remove the permission in Settings › Privacy & Security › Automation.

## Development

- `./scripts/test.sh` runs the tests of the rules, storage and icon search.
- `./scripts/build-app.sh` makes `dist/Freno.app`.
- `swift build && FRENO_RENDER=/tmp/freno .build/debug/Freno` draws every screen to PNG files. Add `FRENO_FILM=1` to film the demo.
- `art/jardin.js` paints the garden. `site/freno` is the web page.
- Without Xcode, `@State` doesn't compile. The code uses `ObservableObject` instead.
- The app speaks English and Spanish: both texts sit side by side in the code.

## License

Code and art: [MIT](LICENSE). The Geist and Geist Serif fonts have their own license, the [SIL Open Font License](Resources/Fuentes). The X logo belongs to X Corp. and only marks which site is limited. Freno is not affiliated with X, or with any other site.
