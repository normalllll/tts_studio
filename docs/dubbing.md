# Long-form dubbing

[简体中文](dubbing_zh.md)

A dubbing project turns a script into one complete track with matching captions: paste the script, choose a LoRA model or reference audio for each role, generate, listen and redo segment by segment, export.

## Start a project

1. In Dubbing, paste a script or read a UTF-8 file with "Import TXT", then click "Next: preview segments".
2. Each row on the right is a segment, that is, one generation; slashes separate captions. With "Read 'role: line'" on, role names at the start of a line are not spoken, and lines without one continue the previous role. "Split at line breaks" makes every line a segment; blank lines separate scenes. "Group sentences" joins the sentences of one role until a segment has "At most" that many characters; each sentence keeps its own caption.
3. Below, choose a LoRA model or reference audio for each role. Roles start with the current Synthesis settings. Choose a preset instead, or any entry of the LoRA / Reference audio page directly, without saving a preset first. For reference audio you also choose the engine; engines without zero-shot support are not offered.
4. Click "Create". The project is named after the first line and saved in `user/projects/`; click its title to rename or move it.

Segments keep the parameters they were created with; later changes in Synthesis do not affect them. A project is a folder: move or back up all of it, and choose its `script.json` to open it again.

## Generate and edit

Segments are listed on the left, and the details of the current one are on the right. In a narrow window the details cover the list; Esc returns.

- **Generate:** the main button only fills in segments that have no audio or whose text changed. You can listen while a batch runs; editing waits until it ends. After "Pause after this segment" you can close the program, open the project again and continue. Cancel stops the current request and keeps finished versions. A failed segment says why, and "Retry" redoes only the failed ones.
- **Change:** the menu beside a role changes its LoRA model or reference audio; select several segments to change them together. A change to another engine is announced first. Existing audio has to be redone, earlier versions stay, and the change can be undone.
- **Edit:** change the text, boundaries, duration and pauses in the details. "Apply changes" puts them into effect; leaving a segment with unapplied changes asks once. Each line is a caption, and Enter adds one.
- **Versions:** redoing adds a version and never overwrites one; switch back at any time. Locked segments are skipped when redoing several.
- **Split and merge:** under "More" in the details. Check the caption boundaries before splitting a segment that has audio.
- **Filter:** "Unfinished" shows segments without audio or with changed text. "To review" shows failed segments, doubts found by the review and joins worth hearing. Estimated caption boundaries do not count; the export mentions them. Segments that were finished or reviewed meanwhile stay in the list until another filter is chosen.

Keyboard: in the list, Up and Down change the segment, Space listens and Enter edits. Anywhere, Alt+Up and Alt+Down change the segment, Ctrl+P listens, Ctrl+Enter applies the changes, Ctrl+Shift+Enter redoes the segment, and Esc leaves the editor or closes the details.

## Duration and timeline

"Duration and pauses" in the details shows the length of the audio, the processed length and the actual tempo. Processing always starts from the original audio of the current version. A target length includes pauses: the pause after the segment is adjusted first, then enabled sentence pauses, then the tempo within ±12% of the chosen speed; "Keep pauses fixed" permits only the tempo. No pause follows the last segment. The engine's own parameters are set in Synthesis. Tempo changes apply between boundaries, and the timeline and captions count actual samples. Positions on the track are not shown after a segment without audio.

## Continuation across segments with Qwen3-TTS (experimental)

Shown only when the project has Qwen3 segments, off by default, and set under "Generation options":

- "Continue from the previous segment" reuses its codes; "Refer to the previous audio" encodes its WAV again. Both run in script order, keep the fixed reference audio and borrow only the directly preceding segment of the same role, up to 8 seconds. They work with a LoRA model, with or without reference audio, and with reference audio that has a reference text.
- A blank line, "Start afresh here", another role, or a change of model, LoRA, scale, language or reference audio ends the chain, as does a preceding segment that failed, has changed text or keeps speeding up. Switching the mode never redoes existing segments.
- "Redo without the previous segment" affects one generation. With continuation off, a segment that uses only a LoRA still offers "Redo once with the previous tone".
- Redoing a segment can borrow from a locked predecessor and does not change its neighbours. When a row says "Check the join", listen "With neighbors".
- "Group segments with the same LoRA / reference audio" reduces switching. It changes the order of generation, not of the script.

`tool/qwen_reference_test.py` with `--project` generates independent, grouped, fixed-reference, code-reuse and re-encoded versions for comparison.

## Review

"Review" checks loudness, pauses, clipping, tempo and pitch. Its Settings take:

- A Python environment with NumPy, SciPy, SoundFile and librosa.
- Optionally a local Whisper model, which also needs Transformers and PyTorch: it finds missing, extra and misread words and suggests caption boundaries.
- Optionally pronunciations, for example `{"TTS": "tee tee ess"}`.
- Optionally a speaker drift check, which needs PyTorch, safetensors and a Qwen3-TTS checkout with `models/Qwen3-TTS-12Hz-1.7B-Base`.

Every doubt gives its reason; click its time to hear the place. Places come from word times when available and are otherwise estimated from the text. Deviations of a whole segment show its value and the median of the same role, language and style. A change of pitch is only a note, and a similar speaker does not prove correct pronunciation. Click "Fine" or "Faulty" again to clear the verdict; "Dismiss" hides the doubts without counting as a verdict. Results belong to a version of the audio. They never change the audio and never start a redo. "Check another WAV folder" checks any WAV files, with TXT files of the same name as their text.

**Caption boundaries:** a Whisper model with timestamps suggests them for unlocked segments of several captions that have no boundaries and no changed text. Up to 28 seconds, the script is aligned to the decoder's attention with dynamic time warping (DTW); longer audio is matched by the recognized word times. Quiet places nearby and the text coverage are then checked. Only "Use" writes a suggestion; listen first when it is uncertain, or set the seconds yourself in the details. Each version keeps its own boundaries.

## Export

Before exporting, a summary lists the files and the segments whose caption boundaries are estimated. Every export goes into a new folder: `mix.wav` (48 kHz mono), `mix.srt`, and a WAV for each segment and caption named by order and role. Boundaries that are not set are estimated from the text and low-energy places; listen to them. Cancelling an export, or one that fails, removes the files it has written.
