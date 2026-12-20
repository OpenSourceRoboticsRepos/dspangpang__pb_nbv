#!/bin/bash
# Headless PB-NBV comparison demo: runs the upstream start_benchmark_<method>.py drivers on a
# subset of the authors' test objects, then evaluates coverage and planning time per method.
#   OBJECTS  "<set>/<obj> ..."  (default: one LINEMOD and one Stanford object)
#   METHODS  subset of "pb mcmf see nbvnet" (default: all four)
#   METHOD_TIMEOUT seconds per method (default 3600)
set -u
source /opt/ros/noetic/setup.bash
source "${WORK_DIR}devel/setup.bash"
export PATH=/usr/local/lib/pbnbv-shim:$PATH
export GAZEBO_PLUGIN_PATH="${WORK_DIR}devel/lib:${GAZEBO_PLUGIN_PATH:-}"
export ROS_HOME="${ROS_HOME:-$(mktemp -d)}"

OBJECTS="${OBJECTS:-lm_models/obj_000001 stanford_models/obj_000001}"
METHODS="${METHODS:-pb mcmf see nbvnet}"
METHOD_TIMEOUT="${METHOD_TIMEOUT:-3600}"
OUT="${OUT_DIR:-/out}"
DATA=/data/models
ENV_DIR="${WORK_DIR}src/gazebo_benchmark_env/env_startup"
SCRIPTS="${ENV_DIR}/script"

if [ ! -d "$DATA" ]; then
  echo "[demo] ERROR: mount the authors' test models at $DATA"; echo "[demo] RESULT: FAIL"; exit 1
fi

# Model tree expected by the scripts: models/<set>/{sdf,dae,pcd}; only the selected objects get an sdf
for s in hb_models lm_models stanford_models; do
  mkdir -p "${ENV_DIR}/models/$s/sdf"
  rm -f "${ENV_DIR}/models/$s/sdf/"*.sdf
  for d in dae pcd; do ln -sfn "$DATA/$s/$d" "${ENV_DIR}/models/$s/$d"; done
done
for o in $OBJECTS; do
  s="${o%%/*}"; n="${o##*/}"
  sed "s#/root/work_place/pb_nbv/#${WORK_DIR}#g" "$DATA/$s/sdf/$n.sdf" > "${ENV_DIR}/models/$s/sdf/$n.sdf"
done
echo "[demo] objects: $OBJECTS"
echo "[demo] methods: $METHODS"

# Gazebo camera sensors need an OpenGL context even with gzserver only: use a virtual display
if [ -z "${DISPLAY:-}" ]; then
  Xvfb :99 -screen 0 1280x1024x24 > "$ROS_HOME/xvfb.log" 2>&1 &
  export DISPLAY=:99
fi
roscore > "$ROS_HOME/roscore.log" 2>&1 &
sleep 5

declare -A SCRIPT=( [pb]=start_benchmark_pb.py [mcmf]=start_benchmark_mcmf.py [see]=start_benchmark_see.py [nbvnet]=start_benchmark_nbv_net.py )
cd "$SCRIPTS" || exit 1
for m in $METHODS; do
  echo "[demo] ===== method $m ====="
  start=$(date +%s)
  # the drivers leave roslaunch children running that keep stdout open: log to a file, not a pipe
  # scvp_core_node reads console commands from stdin in a loop: give it a stdin that never
  # delivers data (at EOF it prints "Wrong command.Retry" endlessly, gigabytes per minute)
  timeout "$METHOD_TIMEOUT" python3 "${SCRIPT[$m]}" > "$ROS_HOME/$m.log" 2>&1 < <(tail -f /dev/null)
  echo "[demo] driver exit code $?"
  grep -E "Time cost|NBV algorithm|Model spawned|Traceback|Error" "$ROS_HOME/$m.log" | tail -n 60
  echo "[demo] method $m finished in $(( $(date +%s) - start )) s"
  rosnode kill -a > /dev/null 2>&1
  killall -q gzserver gzclient scvp_core_node pb_core_node see_main tail 2>/dev/null
  sleep 5
done

python3 /root/work_place/pb_nbv/docker/demo/evaluate.py "${ENV_DIR}/res_data" "${ENV_DIR}/models" $METHODS
rc=$?
mkdir -p "$OUT" && cp -r "${ENV_DIR}/res_data/." "$OUT/" 2>/dev/null
cp "$ROS_HOME"/*.log "$OUT/" 2>/dev/null
killall -q roscore rosmaster Xvfb 2>/dev/null
exit $rc
