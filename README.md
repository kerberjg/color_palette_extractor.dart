<div align="center">

# color_palette_extractor

🎨👩‍🎨 Dart package + apps for color palette extraction from images

```bash
dart pub get color_palette_extractor
```

<!-- Badges -->

[![License: MPL 2.0](https://img.shields.io/badge/License-MPL_2.0-brightgreen.svg)](LICENSE)
[![build](https://github.com/kerberjg/color_palette_extractor.dart/actions/workflows/package.yaml/badge.svg)](https://github.com/kerberjg/color_palette_extractor.dart/actions/workflows/package.yaml)
[![example](https://github.com/kerberjg/color_palette_extractor.dart/actions/workflows/example.yaml/badge.svg)](https://github.com/kerberjg/color_palette_extractor.dart/actions/workflows/example.yaml)
[![stars](https://img.shields.io/github/stars/kerberjg/color_palette_extractor.dart.svg)](https://github.com/kerberjg/color_palette_extractor.dart/stargazers)
<br/>
[![pub package](https://img.shields.io/pub/v/color_palette_extractor?logo=dart)](https://pub.dev/packages/color_palette_extractor)
[![pub score](https://img.shields.io/pub/points/color_palette_extractor?logo=dart)](https://pub.dev/packages/color_palette_extractor/score)
[![likes](https://img.shields.io/pub/likes/color_palette_extractor?logo=dart)](https://pub.dev/packages/color_palette_extractor/likes)

</div>

### 💙 Use cases

- 🪩 **Party lights**: set party lighting to match music cover art (& animate to music tempo)
- 🎨 **Art projects**: match the ambient lighting to displayed artwork
- 🏡 **Home automation**: use the bundled HTTP server to integrate color palette extraction into Home Assistant automations

## ✨ Features

- Extracts dominant color palettes from images
- Configurable palette size
- Fast: 512x512 image processes in `75ms` (tested on Apple M4)
- Supports GIFs and multi-frame images
- Uses `OKLCH` color space for accurate color representation
- Discards transparent pixels

<div align="center">

![gif](assets/ezgif-3639185509babfd3.gif)

![screenshot](assets/image2.png)
![screenshot](assets/image3.png)
![screenshot](assets/image4.png)
![screenshot](assets/image5.png)
</div>

#### Coming up next

- **Cleaner API**: less reliance on custom color classes
- **More configuration options** for customizing the color extraction process
- **Faster processing**, aiming for realtime 60FPS on 512x512 images
- **HTTP server** example for interfacing with Home Assistant & etc.

---

## 🔮 Usage Guide

### Getting Started

Install the package using Dart's package manager:

```bash
dart pub get color_palette_extractor
```

Just import the package in your Dart code and call the color extractor.
Use with the [`image`](https://pub.dev/packages/image) package for handling image files.

```dart
import 'package:image/image.dart';
import 'package:color_palette_extractor/color_palette_extractor.dart';

...

final image = ...; // open file or decode from a Uint8List
final colors = extractPalette(image, paletteSize: 6);
```

The returned colors are using the `OKLCH` color space (see the [`oklch`](https://pub.dev/packages/oklch) package). The palette uses a `OKLCHColorX` extension containing `int frequency` for each color. This allows you to know how dominant each color is within the extracted palette.

See the [`color_palette_ui`](example/color_palette_ui) example for usage of the color palette extractor in a UI context 🩵

---

## 📄 License

This project is licensed under the Mozilla Public License 2.0 - see the [LICENSE](LICENSE) file for details.

## 🔥 Contributing

Contributions are welcome! Please open an issue or submit a pull request for any improvements or bug fixes. Make sure to read the following guidelines before contributing:

- [Code of Conduct](CODE_OF_CONDUCT.md)
- [CONTRIBUTING.md](CONTRIBUTING.md)
- ["Effective Dart" Style Guide](https://dart.dev/guides/language/effective-dart)
- [**pub.dev** Package Publishing Guidelines](https://dart.dev/tools/pub/publishing)

## 🙏 Credits & Acknowledgements

### Contributors 🧑‍💻💙📝

This package is developed/maintained by the following rockstars!
Your contributions make a difference! 💖

![contributors badge](https://readme-contribs.as93.net/contributors/kerberjg/color_palette_extractor.dart?textColor=888888)

### Sponsors 🫶✨🥳

Kind thanks to all our sponsors! Thank you for supporting the Dart/Flutter community, and keeping open source alive! 💙

![sponsors badge](https://readme-contribs.as93.net/sponsors/kerberjg?textColor=888888)

---

<!-- Keep the below notice -->

<div align="center">

> Based on [`dart_package_template`](https://github.com/kerberjg/dart_package_template) - a high-quality Dart package template with best practices, CI/CD, and more! 💙✨

</div>
