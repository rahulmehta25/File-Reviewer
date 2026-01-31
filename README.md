# File Reviewer 📸

A native macOS app to quickly review and clean up screenshots and downloads.

![macOS](https://img.shields.io/badge/macOS-13%2B-blue)
![Swift](https://img.shields.io/badge/Swift-5.9-orange)

## Features

- 📸 **Screenshots** — Review screenshots from Desktop & Screenshots folder
- ⬇️ **Downloads** — Review all files in Downloads
- 📁 **All Files** — Review everything on Desktop + Downloads
- 👀 **QuickLook Previews** — See PDFs, videos, documents before deciding
- ⌨️ **Keyboard Shortcuts** — `Enter` to keep, `Backspace` to delete
- 🗑️ **Safe Delete** — Files go to Trash (recoverable)

## Install

```bash
swift build -c release
cp -R ScreenshotReviewer.app ~/Applications/
```

Or just run:
```bash
swift run
```

## Usage

1. Open the app
2. Choose mode: Screenshots, Downloads, or All Files
3. Press `Enter` to keep, `Backspace` to delete
4. Done!

## License

MIT
