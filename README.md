# Transcribe Captions

An AutoHotkey v2 script that saves Windows Live Captions to a text file, so you get a running transcript of anything your PC hears (meetings, videos, calls).

Single file, no libraries, no admin rights, no internet.

## Requirements

- Windows 11 with **Live Captions** (Win + Ctrl + L)
- [AutoHotkey v2](https://www.autohotkey.com/)

## Use

1. Run `Transcribe Captions.ahk`.
2. Press **F9** to start recording. Live Captions opens if it isn't already running.
3. Press **F9** again to stop. Recording also stops if Live Captions is closed.

Transcripts are saved next to the script as `Transcript_YYYYMMDD_HHMMSS.txt`, with a time stamp on each block.

## How it works

- Reads the Live Captions text every 5 seconds (in memory only) using Windows UI Automation.
- Writes new sentences to the file once a minute, on F9, or when Live Captions closes.
- Holds back the last two sentences until they settle, since Live Captions keeps correcting them.
- Skips sentences it has already saved, so nothing is duplicated.

## Tray icon

- **Double-click**: open the transcript folder.
- **Right-click > Sounds**: turn the start/stop sounds on or off.

## Notes

The transcript is only as good as Live Captions: expect misheard words, missing punctuation and no speaker labels.
