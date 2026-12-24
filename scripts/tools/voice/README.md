# Recording the dialogue

`voice_lines.py` records every dialogue line to
`audio/voice/<dialogue id>/<node id>.ogg`, which the game plays when it shows
that line (see "Voice" in `docs/content-format.md`). It runs offline on this
Mac; nothing is sent anywhere.

## How a line is made

1. **Base voice.** Kokoro reads the speaker's reference text from
   `data/voice_cast.json` in its Kokoro voice, pitched down for older or
   heavier voices. This clip is what the other engines copy the voice from.
2. **Performance.** Original Chatterbox performs the line in that voice. How
   much emotion and how fast come from `data/voice_direction.json`
   (intensity, pace, style). A line whose direction has a sound tag such as
   `[sigh]` or `[laugh]` is performed by Chatterbox Turbo instead, which
   understands the tags.
3. **Picking a take.** Whisper (`large-v3-turbo`, on the CPU, told the
   characters' names) transcribes each take as it is made. The first clean
   one is kept: no wrong words, every word said clearly (Whisper's
   confidence in each word at least 0.5, on average at least 0.75), the
   stress not on a little word ("the", "of", "and": the line's most
   prominent word by loudness and pitch), a natural pace, no clipping and
   an American accent. Otherwise up to 3 takes are made and the best of
   them wins. The earlier listener, `small.en`, heard "Cal" as "Cow" and
   "collar" as "caller"; this one hears real slips, such as "tailess" for
   "talus". When the engine puts a sound or a word before the line ("Hi,",
   "Huh.") and the rest is the line exactly, the take is kept with the
   extra cut off (Whisper's word timings say where). Words the engines say
   wrong are respelled for them in
   `voice_cast.json`'s `"pronounce"` (the take is still checked against
   the script's spelling). Words are
   compared as they sound, so Whisper writing "40", "AF2", "Dr." or
   "log book" for the script's "forty", "A F two", "Doctor" or "logbook"
   isn't a mistake. Turbo lines get 4 takes, and a Turbo take also has to
   sound like the speaker's Chatterbox lines (by Chatterbox's own voice
   encoder); otherwise the line falls back to Chatterbox without the
   sound. A line that is only a sound (`[sigh] ...`) keeps the Turbo take
   with the fewest words in it. A speaker whose cast entry has
   `"engine": "turbo"` (Mara and Rook) is performed by Turbo for every
   line, with no Chatterbox fallback; Turbo has no intensity control, so
   their direction's intensity and pace don't change the take.

   A cast entry's `"intensity_scale"` (below 1) plays every one of that
   speaker's lines closer to plain speech: Chatterbox's exaggeration, high
   up, over-acts (a sing-song, the stress on the wrong words).

   The accent check is the CommonAccent classifier
   (`Jzuluaga/accent-id-commonaccent_ecapa`, SpeechBrain, MIT licence),
   run on the CPU on every take of four words or more: a take more likely
   not North American (US or Canadian) than North American isn't clean,
   counts against the take, and a kept one is listed under "check:". The
   cloned voices can drift: Ruth's first voice (Kokoro af_nicole) came out
   Australian on about a third of her lines. The manifest keeps each
   line's score as `accent` (0 is American).
4. **Finishing.** Silence trimmed, and pauses inside a line cut to about
   0.45 s (Chatterbox sometimes stops for seconds between sentences);
   whispered lines read quietly and given a close, hushed sound (EQ and
   gentle compression: still the speaker's own voice; the earlier unvoiced,
   vocoded whisper sounded like a ghost); radio lines narrowed to a
   hand-held radio's sound with a little hiss (the game adds the static and
   the click); levelled to -18 LUFS (softer for soft and whispered lines,
   louder for shouts); written as OGG Vorbis.

Each line is written as soon as it is done, and `audio/voice/manifest.json`
remembers what each file was made from. A rerun records only lines whose
text, direction or voice changed (or that are missing), so a stopped run
carries on where it left off and editing one line costs seconds, not hours.

The tool caps PyTorch's GPU memory cache
(`PYTORCH_MPS_HIGH_WATERMARK_RATIO`, `PYTORCH_MPS_LOW_WATERMARK_RATIO`).
Without the cap the cache fills a 16 GB Mac within one line and every take
after the first is about six times slower. It also prepares each speaker's
voice in inference mode (otherwise every speaker kept about 0.3 GB of GPU
memory), empties the cache after each line, and prints the GPU memory in
use / held. Some memory is still never given back, about 0.06 GB a line, so
when the GPU holds more than 7 GB the tool finishes its line and carries on
in a fresh process (same command, same log). The Chatterbox takes made for
lines with a sound tag wait in `~/.cache/ashfall-voice/fallbacks.json`
until the Turbo pass at the end, so a restart doesn't make them again. If a
run stops for any other reason, run it again: it carries on from the last
line.

## Setup (once)

The voice tools live outside the repo in `~/.local/share/ashfall-basin/voice-venv`
(Python 3.11 with `chatterbox-tts`, `kokoro`, `faster-whisper`, `pyworld`,
`soundfile`, `librosa`), and `ffmpeg` must be on the PATH. The accent
check also needs SpeechBrain, installed without touching torch:
`uv pip install --python ~/.local/share/ashfall-basin/voice-venv/bin/python --no-deps speechbrain==1.0.3 hyperpyyaml ruamel.yaml==0.17.40 sentencepiece`
(without it the check is off and says so). The models
download into `~/.cache/huggingface` on first use; work files go to
`~/.cache/ashfall-voice`.

## Running

From the repo root:

```sh
PY=~/.local/share/ashfall-basin/voice-venv/bin/python
$PY scripts/tools/voice/voice_lines.py --dry-run           # what would be recorded
$PY scripts/tools/voice/voice_lines.py --only day01_june   # one conversation
$PY scripts/tools/voice/voice_lines.py                     # everything out of date
$PY scripts/tools/voice/voice_lines.py --force --only day05_priya   # record again anyway
godot --headless --path . --import                         # then import the new files
```

It prints lines whose best take still has wrong or unclear words
("check:"): listen to those, then rerun them with `--force --only
<dialogue>`, or list their keys (`day06_morning/n02`, one a line) in a file
and pass `--keys that-file`; each line is crossed off the file as it is
recorded, so a restart carries on (different takes come out each time a line's
direction changes; `--takes 5` gives more to pick from).

## Licences

Kokoro (Apache 2.0), Chatterbox and Chatterbox Turbo (MIT) and Whisper
(MIT). Chatterbox adds Resemble AI's inaudible Perth watermark to what it
makes, which marks the audio as generated; it is left in.
