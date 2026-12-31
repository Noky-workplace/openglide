# Contribute to OpenGlide
Thank you for helping. You can write issues in English or Chinese.

## What helps most
- **Orders it got wrong:** what you said, what it heard and what it did.
- **Languages:** command words live in `Sources/DiveCore/Words.swift`, Chinese orders in `Sources/DiveCore/Han.swift`.
- **Tests with real accounts:** the README marks what has not been tested yet.

## Report a bug
Home > Report > **Copy** gives you your last orders with each step and its time. It can hold names and text from your screen, so read it and remove anything private before you post it. Never post an API key or a bot token.

## Change the code
You need a Mac with Xcode and Swift 6.2 or later.

```bash
swift test          # needs no account and no network
Support/install     # builds and installs the app on your Mac
```

- Keep a pull request to one change and say how you tested it.
- Add a test for new command words, also for sentences that must *not* run as an order.
- A change to `Safety.swift` needs a test that shows what it blocks or allows.
- Say so if an AI tool wrote part of the change. That is fine, but you should understand it and have run it.
- If you copy code or ideas from another project, check its license and add it to `NOTICES.md`.

By contributing you agree that your work is released under the [MIT license](LICENSE).
