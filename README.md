# Learnflex

[![License: Apache 2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)
[![Platforms: Windows, macOS, Linux](https://img.shields.io/badge/Platforms-Windows%20%7C%20macOS%20%7C%20Linux-6f42c1.svg)](#download-and-install)
[![Built with Flutter](https://img.shields.io/badge/Built%20with-Flutter-02569B?logo=flutter&logoColor=white)](https://flutter.dev)

**Turn the videos already on your computer into language lessons.**

Learnflex is a desktop video player for Windows, macOS and Linux. Open a video and it reads the subtitles, picks out the words and expressions you are likely to find hard, and turns them into a lesson around what you are watching. Preview the vocabulary, watch with clickable subtitles and word cards, ask an AI tutor about any line, then save the words you want and review them on a schedule that helps them stick.

The AI can run fully offline with [Ollama](https://ollama.com), or connect to any OpenAI-compatible API.

![Learnflex library with the hero preview for Into the Northern Fjords, a resume button, upcoming words, and a grid of eight videos](docs/screenshots/library.png)

## What it does

### A library made from your own videos

Point Learnflex at a folder of videos and it builds a library with thumbnails, durations, and watch progress. Filter to unwatched or in-progress videos, and pick up where you left off from the hero card. It lists the words coming up next, so you know what is waiting before you press Resume.

### Learn the words before they arrive

Before you watch, Learnflex reviews the subtitles and prepares cards for the vocabulary worth your attention. A short preview lets you mark the words you already know, so the lesson stays focused on what is new.

![Learnflex player paused on Into the Northern Fjords with the subtitle "A brisk wind gusted across the water and stung our cheeks", the word card for "gusted" open in the side panel, and words marked along the timeline](docs/screenshots/player-word-card.png)

During playback, every word in the subtitle is clickable. Its card opens in the side panel with pronunciation, an Arabic translation, the meaning in this scene, a short explanation, an example sentence, and buttons to replay the line, ask for more, save the word, or mark it as known. Unknown words are underlined in the subtitles and marked on the timeline, so you can see what is ahead.

### Ask about anything on screen

Type a question in the side panel, or select a word or phrase in the subtitles and ask about it. The tutor replies in your native language with an answer written for the line and the scene you are watching. It reads only the subtitles up to the current moment, so it does not spoil what comes next.

### Keep the words you want

Saved words collect in one searchable vocabulary list with their translation, explanation, example, and the line where you heard them. Filter by status, word type, video, or date, replay the original clip in one click, add notes, and mark words as known. Export your list as a CSV spreadsheet, or as an Obsidian collection with one note per word and an index note.

### Review at the right time

Saved words come back for spaced-repetition review. Each review plays the short clip from the original video and asks you to recall the meaning before you reveal the answer and rate how easy it was. The schedule adapts to your ratings, so familiar words fade into the background and difficult ones return sooner.

## More to know

- **Plays what mpv plays.** MKV, MP4, MOV, AVI, WebM, MPEG-TS and other common formats, straight from disk with no conversion.
- **Subtitles from several sources.** Load an external subtitle file, choose an embedded text track, or let Learnflex generate subtitles with speech recognition.
- **Keyboard-friendly player.** Space plays and pauses, the arrow keys step through the video, and single keys replay the line, translate it, hide the panel, or go full screen.
- **Separate profiles.** Everyone on the computer gets their own native language, target language, level from A1 to C2, known words, and vocabulary list.
- **Local or remote AI.** Choose Ollama for an offline setup, or any OpenAI-compatible provider. Your videos and audio never leave the computer.

## Download and install

Get the latest build from the [Releases page](https://github.com/mohamedkhaled2811/Learnflex/releases).

| Platform | Download | How to run |
| --- | --- | --- |
| Windows (64-bit) | `Learnflex-windows-x64.zip` | Extract the zip and run `learnflex.exe` inside the `Learnflex` folder. |
| macOS (Apple Silicon) | `Learnflex-macos-arm64.zip` | Extract the zip and open `learnflex.app`. The app is not notarized yet, so the first time, right-click the app and choose **Open**. |
| Linux (64-bit) | `Learnflex-linux-x64.tar.gz` | Extract the archive and run `./Learnflex/learnflex`. If `libmpv` is missing, install it with your package manager. |

The app starts its own sidecar service in the background, so there is nothing else to install or launch.

### Set up an AI provider

Learnflex uses a language model to build word cards and answer your questions. Pick one of these two options.

**Use Ollama (free and offline):**

1. Install [Ollama](https://ollama.com) and pull a model, for example `ollama pull qwen2.5:7b`. Any model you like works.
2. Open **Settings** in Learnflex. The provider preset is already **Ollama**.
3. Choose your model for **Analysis model** and **Chat model**, then press **Test connection**.

**Use another OpenAI-compatible provider:**

1. Open **Settings** and choose the matching preset, or **Custom**.
2. Enter the base URL, API key, and model name.
3. Press **Test connection**.

When a remote provider is selected, Settings notes what is sent to it: subtitle text and your questions. Your video and audio are never sent.

### Your first lesson

1. Choose a profile, or create one, with the language you speak, the language you are learning, and your level from A1 to C2.
2. Press **Add folder** in the library and choose a folder that contains your videos.
3. Open a video. Learnflex reads the subtitles and prepares word cards in the background.
4. Answer the preview quiz, or skip it and start watching.
5. Click any word for its card, ask questions in the side panel, and press **Save** on the words you want to remember.
6. Open **Vocabulary** or **Review** to practise your saved words.

## Privacy

Learnflex has no accounts, no cloud sync, and no telemetry. Your videos, audio, subtitles, notes, and vocabulary stay on your computer in a local database. Only subtitle text and your questions are sent to the AI provider you configure. With Ollama on your own machine, nothing leaves your computer at all.

## Under the hood

The repository has three main parts:

- [`app/`](app) is the Flutter desktop app: the library, player, preview quiz, vocabulary, review, and settings. It is built on a shared design-token system, manages state with Cubit, and plays video through `media_kit` and libmpv.
- [`sidecar/`](sidecar) is a Python FastAPI service that the app starts and stops itself. It handles subtitles, word selection, card generation, chat, spaced repetition, SQLite storage, and the model client, split into routes, services, repositories, and database layers.
- [`shared/schemas/`](shared/schemas) holds the JSON schemas both sides share, so every model response is validated before it reaches the app.

[`docs/SPEC.md`](docs/SPEC.md) describes the product and its rules, and [`docs/DECISIONS.md`](docs/DECISIONS.md) records why each decision was made. The test suites cover the design-token guards, subtitle and analysis logic, the spoiler-safe chat context, and the provider client.

Releases are automatic: push a tag such as `v1.2.0`, and GitHub Actions builds the Linux, Windows, and macOS packages and attaches them to a new GitHub Release.

## License

Learnflex is released under the [Apache License 2.0](LICENSE).
