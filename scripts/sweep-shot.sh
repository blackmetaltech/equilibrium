#!/usr/bin/env zsh
# scripts/sweep-shot.sh <out_dir> <LEVEL> <open|mid|result|fail> : ONE look-audit shot at 1920x1080 on the NVIDIA GPU (core/qa/gpu-shot.sh, shared lock),
# from a throwaway run that never touches a save (CB_NOAUTOSAVE, no save dir written). open = what the job shows first; mid = played the expert way,
# card put away; result = the expert run's result card; fail = the level's naive player (the common mistake). Writes <out>/<L>-<phase>.png and a
# labelled 640x360 JPEG for the contact sheet. LEVEL: L00..L39, C (Career), LIB_* (library stages), LIBRARY (the library screen, on styrene).
here=${0:A:h:h}; O=${1:?out}; L=${2:?level}; P=${3:?phase}; mkdir -p $O; O=${O:A}
cd $here
env=(CB_NOCOACH=1 CB_AUTOSTART=learner)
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
f=$O/$L-$P.png
SHOT_AT=${SHOT_AT:-10} GPU_LOG=$O/$L-$P.log timeout 120 zsh core/qa/gpu-shot.sh 1920x1080 $f $env >/dev/null 2>&1
if [[ -f $f ]]; then
  lab=${L/#C/Career}; [[ $L == C* && $L != C ]] && lab=$L
  magick $f -resize 640x360 -font DejaVu-Sans -gravity northwest -fill white -undercolor '#000000b0' -pointsize 20 -annotate +6+6 " $lab $P " -quality 85 $O/$L-$P.jpg
  echo "ok $f"; grep -E "SCRIPT ERROR" $O/$L-$P.log | head -3
else echo "no shot for $L $P (see $O/$L-$P.log)"; fi
