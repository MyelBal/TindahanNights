# Voice lines
Record each memory line on your phone and save it here as `memory_01.ogg` ... `memory_08.ogg` (`.wav` also works).
The id matches `id` in `data/memories.json`; see its `text` for what to say.
A file here always wins over the robot placeholder in `placeholder/memory_XX.wav`; no code change needed.
Missing files fall back to the placeholder automatically, so you can replace them one at a time.
To re-make placeholders after editing the text: `powershell -ExecutionPolicy Bypass -File tools/make_placeholder_voice.ps1`.
