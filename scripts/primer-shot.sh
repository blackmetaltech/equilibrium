#!/usr/bin/env zsh
# scripts/primer-shot.sh <out_dir> <card[:step]> [LEVEL] : ONE still of a concept card (ui/primers) on the NVIDIA GPU (core/qa/gpu-shot.sh, shared lock),
# opened over LEVEL (default: the card's first stage is not needed; L10's drafting table is the backdrop) with the notebook put away. RES=WxH (default
# 1920x1080). SHOW=1 presses Show first (the answered state). A throwaway data folder for every run: the owner's save and settings are never touched. Writes <out>/<card>-s<step>[-<RES>].png.
here=${0:A:h:h}; O=${1:?out}; C=${2:?card[:step]}; L=${3:-L10}; mkdir -p $O; O=${O:A}
cd $here
SHOT_DATA=${SHOT_DATA:-${TMPDIR:-/tmp}/eq-primer-data-$$}
case $SHOT_DATA in ""|$HOME/.local/share|$HOME/.local/share/*) echo "primer-shot: refusing: SHOT_DATA must be a throwaway folder, not '$SHOT_DATA'"; exit 4 ;; esac
rm -rf $SHOT_DATA; mkdir -p $SHOT_DATA
env=(XDG_DATA_HOME=$SHOT_DATA CB_NOCOACH=1 CB_AUTOSTART=learner CB_LEVEL=$L CB_CAM=nbclose CB_PRIMER=$C)
[[ ${env[1]} == XDG_DATA_HOME=$SHOT_DATA && -d $SHOT_DATA ]] || { echo "primer-shot: refusing: no throwaway XDG_DATA_HOME"; exit 4; }
[[ -n $PHONE ]] && env+=(CB_LAYOUT=phone)
[[ -n $SHOW ]] && env+=(CB_PRIMER_SHOW=1)   # SHOW=1: the demo step after the first press (Show), file <card>-s<step>-shown
RES=${RES:-1920x1080}; n=${C/:/-s}; [[ $C == *:* ]] || n=$C-s1
f=$O/$n.png; [[ $RES == 1920x1080 ]] || f=$O/$n-$RES.png; [[ -n $SHOW ]] && f=${f:r}-shown.png
[[ -n $PHONE ]] && f=${f:r}-phone.png
SHOT_AT=${SHOT_AT:-10} GPU_LOG=${f:r}.log timeout 120 zsh core/qa/gpu-shot.sh $RES $f $env >/dev/null 2>&1
if [[ -f $f ]]; then echo "ok $f"; grep -E "SCRIPT ERROR" ${f:r}.log | head -3; else echo "no shot for $C (see ${f:r}.log)"; fi
rm -rf $SHOT_DATA
