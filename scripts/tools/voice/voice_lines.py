"""Records the game's dialogue: audio/voice/<dialogue id>/<node id>.ogg.

Kokoro makes each speaker's base voice from data/voice_cast.json; original
Chatterbox performs every line with the intensity and pace from
data/voice_direction.json; lines whose direction has a sound tag ([sigh],
[laugh]...) are performed by Chatterbox Turbo instead, and kept only if the
take still sounds like that speaker. Whisper checks each take: the first clean
one is kept, otherwise the best of a few. Whispered lines are read quietly and
given a close, hushed sound (still Cal's own voice), and radio lines get the
hand-held radio sound. Each line is saved as
soon as it is done, and lines already recorded with the same text, direction
and voice are skipped, so a rerun only records what changed or is missing.
See README.md in this folder.

Run from the repo root with the voice tools' Python:
    python scripts/tools/voice/voice_lines.py [--only day01_june,day02_morning]
        [--limit N] [--takes 3] [--force] [--dry-run]
"""
import argparse
import gc
import glob
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import warnings
import zlib

# Keep the GPU's memory cache small. Left alone it grows to most of a 16 GB
# Mac within one line and everything after slows down six times over.
os.environ.setdefault("PYTORCH_MPS_HIGH_WATERMARK_RATIO", "0.9")
os.environ.setdefault("PYTORCH_MPS_LOW_WATERMARK_RATIO", "0.5")
warnings.filterwarnings("ignore")

TOOL_VERSION = 1
ROOT = os.getcwd()
OUT_DIR = os.path.join(ROOT, "audio", "voice")
MANIFEST = os.path.join(OUT_DIR, "manifest.json")
WORK = os.path.join(os.path.expanduser("~"), ".cache", "ashfall-voice")
FALLBACKS = os.path.join(WORK, "fallbacks.json")
GPU_RESTART_GB = 7.0  # past this, finish the line and carry on in a fresh process
TAGS = ["laugh", "chuckle", "sigh", "cough", "gasp", "groan", "sniff", "clear throat", "crying", "shush"]
TAG_RE = re.compile(r"\[(%s)\]" % "|".join(TAGS))
SR_OUT = 48000


# --- the lines -----------------------------------------------------------------

def load_json(path, default=None):
    if not os.path.exists(path):
        return default
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def characters():
    data = load_json(os.path.join(ROOT, "data", "characters.json"), {})
    chars = data.get("characters", data)
    if isinstance(chars, list):
        chars = {c.get("id", ""): c for c in chars}
    return chars


def is_radio(dialogue, node, speaker, chars):
    """Same rule as DialogueRunner.is_radio()."""
    if "radio" in node:
        return bool(node["radio"]) and speaker != "cal"
    if "radio" in dialogue:
        return bool(dialogue["radio"]) and speaker != "cal"
    return str(chars.get(speaker, {}).get("radio", "false")).lower() == "true"


def words(s):
    s = TAG_RE.sub(" ", s.lower()).replace("-", " ")
    return re.sub(r"[^a-z0-9' ]", " ", s).split()


def pronounce(text, fixes):
    """The line as the engine is given it: words it says wrong respelled
    (data/voice_cast.json "pronounce"). Whisper still checks the take
    against the script's own spelling."""
    for word, spelt in fixes.items():
        text = re.sub(r"(?i)\b%s\b" % re.escape(word), spelt, text)
    return text


def all_lines():
    chars = characters()
    direction = (load_json(os.path.join(ROOT, "data", "voice_direction.json"), {}) or {}).get("lines", {})
    fixes = (load_json(os.path.join(ROOT, "data", "voice_cast.json"), {}) or {}).get("pronounce", {})
    lines = []
    for path in sorted(glob.glob(os.path.join(ROOT, "data", "dialogue", "*.json"))):
        d = load_json(path)
        did = d.get("id", os.path.splitext(os.path.basename(path))[0])
        for nid, node in d.get("nodes", {}).items():
            text = str(node.get("text", "")).strip()
            if not text:
                continue
            speaker = str(node.get("speaker", ""))
            dr = direction.get(did, {}).get(nid, {})
            say = str(dr.get("say", text)).strip() or text
            if not words(say) and not TAG_RE.search(say):
                continue  # Only "...": nothing to say, and no sound either.
            lines.append({
                "key": f"{did}/{nid}", "dialogue": did, "node": nid, "speaker": speaker,
                "text": text, "say": say,
                "intensity": float(dr.get("intensity", 0.35)),
                "pace": str(dr.get("pace", "normal")),
                "style": str(dr.get("style", "normal")),
                "radio": is_radio(d, node, speaker, chars),
                "turbo": bool(TAG_RE.search(say)),
                "spoken": pronounce(say, fixes),
            })
    return lines


def line_hash(line, cast_entry):
    keep = {k: line[k] for k in ("say", "intensity", "pace", "style", "radio")}
    if line["spoken"] != line["say"]:
        keep["spoken"] = line["spoken"]  # only then, so other lines keep their hash
    if line["style"] == "whisper":
        keep["finish"] = HUSHED_VERSION  # Re-record whispers when their sound changes.
    blob = json.dumps([TOOL_VERSION, keep, cast_entry], sort_keys=True)
    return hashlib.sha1(blob.encode()).hexdigest()[:16]


def out_path(line):
    return os.path.join(OUT_DIR, line["dialogue"], line["node"] + ".ogg")


# --- voices --------------------------------------------------------------------

def run(cmd):
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def make_refs(cast, speakers):
    """Each speaker's reference clip, made once and cached by its cast entry."""
    import numpy as np
    import soundfile as sf
    os.makedirs(os.path.join(WORK, "refs"), exist_ok=True)
    refs, pipe = {}, None
    for who in sorted(speakers):
        entry = cast[who]
        h = hashlib.sha1(json.dumps(entry, sort_keys=True).encode()).hexdigest()[:10]
        out = os.path.join(WORK, "refs", f"{who}_{h}.wav")
        if not os.path.exists(out):
            if pipe is None:
                from kokoro import KPipeline
                pipe = KPipeline(lang_code="a", repo_id="hexgrad/Kokoro-82M")
            raw = out + ".raw.wav"
            chunks = [a.numpy() if hasattr(a, "numpy") else a
                      for _, _, a in pipe(entry["reference"], voice=entry["kokoro"], speed=float(entry["speed"]))]
            sf.write(raw, np.concatenate(chunks).astype(np.float32), 24000)
            pitch = float(entry.get("pitch", 1.0))
            if abs(pitch - 1.0) > 0.001:
                # Pitch and formants down together (older, heavier), same tempo.
                run(["ffmpeg", "-y", "-i", raw, "-af",
                     f"asetrate={int(24000 * pitch)},aresample=24000,atempo={1.0 / pitch:.4f}", out])
                os.remove(raw)
            else:
                os.replace(raw, out)
        refs[who] = out
    return refs


def chatterbox_settings(line, scale=1.0):
    """exaggeration, cfg_weight, temperature for a line's delivery. `scale`
    is the speaker's "intensity_scale" (voice_cast.json): below 1, every
    line is played closer to plain speech (high exaggeration over-acts:
    a sing-song, stressing the wrong words)."""
    i = max(0.0, min(line["intensity"] * scale, 1.0))
    ex = 0.25 + i * 0.85
    cfg = 0.55 - i * 0.3
    if line["pace"] == "slow":
        cfg -= 0.1
    elif line["pace"] == "fast":
        cfg += 0.08
    if line["style"] == "whisper":
        ex = min(ex, 0.35)  # A quiet, held-back read; hushed() does the rest.
    return ex, max(0.15, min(cfg, 0.7)), 0.7 + i * 0.15


def seed_for(line, take, salt):
    """The same takes each time a line is made from the same text, direction
    and voice, except that each retake (a line recorded again unchanged,
    with --force or --keys) gets new ones."""
    return (zlib.crc32(line["key"].encode()) + take * 7919 + salt + line.get("retake", 0) * 104729) % (2 ** 31)


class Voices:
    """Each speaker's prepared voice for one engine, made once."""

    def __init__(self, model, refs):
        self.model, self.refs, self.conds = model, refs, {}

    def use(self, who):
        if who not in self.conds:
            import torch
            # Without inference mode the speaker embedding keeps its encoder's
            # autograd graph: about 0.3 GB of GPU memory per speaker, for good.
            with torch.inference_mode():
                self.model.prepare_conditionals(self.refs[who])
            self.conds[who] = self.model.conds
        self.model.conds = self.conds[who]


def free_gpu(device):
    """Hands the GPU's spare memory back after a line. Returns a note of the
    memory in use / held, and whether what is held has passed
    GPU_RESTART_GB: some of it is never given back, so a long run creeps
    up to the limit and would stop."""
    if device != "mps":
        return "", False
    import torch
    gc.collect()
    torch.mps.empty_cache()
    live, held = torch.mps.current_allocated_memory() / 1e9, torch.mps.driver_allocated_memory() / 1e9
    return f", GPU {live:.1f}/{held:.1f} GB", held > GPU_RESTART_GB


def restart():
    """Carries on in a fresh process, which starts with an empty GPU. Lines
    already kept are skipped and Turbo lines' fallback takes are reused."""
    print("GPU memory is nearly full: carrying on in a fresh process", flush=True)
    sys.stderr.flush()
    os.execv(sys.executable, [sys.executable] + sys.argv)


# --- judging a take ------------------------------------------------------------

ONES = ("zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen "
        "sixteen seventeen eighteen nineteen").split()
TENS = "_ _ twenty thirty forty fifty sixty seventy eighty ninety".split()
HUMS = {"hmm", "hm", "mm", "mmm", "mhm", "hmmm", "mmhmm"}
SHORT = {"dr": "doctor", "mr": "mister", "mrs": "missus", "ok": "okay", "vs": "versus", "aitch": "h"}


def number_words(n):
    """How a number is said: 40 -> forty, 1987 -> nineteen eighty seven."""
    if n < 20:
        return [ONES[n]]
    if n < 100:
        return [TENS[n // 10]] + ([ONES[n % 10]] if n % 10 else [])
    if n < 1000:
        return [ONES[n // 100], "hundred"] + (number_words(n % 100) if n % 100 else [])
    if 1100 <= n < 2000 or 2010 <= n < 2100:  # years: nineteen oh five, nineteen hundred
        rest = n % 100
        if rest == 0:
            return number_words(n // 100) + ["hundred"]
        return number_words(n // 100) + (["oh"] if rest < 10 else []) + number_words(rest)
    if n < 1000000:
        return number_words(n // 1000) + ["thousand"] + (number_words(n % 1000) if n % 1000 else [])
    return [str(n)]


def spoken_words(s):
    """Words as they are heard, so Whisper's spelling of a line matches the
    script's: digits, spelled-out letters (A F two = AF2), apostrophes and
    hums don't count as mistakes."""
    s = TAG_RE.sub(" ", s.lower())
    s = re.sub(r"(?<=\d),(?=\d{3})", "", s)
    s = re.sub(r"(\d)\.(\d)", r"\1 point \2", s)
    s = s.replace("%", " percent ").replace("&", " and ")
    s = re.sub(r"s['’]s\b", "s", s)  # Hollis's = Hollis'
    s = s.replace("-", " ").replace("'", "").replace("’", "")  # before the split: AF-5's = AF5's
    s = re.sub(r"(?<=[a-z])(?=\d)|(?<=\d)(?=[a-z])", " ", s)
    out = []
    for w in re.sub(r"[^a-z0-9 ]", " ", s).split():
        if w.isdigit():
            out += number_words(int(w))
        else:
            out.append("hmm" if w in HUMS else SHORT.get(w, w))
    merged, letters = [], []  # a run of single letters is one spelled-out word
    for w in out + [""]:
        if len(w) == 1 and w.isalpha():
            letters.append(w)
            continue
        if letters:
            merged.append("".join(letters))
            letters = []
        if w:
            merged.append(w)
    return merged


def join_compounds(ws, vocab):
    """Joins two neighbouring words that the other side wrote as one
    (log book = logbook)."""
    out, i = [], 0
    while i < len(ws):
        if i + 1 < len(ws) and ws[i] + ws[i + 1] in vocab and ws[i] not in vocab:
            out.append(ws[i] + ws[i + 1])
            i += 2
        else:
            out.append(ws[i])
            i += 1
    return out


def wer(ref, hyp):
    r, h = spoken_words(ref), spoken_words(hyp)
    r, h = join_compounds(r, set(h)), join_compounds(h, set(r))
    d = list(range(len(h) + 1))
    for i in range(1, len(r) + 1):
        prev, d[0] = d[0], i
        for j in range(1, len(h) + 1):
            cur = min(d[j] + 1, d[j - 1] + 1, prev + (r[i - 1] != h[j - 1]))
            prev, d[j] = d[j], cur
    return d[len(h)] / max(len(r), 1)


class AccentCheck:
    """How un-American a take sounds: 1 - P(US) - P(Canada) from the CommonAccent
    accent classifier (SpeechBrain ECAPA, MIT licence) on the CPU. Lines under
    four words aren't judged: too short to tell. Without SpeechBrain it is off."""

    SOURCE = "Jzuluaga/accent-id-commonaccent_ecapa"

    def __init__(self):
        self.clf = None
        try:
            import huggingface_hub
            download = huggingface_hub.hf_hub_download

            def hub_download(*args, use_auth_token=None, **kwargs):  # SpeechBrain 1.0 passes an argument newer hubs refuse
                return download(*args, **kwargs)

            huggingface_hub.hf_hub_download = hub_download
            from speechbrain.inference.classifiers import EncoderClassifier
            local = huggingface_hub.snapshot_download(self.SOURCE)  # a local copy: no lookups for files it lacks
            self.clf = EncoderClassifier.from_hparams(source=local, savedir=os.path.join(WORK, "accent-model"),
                                                      run_opts={"device": "cpu"})
            labels = self.clf.hparams.label_encoder.ind2lab
            self.north_america = [i for i, label in labels.items() if label in ("us", "canada")]
        except Exception as e:  # noqa: BLE001 - the check is optional
            self.clf = None
            print(f"accent check off ({type(e).__name__}: {e}); see the README's setup", flush=True)

    def score(self, audio, sr, say):
        if self.clf is None or len(words(say)) < 4:
            return 0.0
        import librosa
        import numpy as np
        import torch
        y = audio.mean(axis=1) if audio.ndim > 1 else audio
        y = librosa.resample(y.astype(np.float32), orig_sr=sr, target_sr=16000)
        with torch.inference_mode():
            cos = self.clf.classify_batch(torch.from_numpy(y).unsqueeze(0))[0].reshape(-1).double().numpy()
        p = np.exp(30.0 * (cos - cos.max()))  # cosine scores of the AM-softmax head, to probabilities
        p /= p.sum()
        return round(float(1.0 - p[self.north_america].sum()), 3)


# Little words a natural read hardly ever leans on. A take whose most
# prominent word is one of these has its stress in the wrong place.
LIGHT_WORDS = {"a", "an", "the", "of", "to", "in", "on", "at", "by", "for", "with", "from", "and", "or",
               "but", "as", "is", "am", "are", "was", "were", "be", "been", "its", "than", "into"}
# Whisper's model: large-v3-turbo hears far fewer wrong words than small.en
# did (it heard "Cal" as "Cow"), and its word confidences show mumbling.
ASR_MODEL = "large-v3-turbo"
CLEAR_ENOUGH = 0.75  # mean word confidence of a clean take
FILLERS = HUMS | {"uh", "um", "oh", "ah", "huh", "eh", "hey", "whoa"}  # Whisper is unsure of these however they're said


class Judge:
    """Word errors (Whisper), clarity (Whisper's confidence in each word),
    stress on a little word, pace, clipping, likeness to the speaker and
    accent."""

    def __init__(self, ve, refs):
        import numpy as np
        import soundfile as sf
        from faster_whisper import WhisperModel
        self.np, self.sf, self.ve = np, sf, ve
        self.asr = WhisperModel(ASR_MODEL, device="cpu", compute_type="int8")
        names = sorted({str(c.get("name", k)) for k, c in characters().items()} | {"Walter", "Navarro"})
        self.prompt = ", ".join(names) + "."  # names only: they are what Whisper spells wrong
        self.accent = AccentCheck()
        self.ref_embed = {who: self.embed(sf.read(path)[0], 24000) for who, path in refs.items()}

    def embed(self, audio, sr):
        import librosa
        rate = self.ve.hp.sample_rate  # Resampled here: the encoder's own way needs resampy.
        audio = librosa.resample(audio.astype(self.np.float32), orig_sr=sr, target_sr=rate) if sr != rate else audio
        return self.ve.embeds_from_wavs([audio.astype(self.np.float32)], rate, as_spk=True)

    def stress(self, y16, said):
        """0.15 when the most prominent word (loudness and pitch, against
        the line's other words) is a little word, in a line of five words
        or more; else 0."""
        np = self.np
        import librosa
        if len(said) < 5:
            return 0.0, ""
        f0, voiced, _ = librosa.pyin(y16, fmin=60, fmax=420, sr=16000, frame_length=1024, hop_length=256)
        rms = librosa.feature.rms(y=y16, frame_length=1024, hop_length=256)[0]
        db = 20 * np.log10(np.maximum(rms, 1e-5))
        loud, pitch = [], []
        for w in said:
            a, b = int(w.start * 16000 / 256), max(int(w.end * 16000 / 256), int(w.start * 16000 / 256) + 1)
            loud.append(float(np.max(db[a:b])) if b <= len(db) and a < b else np.nan)
            seg = f0[a:b] if f0 is not None else np.array([])
            seg = seg[~np.isnan(seg)]
            pitch.append(float(12 * np.log2(np.max(seg))) if len(seg) else np.nan)

        def z(v):
            v = np.array(v, dtype=float)
            ok = ~np.isnan(v)
            if ok.sum() < 3 or np.std(v[ok]) < 1e-6:
                return np.zeros(len(v))
            out = (v - np.mean(v[ok])) / np.std(v[ok])
            out[~ok] = 0.0
            return out

        prominence = z(loud) + z(pitch)
        top = int(np.argmax(prominence))
        word = re.sub(r"[^a-z']", "", said[top].word.lower())
        return (0.15, word) if word in LIGHT_WORDS else (0.0, "")

    def score(self, line, path, engine):
        import librosa
        audio, sr = self.sf.read(path)
        dur = len(audio) / sr
        mono = audio.mean(axis=1) if audio.ndim > 1 else audio
        y16 = librosa.resample(mono.astype(self.np.float32), orig_sr=sr, target_sr=16000)
        segs, _ = self.asr.transcribe(y16, beam_size=5, language="en", vad_filter=False,
                                      word_timestamps=True, initial_prompt=self.prompt)
        segs = list(segs)
        heard = " ".join(s.text for s in segs).strip()
        said = [w for s in segs for w in (s.words or [])]
        errors = wer(line["say"], heard)
        trim = 0.0
        if errors > 0 and words(line["say"]):
            # A sound or word the engine put before the line ("Hi,", "Huh."):
            # cut it off, if the rest is the line exactly.
            for k in (1, 2):
                rest = " ".join(w.word.strip() for w in said[k:])
                if len(said) > k and wer(line["say"], rest) == 0:
                    gap_from, gap_to = said[k - 1].end, said[k].start
                    trim = (gap_from + gap_to) / 2 if gap_to > gap_from else max(0.0, gap_to - 0.03)
                    said, heard, errors = said[k:], rest, 0.0
                    break
        probs = [w.probability for w in said]
        prob = float(self.np.mean(probs)) if probs else 0.0
        unclear = [w.word.strip() for w in said
                   if w.probability < 0.5 and re.sub(r"[^a-z]", "", w.word.lower()) not in FILLERS]
        stress, leaned = self.stress(y16, said) if words(line["say"]) else (0.0, "")
        rate = len(words(line["say"])) / max(dur - trim, 0.1)
        slowest = 1.2 if line["pace"] == "slow" or line["style"] == "whisper" else 1.6
        pace = 0.0 if not words(line["say"]) or slowest <= rate <= 3.8 else min(abs(rate - 2.6) * 0.15, 0.5)
        return {"path": path, "engine": engine, "wer": round(errors, 3), "pace": round(pace, 3), "trim": round(trim, 3),
                "prob": round(prob, 3), "unclear": unclear, "stress": stress, "leaned": leaned,
                "clip": 0.2 if self.np.max(self.np.abs(audio)) >= 0.999 else 0.0,
                "sim": round(float(self.embed(audio, sr) @ self.ref_embed[line["speaker"]]), 3),
                "accent": self.accent.score(audio, sr, line["say"]), "heard": heard, "dur": round(dur, 2)}


ACCENT_LIMIT = 0.5  # a take more likely not North American than North American


def cost(row):
    unclear = max(0.0, 0.9 - row.get("prob", 0.9)) + 0.05 * len(row.get("unclear", []))
    return (row["wer"] + row["pace"] + row["clip"] + row.get("accent", 0.0) * 0.5 + unclear
            + row.get("stress", 0.0) - row["sim"] * 0.1)


def clean(row):
    return (row["wer"] == 0 and row["pace"] == 0 and row["clip"] == 0 and row.get("accent", 0.0) <= ACCENT_LIMIT
            and row.get("prob", 1.0) >= CLEAR_ENOUGH and not row.get("unclear") and not row.get("stress"))


# --- finishing ---------------------------------------------------------------

HUSHED_VERSION = 2


def hushed(path):
    """A quiet line spoken close: less chest, a little more breath and air,
    evened out. The voice stays voiced; an unvoiced (vocoded) whisper
    sounded like a ghost (HUSHED_VERSION 1)."""
    tmp = path + ".hush.wav"
    run(["ffmpeg", "-y", "-i", path, "-af",
         "highpass=f=140,equalizer=f=260:t=q:w=1.0:g=-4,equalizer=f=4200:t=q:w=1.4:g=3,"
         "acompressor=threshold=-28dB:ratio=3:attack=6:release=90", tmp])
    os.replace(tmp, path)


def finish(line, src, dst):
    import soundfile as sf
    tmp = dst + ".tmp.wav"
    # Trim both ends, and cut any pause inside the line down to about 0.45 s
    # (ffmpeg keeps the 0.25 s it waits before cutting, plus 0.2 s): Chatterbox
    # sometimes stops for a second or more between sentences.
    trim = ("silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.05,areverse,"
            "silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.12,areverse,"
            "silenceremove=stop_periods=-1:stop_threshold=-45dB:stop_duration=0.25:stop_silence=0.2,"
            "highpass=f=70")
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    run(["ffmpeg", "-y", "-i", src, "-af", trim, "-ar", str(SR_OUT), "-ac", "1", tmp])
    if line["style"] == "whisper":
        hushed(tmp)
    if line["radio"]:
        # A hand-held radio: narrow band, a little grit and hiss. The game adds
        # the static before the line and the click after it.
        rtmp = dst + ".radio.wav"
        run(["ffmpeg", "-y", "-i", tmp, "-af",
             "highpass=f=320,lowpass=f=3200,acompressor=threshold=-24dB:ratio=6:attack=3:release=60,"
             "asoftclip=type=tanh:param=0.8,volume=1.6", "-ar", str(SR_OUT), rtmp])
        dur = sf.info(rtmp).duration
        hiss = dst + ".hiss.wav"
        run(["ffmpeg", "-y", "-f", "lavfi", "-i", f"anoisesrc=color=pink:amplitude=0.01:duration={dur}",
             "-af", "highpass=f=400,lowpass=f=4000", "-ar", str(SR_OUT), "-ac", "1", hiss])
        run(["ffmpeg", "-y", "-i", rtmp, "-i", hiss, "-filter_complex",
             "[0][1]amix=inputs=2:duration=first:normalize=0", "-ac", "1", tmp])
        os.remove(rtmp)
        os.remove(hiss)
    level = {"soft": -21, "whisper": -22, "shout": -16}.get(line["style"], -18)
    wav = dst + ".lvl.wav"
    run(["ffmpeg", "-y", "-i", tmp, "-af", f"loudnorm=I={level}:TP=-1.5:LRA=11,afade=t=in:d=0.02",
         "-ar", str(SR_OUT), "-ac", "1", wav])
    data, sr = sf.read(wav)
    sf.write(dst, data.astype("float32"), sr, format="OGG", subtype="VORBIS")
    os.remove(tmp)
    os.remove(wav)


# --- recording -----------------------------------------------------------------

class Session:
    def __init__(self, manifest, takes, keys_file=""):
        self.manifest, self.takes, self.keys_file = manifest, takes, keys_file
        self.tdir = os.path.join(WORK, "takes")
        os.makedirs(self.tdir, exist_ok=True)
        self.report = open(os.path.join(WORK, "takes.jsonl"), "a", encoding="utf-8")
        self.checks = []

    def take_path(self, line, tag):
        return os.path.join(self.tdir, f"{line['key'].replace('/', '__')}_{tag}.wav")

    def save(self, model, wav, path):
        import numpy as np
        import soundfile as sf
        sf.write(path, wav.squeeze(0).cpu().numpy().astype(np.float32), model.sr)

    def keep(self, line, best, rows):
        src = best["path"]
        if best.get("trim"):  # what the engine said before the line is cut off
            src = best["path"] + ".trim.wav"
            run(["ffmpeg", "-y", "-ss", f"{best['trim']:.3f}", "-i", best["path"], src])
        finish(line, src, out_path(line))
        if src != best["path"]:
            os.remove(src)
        self.manifest[line["key"]] = {"hash": line["hash"], "engine": best["engine"], "wer": best["wer"],
                                      "sim": best["sim"], "accent": best.get("accent", 0.0),
                                      "clear": best.get("prob", 0.0)}
        if line.get("retake"):
            self.manifest[line["key"]]["retake"] = line["retake"]
        with open(MANIFEST, "w", encoding="utf-8") as f:
            json.dump(dict(sorted(self.manifest.items())), f, indent=1)
        self.report.write(json.dumps({"key": line["key"], "say": line["say"], "kept": best["path"], "takes": rows}) + "\n")
        self.report.flush()
        if self.keys_file:
            # Crossed off the --keys file, so a restart doesn't record it again.
            with open(self.keys_file, encoding="utf-8") as f:
                left = [k.strip() for k in f if k.strip() and k.strip() != line["key"]]
            with open(self.keys_file, "w", encoding="utf-8") as f:
                f.write("".join(k + "\n" for k in left))
        if best["wer"] > 0 and words(line["say"]):
            self.checks.append(f"{line['key']}: heard {best['heard']!r} for {line['say']!r}")
        elif best.get("unclear") and words(line["say"]):
            self.checks.append(f"{line['key']}: unclear {', '.join(best['unclear'])}")
        if best.get("accent", 0.0) > ACCENT_LIMIT:
            self.checks.append(f"{line['key']}: accent {best['accent']} not North American")
        for r in rows:
            if os.path.exists(r["path"]):
                os.remove(r["path"])

    def speaker_likeness(self, speaker, lines_by_key):
        """How alike this speaker's recorded Chatterbox lines are to their voice."""
        sims = [e["sim"] for k, e in self.manifest.items()
                if e.get("engine") == "chatterbox" and lines_by_key.get(k, {}).get("speaker") == speaker]
        return sum(sims) / len(sims) if sims else None


def record_chatterbox(session, lines, refs, device, eta_from, cast_scale):
    """Every line with words. Lines meant for Turbo get their Chatterbox take
    here too, as the fallback; it is returned rather than kept."""
    import torch
    from chatterbox.tts import ChatterboxTTS
    model = ChatterboxTTS.from_pretrained(device=device)
    voices = Voices(model, refs)
    judge = Judge(model.ve, refs)
    fallback = {}
    saved = load_json(FALLBACKS, {}) or {}
    started, made = time.time(), 0
    for n, line in enumerate(lines):
        fb = saved.get(line["key"])
        if line["turbo"] and fb and fb["hash"] == line["hash"] and all(os.path.exists(r["path"]) for r in fb["rows"]):
            fallback[line["key"]] = (fb["best"], fb["rows"])
            continue
        voices.use(line["speaker"])
        spoken = re.sub(r"\s{2,}", " ", TAG_RE.sub("", line["spoken"])).strip()
        ex, cfg, temp = chatterbox_settings(line, float(cast_scale.get(line["speaker"], 1.0)))
        rows = []
        for t in range(session.takes):
            torch.manual_seed(seed_for(line, t, 11))
            wav = model.generate(spoken, exaggeration=ex, cfg_weight=cfg, temperature=temp)
            path = session.take_path(line, f"cb{t}")
            session.save(model, wav, path)
            rows.append(judge.score(line, path, "chatterbox"))
            if clean(rows[-1]):
                break
        best = min(rows, key=cost)
        if line["turbo"]:
            fallback[line["key"]] = (best, rows)
            saved[line["key"]] = {"hash": line["hash"], "best": best, "rows": rows}
            with open(FALLBACKS, "w", encoding="utf-8") as f:
                json.dump(saved, f)
        else:
            session.keep(line, best, rows)
        made += 1
        left = (time.time() - started) / made * (len(lines) - n - 1) + eta_from
        note, full = free_gpu(device)
        print(f"[{n + 1}/{len(lines)}] {line['key']:24s} {line['speaker']:8s} {len(rows)} take(s), "
              f"errors {best['wer']}  (about {left / 3600:.1f} h left{note})", flush=True)
        if full and n >= 4:
            restart()
    del model, voices
    if device == "mps":
        torch.mps.empty_cache()
    return fallback, judge


def record_turbo(session, lines, refs, device, fallback, judge, lines_by_key):
    import torch
    from chatterbox.tts_turbo import ChatterboxTurboTTS
    model = ChatterboxTurboTTS.from_pretrained(device=device)
    voices = Voices(model, refs)
    for n, line in enumerate(lines):
        voices.use(line["speaker"])
        rows = []
        for t in range(session.takes + 1):
            torch.manual_seed(seed_for(line, t, 23))
            wav = model.generate(line["spoken"])
            path = session.take_path(line, f"tb{t}")
            session.save(model, wav, path)
            rows.append(judge.score(line, path, "turbo"))
            if line.get("turbo_cast") and words(line["say"]) and clean(rows[-1]):
                break
        if not words(line["say"]):
            # Only a sound ("[sigh] ..."): the take with the fewest words in it.
            best = min(rows, key=lambda r: (len(r["heard"].split()), r["clip"], -r["dur"]))
        else:
            # Turbo has to sound like the speaker's Chatterbox lines (within
            # 0.05), or the line falls back to Chatterbox without the sound.
            usual = session.speaker_likeness(line["speaker"], lines_by_key)
            fb = fallback.get(line["key"])
            if usual is None and fb:
                usual = fb[0]["sim"]
            floor = (usual or 0.0) - 0.05
            pool = [r for r in rows if r["sim"] >= floor and r["wer"] <= 0.25]
            best = min(pool, key=cost) if pool else (fb[0] if fb else min(rows, key=cost))
            if fb:
                rows += fb[1]
        session.keep(line, best, rows)
        note, full = free_gpu(device)
        print(f"[turbo {n + 1}/{len(lines)}] {line['key']:24s} {line['speaker']:8s} kept {best['engine']}, "
              f"errors {best['wer']}, likeness {best['sim']}{note}", flush=True)
        if full and n >= 4:
            restart()
    del model


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--only", default="", help="comma-separated dialogue ids")
    ap.add_argument("--limit", type=int, default=0, help="record at most this many lines")
    ap.add_argument("--takes", type=int, default=3, help="most takes per line")
    ap.add_argument("--force", action="store_true", help="record again even if up to date")
    ap.add_argument("--keys", default="", help="a file of line keys (dialogue/node, one a line) to record again; "
                    "each is crossed off as it is recorded")
    ap.add_argument("--dry-run", action="store_true", help="list what would be recorded")
    args = ap.parse_args()
    if not os.path.isdir(os.path.join(ROOT, "data", "dialogue")):
        sys.exit("Run from the repo root.")
    cast = load_json(os.path.join(ROOT, "data", "voice_cast.json"))["cast"]
    manifest = load_json(MANIFEST, {}) or {}
    only = {s for s in args.only.split(",") if s}
    redo = set()
    if args.keys:
        with open(args.keys, encoding="utf-8") as f:
            redo = {k.strip() for k in f if k.strip()}
    everything = all_lines()
    todo = []
    for line in everything:
        if only and line["dialogue"] not in only and line["key"] not in redo:
            continue
        if line["speaker"] not in cast:
            print(f"! no voice for speaker '{line['speaker']}' ({line['key']})")
            continue
        h = line_hash(line, cast[line["speaker"]])
        if (not args.force and line["key"] not in redo and manifest.get(line["key"], {}).get("hash") == h
                and os.path.exists(out_path(line))):
            continue
        line["hash"] = h
        before = manifest.get(line["key"], {})
        if before.get("hash") == h:  # recorded again unchanged: new takes, not the same ones
            line["retake"] = int(before.get("retake", 0)) + 1
        if cast[line["speaker"]].get("engine") == "turbo":
            # A Turbo speaker: every line by Turbo, no Chatterbox fallback.
            line["turbo"] = line["turbo_cast"] = True
        todo.append(line)
    if args.limit:
        todo = todo[:args.limit]
    turbo = [l for l in todo if l["turbo"]]
    spoken = [l for l in todo if words(l["say"]) and not l.get("turbo_cast")]
    print(f"{len(todo)} lines to record ({len(turbo)} by Turbo), up to {args.takes} takes each")
    if args.dry_run or not todo:
        for l in todo[:40]:
            print(f"  {l['key']:28s} {l['speaker']:8s} {'T' if l['turbo'] else ' '} {l['say'][:70]}")
        return
    import torch
    device = "mps" if torch.backends.mps.is_available() else "cpu"
    os.makedirs(OUT_DIR, exist_ok=True)
    refs = make_refs(cast, {l["speaker"] for l in todo})
    session = Session(manifest, args.takes, args.keys)
    scale = {who: float(entry.get("intensity_scale", 1.0)) for who, entry in cast.items()}
    fallback, judge = record_chatterbox(session, spoken, refs, device, eta_from=len(turbo) * 40, cast_scale=scale)
    if turbo:
        record_turbo(session, turbo, refs, device, fallback, judge, {l["key"]: l for l in everything})
    if os.path.exists(FALLBACKS):
        os.remove(FALLBACKS)
    fell_back = [l["key"] for l in turbo if manifest.get(l["key"], {}).get("engine") != "turbo"]
    print(f"recorded {len(todo)} lines; {len(fell_back)} of {len(turbo)} Turbo lines fell back to Chatterbox")
    for c in session.checks:
        print("  check:", c)


if __name__ == "__main__":
    main()
