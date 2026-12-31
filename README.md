# qr2link

Decode QR codes from screenshots into links — right in your browser. qr2link is
a Flutter web app that runs fully client-side: your images are never uploaded.

Live site: https://dennismysh.github.io/qr2link/

## Features

- **Three ways to provide an image** — click to choose a file, drag-and-drop,
  or paste a screenshot from the clipboard with `Ctrl`/`Cmd`+`V`.
- **Local decoding** via [`zxing2`](https://pub.dev/packages/zxing2) and the
  browser's own image decoder, with the [`image`](https://pub.dev/packages/image)
  package as a fallback. Handles several codes in one image, light-on-dark codes
  and transparent backgrounds.
- **Copy** or **Open** the decoded link with one click.
- **Material 3** UI with light and dark themes following the system preference.
- **Self-contained** — the rendering engine and the Roboto font are served with
  the app. The one exception is a decoded text with characters Roboto lacks,
  such as Chinese or emoji: Flutter then downloads a matching Noto font from
  Google Fonts. The decoded text itself is not sent.
- **Mobile-ready** Flutter project — Android and iOS can be enabled later with
  `flutter create --platforms=android,ios .`.

## Tech stack

- Flutter (Dart SDK `^3.14.0`)
- `zxing2` for QR decoding
- `image` for formats the browser can't decode (TIFF, etc.)
- `file_picker`, `super_drag_and_drop`, `super_clipboard` for input
- `url_launcher` for opening decoded links

## Project layout

```
lib/
  main.dart               # app entry point
  app.dart                # MaterialApp + theming
  screens/home_screen.dart
  services/
    qr_decoder.dart       # finds every code in an image with zxing2
    image_loader.dart     # image bytes -> grayscale pixels
    gray_image.dart       # shrink, tile and blank out regions
  models/decoded_qr.dart
  widgets/
    drop_zone.dart        # drag / drop / paste / click-to-pick
    result_card.dart      # decoded link + copy / open actions
test/
  qr_decoder_test.dart
  drop_zone_test.dart
  result_card_test.dart
  fixtures/sample_qr.png
.github/workflows/deploy.yml  # build + publish to GitHub Pages
```

## Run locally

```sh
flutter pub get
flutter run -d chrome
```

## Tests and linting

```sh
flutter analyze
flutter test
```

## Build for production

```sh
flutter build web --release --no-web-resources-cdn --base-href /qr2link/
```

The output is written to `build/web/`.

## Deploy

`.github/workflows/deploy.yml` runs `flutter analyze` and `flutter test` and
builds the web app on every pull request. Pushing to `main` does the same and
then publishes the result to GitHub Pages. The workflow also copies `index.html` to `404.html` so the SPA
handles deep links.

In repo **Settings → Pages**, set **Source** to **GitHub Actions**.

## License

MIT — see [LICENSE](LICENSE). The bundled Roboto font is under the
[Apache License 2.0](assets/fonts/LICENSE.txt).
