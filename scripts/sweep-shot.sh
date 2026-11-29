#!/usr/bin/env zsh
# scripts/sweep-shot.sh <out_dir> <LEVEL> <open|mid|result|fail> : ONE look-audit shot at 1920x1080 on the NVIDIA GPU (core/qa/gpu-shot.sh, shared lock),
# from a throwaway run that never touches a save (CB_NOAUTOSAVE, no save dir written). open = what the job shows first; mid = played the expert way,
# card put away; result = the expert run's result card; fail = the level's naive player (the common mistake). Writes <out>/<L>-<phase>.png and a
# labelled 640x360 JPEG for the contact sheet. LEVEL: L00..L39, C (Career), LIB_* (library stages), LIBRARY (the library screen, on styrene).
here=${0:A:h:h}; O=${1:?out}; L=${2:?level}; P=${3:?phase}; mkdir -p $O; O=${O:A}
cd $here
# Throwaway data folder for every run (the owner's ~/.local/share is never touched): settings, saves and the sidecar's files go here.
SHOT_DATA=${SHOT_DATA:-${TMPDIR:-/tmp}/eq-sweep-data-$$}
case $SHOT_DATA in ""|$HOME/.local/share|$HOME/.local/share/*) echo "sweep-shot: refusing: SHOT_DATA must be a throwaway folder, not '$SHOT_DATA'"; exit 4 ;; esac
rm -rf $SHOT_DATA; mkdir -p $SHOT_DATA
env=(XDG_DATA_HOME=$SHOT_DATA CB_NOCOACH=1 CB_AUTOSTART=learner)
[[ ${env[1]} == XDG_DATA_HOME=$SHOT_DATA && -d $SHOT_DATA ]] || { echo "sweep-shot: refusing: no throwaway XDG_DATA_HOME"; exit 4; }
case $L in
  LIBRARY) env+=(CB_LEVEL=L01 CB_HOME=library:styrene) ;;
  *) env+=(CB_LEVEL=$L) ;;
esac
if [[ $L != LIBRARY ]]; then
  case $P in
    open) env+=(CB_CAM="nbclose") ;;
    mid) [[ $L == C ]] && env+=(CB_FF=6 CB_CAM="nbclose|plant") || env+=(CB_AUTOPLAY=expert:40 CB_CAM="endclose|nbclose|plant") ;;
    result) env+=(CB_AUTOPLAY=expert:40 CB_CAM="nbclose|plant") ;;
    fail) env+=(CB_AUTOPLAY=naive:40 CB_CAM="nbclose|plant") ;;
  esac
fi
RES=${RES:-1920x1080}; f=$O/$L-$P.png; [[ $RES == 1920x1080 ]] || f=$O/$L-$P-$RES.png
SHOT_AT=${SHOT_AT:-10} GPU_LOG=$O/$L-$P.log timeout 120 zsh core/qa/gpu-shot.sh $RES $f $env >/dev/null 2>&1
if [[ -f $f ]]; then
  lab=${L/#C/Career}; [[ $L == C* && $L != C ]] && lab=$L
  magick $f -resize 640x360 -font DejaVu-Sans -gravity northwest -fill white -undercolor '#000000b0' -pointsize 20 -annotate +6+6 " $lab $P " -quality 85 ${f:r}.jpg
  echo "ok $f"; grep -E "SCRIPT ERROR" $O/$L-$P.log | head -3
else echo "no shot for $L $P (see $O/$L-$P.log)"; fi
rm -rf $SHOT_DATA
