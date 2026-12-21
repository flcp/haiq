# haiq

Iterative AI assisted writing as a **native macOS app**. Easy version rollback and comparisons.
Can be used with any LiteLLM proxy.

## Requirements

To run the app, no additional software is required.

## Install

Temporary workaround for unsigned .dmg file:

1. Download the latest `haiq_<version>_aarch64.dmg` from the
   [**Releases page**](https://github.com/flcp/haiq/releases/latest).
2. Open the DMG and drag **haiq** into **Applications**.
3. On first launch — the build is unsigned, so clear the quarantine flag that
   macOS adds to downloads, otherwise Gatekeeper reports the app as "damaged":

   ```bash
   xattr -dr com.apple.quarantine /Applications/haiq.app
   ```

   Then open haiq from Applications as usual.


## Tested development environment

- **Rust** (stable): rustc 1.99.1
- **Node**: v20.13.1
- **Xcode Command Line Tools or Xcode**

## Configure

On first run, open **⚙ Settings** and enter:

- **Endpoint base URL** — e.g. `http://localhost:6655/litellm` (haiq calls
  `{base}/v1/chat/completions`)
- **API key**
- **Model**

Settings are stored in localStorage.

## Developer information

### Run and watch

```bash
npm install
npm run tauri:dev
```

### Build

```bash
npm run tauri:build
```

Output in `src-tauri/target/release/bundle/`, e.g.:

- `macos/haiq.app` — the application bundle (the executable is inside at
  `Contents/MacOS/haiq`)
- `dmg/haiq_2.0.0_aarch64.dmg` — a draggable installer for Apple Silicon

### Release

From a clean `main` branch (requires `jq`):

```bash
./release.sh         # Bump the minor version
./release.sh 2.0.0   # Or specify a new version
```

The script updates the Tauri version, then asks for confirmation to commit
`release: vX.Y.Z`, create the tag, and push to main. Once the
[workflow](https://github.com/flcp/haiq/actions) succeeds, review and publish
the unsigned Apple Silicon draft on the [Releases page](https://github.com/flcp/haiq/releases).

## App icon

`npm run icon` regenerates the icon set (`src-tauri/icons/*`, including the macOS
`icon.icns`) from `appicon.svg`.

To change icons, edit
`appicon.svg` and re-run.


### Architecture

- **Frontend** — React (Vite) running in WebView. Contains the whole view and application logic apart from the connection to the LLM.
- **Backend** — Rust/Tauri app that hosts the frontend and connects to LiteLLM endpoint, avoiding CORS issues.

Rust handles HTTP requests to avoid WebView CORS restrictions.
API key never touches the WebView's network layer.

It's distributed as a single macOS app bundle.

