# Sources
OpenGlide is MIT licensed. It is a changed copy of **[OsmoDive](https://github.com/shreyvaughn/osmodive)** 0.8.0, Copyright (c) 2026 Shrey Vaughn, MIT. The rest of this page is about the projects OsmoDive builds on.

OsmoDive builds on four MIT projects. Their license files are in `Support/` and ship inside the app.
- **[OpenSkydive by nafisfaysal](https://github.com/nafisfaysal/OpenSkydive)**: `Sources/Dive/Speech/` (copied and trimmed).
- **[OpenSkydive by Nexting](https://github.com/Nexting-ai/open-skydive)**: ideas in `Screen.swift` and `Input.swift` (check again before a click, tagged events, stop when the owner takes over).
- **[Freefall](https://github.com/walidboulanouar/freefall)**: command grammar in `Router.swift`, rules in `Safety.swift` (rewritten in Swift). Picture size and quality in `Glimpse.swift`. Ideas in `NextTurn.swift` from its open pull requests 1974 (start the next turn while the screen settles) and 2728 (open the connection early). Ideas for the ChatGPT plan connection in `CodexSession.swift`.
- **[Opensky](https://github.com/saadkamal/opensky)**: spoken clean-up and follow-up scroll in `Router.swift` (rewritten in Swift). Ideas for the ChatGPT plan connection in `CodexSession.swift`.

Downloaded by `Support/setup-speech`, not part of this repository: the NVIDIA Parakeet TDT 0.6B v2 speech model and the `parakeet-mlx` package. Each has its own license.

For Mandarin and Cantonese it downloads **SenseVoice Small** by the FunASR team of Alibaba Group ([FunAudioLLM/SenseVoice](https://github.com/FunAudioLLM/SenseVoice)), under the [FunASR Model License](https://github.com/modelscope/FunASR/blob/main/MODEL_LICENSE), in the form converted by [sherpa-onnx](https://github.com/k2-fsa/sherpa-onnx) (Apache 2.0), and the `sherpa-onnx` package that runs it.

OpenGlide is an independent project. It is not made or approved by Google, OpenAI, Anthropic, NVIDIA or Apple.
