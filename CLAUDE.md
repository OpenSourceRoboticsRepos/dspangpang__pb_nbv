# CLAUDE.md

## What this is

PB-NBV (Jia et al., RA-L 2025): a projection-based Next-Best-View planner for reconstructing
unknown objects. The observed voxel map is clustered into ellipsoids (GMM) and candidate views
are scored by projecting the ellipsoids onto the image plane instead of ray-casting.
The repository also contains the baselines of the paper's simulation comparison (MCMF, SCVP,
NBV-Net, MA-SCVP in `scvp_core`; SEE in `see_core`) and the real/simulated arm-turntable system.

## Layout

- `src/pb_core` - PB-NBV ROS node (`pb_core_node`, service `nbv_ros_node_trigger`, config `config/config.json`).
- `src/scvp_core` - MCMF / SCVP / NBV-Net / MA-SCVP baselines (`scvp_core_node`; `nbv-net/` with a bundled checkpoint; SCVP weights on Kaggle).
- `src/see_core`, `src/see_common` - SEE baseline.
- `src/gazebo_benchmark_env` - Gazebo "Simulation Comparison Platform" (`env_startup`: world, launch,
  `script/start_benchmark_<method>.py` drivers, `draw_result_*.py` evaluation) and a RealSense D435 Gazebo plugin.
- `src/arm_turntable_nbv_bt`, `src/hardware` - Elfin arm + turntable system (MoveIt, behaviour trees); not used here.
- `3rdparty/` - zipped lemon, gflags, glog (built from source), CSerialPort (real robot only).

## Build / run (native)

ROS Noetic desktop-full plus the apt packages in the README, build the 3rdparty libraries,
`export WORK_DIR=<repo>/`, put the authors' test models in
`src/gazebo_benchmark_env/env_startup/models/`, `catkin_make`, then run
`python3 src/gazebo_benchmark_env/env_startup/script/start_benchmark_<pb|mcmf|see|nbv_net|scvp>.py`.
Each driver spawns every object in Gazebo, runs 10 NBV iterations and stores per-iteration
point clouds, poses and planning times under `env_startup/res_data/`.
Configs hard-code `/root/work_place/pb_nbv/`.

## Docker (replication)

- `Dockerfile` (ROS Noetic desktop-full): builds the 3rdparty libs and the catkin workspace at
  `/root/work_place/pb_nbv` (arm/hardware packages CATKIN_IGNOREd), CPU torch for NBV-Net.
- `docker/demo/run_demo.sh` (default CMD): links the mounted models (`/data/models`), writes sdf files
  for the objects in `OBJECTS`, starts roscore + Xvfb, runs the upstream drivers for each method in
  `METHODS`, then `docker/demo/evaluate.py` prints coverage (5 mm threshold, as in
  `draw_result_compare.py`) and mean planning time per view, and `[demo] RESULT: PASS|FAIL`.
- `docker/demo/roslaunch_headless.sh`: `roslaunch` shim that adds `gui:=false` to the Gazebo launch.

```
docker build -t osrr/dspangpang__pb_nbv:demo .
docker run --rm -v <data>/models:/data/models:ro -v <out>:/out osrr/dspangpang__pb_nbv:demo
```
