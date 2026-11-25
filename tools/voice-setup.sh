#!/bin/zsh
# One-time setup for tools/make_voice.py: a Python environment with the Piper voice engine, and the
# Romanian "Liana" voice model. The environment lives under a SHORT path on purpose: Piper's phonemizer
# (espeak-ng) fails when its data folder path is longer than ~160 characters.
set -e
ROOT="${0:A:h:h}"
C="$HOME/Library/Caches/pasaport-tts"
mkdir -p "$C" "$ROOT/build/tts/model"
[ -d "$C/venv" ] || python3 -m venv "$C/venv"
"$C/venv/bin/pip" install --quiet piper-tts
cd "$ROOT/build/tts/model"
for f in ro_RO-liana-high.onnx ro_RO-liana-high.onnx.json; do
  [ -s "$f" ] || curl -sL -o "$f" "https://huggingface.co/eduardem/piper-liana-romanian/resolve/main/voices/liana-high/$f"
done
echo "ready: run  $C/venv/bin/python tools/make_voice.py"
