# GPU Bench

A small Metal benchmark for iPhone/iPad (iOS 15+). It measures FP32 compute (GFLOPS),
FP16 compute (GFLOPS) and GPU memory bandwidth (GB/s), then combines them into one score.

## Get the .ipa

**No Mac (GitHub Actions):** create a new GitHub repo, upload the contents of this folder
(including the hidden `.github` folder), then open the **Actions** tab. The "Build IPA"
workflow runs on push; you can also start it with "Run workflow". When it finishes, download
the `GPUBench-ipa` artifact from the run page and unzip it to get `GPUBench.ipa`.

**With a Mac:** install Xcode, then run:

    brew install xcodegen
    ./build_ipa.sh

## Sideload

The .ipa is unsigned. Install it with Sideloadly or AltStore, which sign it with your Apple ID.
With a free Apple ID the app expires after 7 days and must be re-installed.
On iOS 16+, enable Developer Mode (Settings > Privacy & Security) the first time.
