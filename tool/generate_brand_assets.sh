#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LIGHT_SVG="$ROOT_DIR/assets/icons/icon_light.svg"
DARK_SVG="$ROOT_DIR/assets/icons/icon_dark.svg"
ANDROID_RES="$ROOT_DIR/android/app/src/main/res"
IOS_ASSETS="$ROOT_DIR/ios/Runner/Assets.xcassets"

if ! command -v rsvg-convert >/dev/null 2>&1; then
  echo "error: rsvg-convert is required" >&2
  exit 1
fi
if ! command -v python3 >/dev/null 2>&1; then
  echo "error: python3 is required" >&2
  exit 1
fi
if ! command -v sips >/dev/null 2>&1; then
  echo "error: sips (macOS) is required to strip alpha from iOS AppIcon PNGs" >&2
  exit 1
fi

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

# Create square-backed SVG variants (no circular clip) for iOS opaque icons
# and transparent glyph-only SVGs for adaptive/splash foregrounds.
python3 - "$LIGHT_SVG" "$DARK_SVG" "$TMP_DIR" <<'PY'
import sys, pathlib

light_svg = pathlib.Path(sys.argv[1]).read_text()
dark_svg = pathlib.Path(sys.argv[2]).read_text()
out = pathlib.Path(sys.argv[3])

# Opaque square icon for iOS AppIcon (replace circle with full rect).
light_circle = '<circle cx="250" cy="250" r="250" fill="#FFCCBC"/>'
dark_circle = '<circle cx="250" cy="250" r="250" fill="#424242"/>'
assert light_circle in light_svg, f"Expected circle element not found in {sys.argv[1]}"
assert dark_circle in dark_svg, f"Expected circle element not found in {sys.argv[2]}"

ios_light = light_svg.replace(
    light_circle,
    '<rect width="500" height="500" fill="#FFCCBC"/>',
    1,
)
(out / "ios_appicon.svg").write_text(ios_light)

# Transparent glyph-only SVGs for Android adaptive icon & splash overlays.
glyph_light = light_svg.replace(light_circle, '', 1)
glyph_dark = dark_svg.replace(dark_circle, '', 1)
(out / "glyph_light.svg").write_text(glyph_light)
(out / "glyph_dark.svg").write_text(glyph_dark)

# Create padded canvas SVG (scales inner 500x500 graphic to `scale` ratio centered).
def make_padded(inner_svg: str, scale: float) -> str:
    size = 500.0
    offset = size * (1.0 - scale) / 2.0
    body_start = inner_svg.find('<g')
    body_end = inner_svg.rfind('</svg>')
    assert body_start >= 0 and body_end > body_start, "Expected <g>...</svg> bounds not found"
    inner_body = inner_svg[body_start:body_end]
    return (
        f'<svg width="500" height="500" viewBox="0 0 500 500" fill="none" '
        f'xmlns="http://www.w3.org/2000/svg">'
        f'<g transform="translate({offset:.2f},{offset:.2f}) scale({scale:.4f})">'
        f'{inner_body}</g></svg>'
    )

(out / "adaptive_fg.svg").write_text(make_padded(glyph_light, 0.66))
(out / "splash_icon_light.svg").write_text(make_padded(light_svg, 0.58))
(out / "splash_icon_dark.svg").write_text(make_padded(dark_svg, 0.58))
PY

# ---- 1. Android Legacy & Adaptive Launcher Icons ----
for spec in "mdpi:48:108" "hdpi:72:162" "xhdpi:96:216" "xxhdpi:144:324" "xxxhdpi:192:432"; do
  IFS=: read -r density legacy_px adaptive_px <<< "$spec"
  mkdir -p "$ANDROID_RES/mipmap-$density"
  rsvg-convert -w "$legacy_px" -h "$legacy_px" "$LIGHT_SVG" -o "$ANDROID_RES/mipmap-$density/ic_launcher.png"
  rsvg-convert -w "$adaptive_px" -h "$adaptive_px" "$TMP_DIR/adaptive_fg.svg" -o "$ANDROID_RES/mipmap-$density/ic_launcher_foreground.png"
done

mkdir -p "$ANDROID_RES/mipmap-anydpi-v26"
cat > "$ANDROID_RES/mipmap-anydpi-v26/ic_launcher.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
XML

# ---- 2. Android Light/Dark Splash & Colors ----
mkdir -p "$ANDROID_RES/values" "$ANDROID_RES/values-night" \
         "$ANDROID_RES/values-v31" "$ANDROID_RES/values-night-v31" \
         "$ANDROID_RES/drawable" "$ANDROID_RES/drawable-v21" \
         "$ANDROID_RES/drawable-night" "$ANDROID_RES/drawable-night-v21"

cat > "$ANDROID_RES/values/colors.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#FFCCBC</color>
    <color name="splash_background">#F5F5F5</color>
</resources>
XML

cat > "$ANDROID_RES/values-night/colors.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="splash_background">#212121</color>
</resources>
XML

for spec in "mdpi:144:288" "hdpi:216:432" "xhdpi:288:576" "xxhdpi:432:864" "xxxhdpi:576:1152"; do
  IFS=: read -r density logo_px api31_px <<< "$spec"
  mkdir -p "$ANDROID_RES/drawable-$density"
  rsvg-convert -w "$logo_px" -h "$logo_px" "$LIGHT_SVG" -o "$ANDROID_RES/drawable-$density/splash_logo_light.png"
  rsvg-convert -w "$logo_px" -h "$logo_px" "$DARK_SVG" -o "$ANDROID_RES/drawable-$density/splash_logo_dark.png"
  rsvg-convert -w "$api31_px" -h "$api31_px" "$TMP_DIR/splash_icon_light.svg" -o "$ANDROID_RES/drawable-$density/splash_icon_light.png"
  rsvg-convert -w "$api31_px" -h "$api31_px" "$TMP_DIR/splash_icon_dark.svg" -o "$ANDROID_RES/drawable-$density/splash_icon_dark.png"
done

for dir in "$ANDROID_RES/drawable" "$ANDROID_RES/drawable-v21"; do
cat > "$dir/launch_background.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/splash_background" />
    <item>
        <bitmap
            android:gravity="center"
            android:src="@drawable/splash_logo_light" />
    </item>
</layer-list>
XML
done

for dir in "$ANDROID_RES/drawable-night" "$ANDROID_RES/drawable-night-v21"; do
cat > "$dir/launch_background.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/splash_background" />
    <item>
        <bitmap
            android:gravity="center"
            android:src="@drawable/splash_logo_dark" />
    </item>
</layer-list>
XML
done

cat > "$ANDROID_RES/values-v31/styles.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="LaunchTheme" parent="@android:style/Theme.Light.NoTitleBar">
        <item name="android:windowSplashScreenBackground">@color/splash_background</item>
        <item name="android:windowSplashScreenAnimatedIcon">@drawable/splash_icon_light</item>
        <item name="android:windowBackground">@drawable/launch_background</item>
    </style>
    <style name="NormalTheme" parent="@android:style/Theme.Light.NoTitleBar">
        <item name="android:windowBackground">?android:colorBackground</item>
    </style>
</resources>
XML

cat > "$ANDROID_RES/values-night-v31/styles.xml" <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <style name="LaunchTheme" parent="@android:style/Theme.Black.NoTitleBar">
        <item name="android:windowSplashScreenBackground">@color/splash_background</item>
        <item name="android:windowSplashScreenAnimatedIcon">@drawable/splash_icon_dark</item>
        <item name="android:windowBackground">@drawable/launch_background</item>
    </style>
    <style name="NormalTheme" parent="@android:style/Theme.Black.NoTitleBar">
        <item name="android:windowBackground">?android:colorBackground</item>
    </style>
</resources>
XML

# ---- 3. iOS AppIcon (opaque RGB, NO alpha channel) ----
APPICON_DIR="$IOS_ASSETS/AppIcon.appiconset"
mkdir -p "$APPICON_DIR"

# Render 1024x1024 source PNG and strip alpha channel using Python + CoreGraphics/sips.
rsvg-convert -w 1024 -h 1024 "$TMP_DIR/ios_appicon.svg" -o "$TMP_DIR/appicon_1024_rgba.png"
sips -s format bmp "$TMP_DIR/appicon_1024_rgba.png" --out "$TMP_DIR/appicon_1024.bmp" >/dev/null
sips -s format png "$TMP_DIR/appicon_1024.bmp" --out "$APPICON_DIR/Icon-App-1024x1024@1x.png" >/dev/null

for spec in \
  "Icon-App-20x20@1x.png:20" \
  "Icon-App-20x20@2x.png:40" \
  "Icon-App-20x20@3x.png:60" \
  "Icon-App-29x29@1x.png:29" \
  "Icon-App-29x29@2x.png:58" \
  "Icon-App-29x29@3x.png:87" \
  "Icon-App-40x40@1x.png:40" \
  "Icon-App-40x40@2x.png:80" \
  "Icon-App-40x40@3x.png:120" \
  "Icon-App-60x60@2x.png:120" \
  "Icon-App-60x60@3x.png:180" \
  "Icon-App-76x76@1x.png:76" \
  "Icon-App-76x76@2x.png:152" \
  "Icon-App-83.5x83.5@2x.png:167"; do
  IFS=: read -r filename px <<< "$spec"
  cp "$APPICON_DIR/Icon-App-1024x1024@1x.png" "$APPICON_DIR/$filename"
  sips -z "$px" "$px" "$APPICON_DIR/$filename" >/dev/null
done

# ---- 4. iOS LaunchBackground & Light/Dark LaunchImage ----
mkdir -p "$IOS_ASSETS/LaunchBackground.colorset"
cat > "$IOS_ASSETS/LaunchBackground.colorset/Contents.json" <<'JSON'
{
  "colors" : [
    {
      "color" : {
        "color-space" : "srgb",
        "components" : {
          "alpha" : "1.000",
          "blue" : "0.961",
          "green" : "0.961",
          "red" : "0.961"
        }
      },
      "idiom" : "universal"
    },
    {
      "appearances" : [
        {
          "appearance" : "luminosity",
          "value" : "dark"
        }
      ],
      "color" : {
        "color-space" : "srgb",
        "components" : {
          "alpha" : "1.000",
          "blue" : "0.129",
          "green" : "0.129",
          "red" : "0.129"
        }
      },
      "idiom" : "universal"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
JSON

LAUNCH_IMG_DIR="$IOS_ASSETS/LaunchImage.imageset"
mkdir -p "$LAUNCH_IMG_DIR"
rsvg-convert -w 168 -h 168 "$LIGHT_SVG" -o "$LAUNCH_IMG_DIR/LaunchImage.png"
rsvg-convert -w 336 -h 336 "$LIGHT_SVG" -o "$LAUNCH_IMG_DIR/LaunchImage@2x.png"
rsvg-convert -w 504 -h 504 "$LIGHT_SVG" -o "$LAUNCH_IMG_DIR/LaunchImage@3x.png"
rsvg-convert -w 168 -h 168 "$DARK_SVG" -o "$LAUNCH_IMG_DIR/LaunchImageDark.png"
rsvg-convert -w 336 -h 336 "$DARK_SVG" -o "$LAUNCH_IMG_DIR/LaunchImageDark@2x.png"
rsvg-convert -w 504 -h 504 "$DARK_SVG" -o "$LAUNCH_IMG_DIR/LaunchImageDark@3x.png"

cat > "$LAUNCH_IMG_DIR/Contents.json" <<'JSON'
{
  "images" : [
    {
      "filename" : "LaunchImage.png",
      "idiom" : "universal",
      "scale" : "1x"
    },
    {
      "filename" : "LaunchImage@2x.png",
      "idiom" : "universal",
      "scale" : "2x"
    },
    {
      "filename" : "LaunchImage@3x.png",
      "idiom" : "universal",
      "scale" : "3x"
    },
    {
      "appearances" : [
        {
          "appearance" : "luminosity",
          "value" : "dark"
        }
      ],
      "filename" : "LaunchImageDark.png",
      "idiom" : "universal",
      "scale" : "1x"
    },
    {
      "appearances" : [
        {
          "appearance" : "luminosity",
          "value" : "dark"
        }
      ],
      "filename" : "LaunchImageDark@2x.png",
      "idiom" : "universal",
      "scale" : "2x"
    },
    {
      "appearances" : [
        {
          "appearance" : "luminosity",
          "value" : "dark"
        }
      ],
      "filename" : "LaunchImageDark@3x.png",
      "idiom" : "universal",
      "scale" : "3x"
    }
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}
JSON

echo "Brand assets generated successfully."
