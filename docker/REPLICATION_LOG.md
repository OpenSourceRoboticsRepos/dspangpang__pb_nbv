---
venue: RAL
year: 2025
repo: dspangpang__pb_nbv
url: https://github.com/dspangpang/pb_nbv
commit: 33fc488
paper: "PB-NBV: Efficient Projection-Based Next-Best-View Planning Framework for Reconstruction of Unknown Objects"
languages: C++, Python
ros: ROS 1 Noetic
upstream_docker: none
replication_files: CLAUDE.md, Dockerfile, docker/demo/run_demo.sh, docker/demo/evaluate.py, docker/demo/roslaunch_headless.sh
base_image: osrf/ros:noetic-desktop-full
gpu_required: "no"
data: downloaded authors' test models (Google Drive models.zip, 1.55 GB; 4.3 GB unzipped)
demo: headless Gazebo comparison platform; upstream drivers run PB, MCMF, SEE and NBV-Net for 10 views on 6 test objects (2 LINEMOD, 2 HomebrewedDB, 2 Stanford); coverage (5 mm) and planning time per view
run_command: docker build -t osrr/dspangpang__pb_nbv:demo . && docker run --rm --memory=20g -v <data>/models:/data/models:ro -v <out>:/out osrr/dspangpang__pb_nbv:demo
result: success
result_detail: "6 objects x 10 views, means: PB coverage 0.985 at 2.69 s/view; MCMF 0.876 at 27.9 s (PB 10.4x faster); NBV-Net 0.868 at 6.80 s; SEE 0.744 at 1.45 s (paper: Ours-F 98.41%/5.10 s, MCMF 88.46%/27.16 s, NBV-Net 85.40%/6.91 s, SEE 73.24%/14.49 s)"
fixes: snapshots.ros.org apt source (403) replaced by packages.ros.org; pip upgraded for open3d 0.18 wheels and PyYAML installed with --ignore-installed; arm/hardware packages CATKIN_IGNOREd; roslaunch shim adds gui:=false; Xvfb for the Gazebo camera sensor; driver output to a file (leftover roslaunch children kept the pipe open); scvp_core_node given a blocking stdin (at EOF it printed 'Wrong command.Retry' at GB/min)
image_size: 7.3 GB
build_minutes: 15
work_minutes: 110
date: "2026-12-20"
---

## Summary

PB-NBV replaces ray-casting in Next-Best-View planning with the projection of ellipsoids
fitted to the voxel map. The paper's claim (Table I, 55 objects, 10 iterations): higher
coverage than the baselines at a much lower planning time than the ray-casting baselines
(Ours-F 98.41% at 5.10 s/iteration vs. MCMF 88.46% at 27.16 s). The repository's
"Simulation Comparison Platform" (ROS Noetic + Gazebo 11 + RealSense D435 plugin) was
containerised and run headless and CPU-only on 6 of the authors' test objects with PB and
three baselines: MCMF, SEE and NBV-Net (NBV-Net uses the checkpoint bundled in the repo).
Over the 6 objects, PB reached a mean coverage of 0.985 at 2.69 s per view. MCMF reached
0.876 at 27.9 s, so PB was 10.4x faster with 11 points more coverage. NBV-Net reached
0.868 at 6.80 s and SEE 0.744 at 1.45 s. The coverage ranking and the PB/MCMF/NBV-Net
coverage and times are close to the paper's Table I. The main claim is reproduced on this
subset.

PB itself needs no training. SCVP was not run: its weights are only on Kaggle, which needs
a login. The NBV-Net weights are bundled, so no training was needed for any method compared.

## Repository

- `src/pb_core`: PB-NBV ROS node (service `nbv_ros_node_trigger`, `config/config.json`).
- `src/scvp_core`: MCMF / SCVP / NBV-Net / MA-SCVP baselines (`scvp_core_node`; `nbv-net/my_checkpoint.pth.tar` bundled).
- `src/see_core`, `src/see_common`: SEE baseline.
- `src/gazebo_benchmark_env`: Gazebo world, D435 plugin, `env_startup/script/start_benchmark_<method>.py` drivers and `draw_result_*.py` evaluation.
- `src/arm_turntable_nbv_bt`, `src/hardware`: real/simulated Elfin arm + turntable (README: "coming soon"); not built.
- `3rdparty/`: zipped lemon, gflags, glog (built from source in the image).
- Test models: Google Drive `models.zip` (hb/lm/stanford sets, with dae, pcd and sdf files whose URIs point to `/root/work_place/pb_nbv/...`). Configs also hard-code `/root/work_place/pb_nbv/`, so the image keeps that path.

## Steps

1. Read the README and the drivers. Each driver starts Gazebo via `roslaunch env_startup benchmark_gazebo_env_startup.launch` (gui on by default), spawns every object in `models/<set>/sdf`, starts the planner node, and runs 10 NBV iterations. For each iteration it stores the point cloud, poses and planning time (`time.txt`) under `res_data/<set>_<method>/<obj>/iter_i`. The upstream evaluation (`draw_result_compare.py`) computes coverage as the fraction of ground-truth points with a scanned point within 5 mm.
2. Downloaded the test models from the public Google Drive link without login (1.55 GB zip; 55 objects: 33 hb, 15 lm, 7 stanford).
3. Wrote the `Dockerfile` (osrf/ros:noetic-desktop-full plus the README apt packages, the bundled lemon/gflags/glog, open3d 0.18, CPU torch 2.4.1). Arm/hardware packages are CATKIN_IGNOREd.
   - `apt-get update`: `snapshots.ros.org/noetic/final ... 403 Forbidden`. Replaced it with packages.ros.org and the current `ros.key`.
   - `No matching distribution found for open3d==0.18.0`: focal's pip 20 is too old. Upgraded pip (`-U "pip<25"`). Then `uninstall-distutils-installed-package` for PyYAML 5.3.1, fixed by installing PyYAML first with `--ignore-installed`.
   - catkin_make built all remaining packages with no source changes.
4. Demo driver `docker/demo/run_demo.sh`:
   - Links the mounted models and writes sdf files only for the selected objects (`OBJECTS`), with the URIs rewritten.
   - Starts Xvfb (the Gazebo camera sensor needs a GL context) and roscore.
   - Puts a `roslaunch` shim first in PATH; it adds `gui:=false headless:=true` to the Gazebo launch only.
   - Runs the upstream drivers unmodified, then `docker/demo/evaluate.py`. This is the same coverage metric as upstream, without the Times New Roman plotting.
5. Smoke test (PB, lm obj_000001): 10 views, coverage 1.000, 2.29 s/view. The demo then hung: the driver's leftover roslaunch children kept the stdout pipe open. Driver output now goes to a log file.
6. First full run: `mcmf.log` grew to 3.7 GB in 3 minutes. `scvp_core_node` has a console thread doing `cin >> cmd` in a loop, and at EOF it prints `Wrong command.Retry` endlessly. Fixed by giving the driver a stdin that never delivers data (`< <(tail -f /dev/null)`), then restarted.
7. Full run: 6 objects x 4 methods, detached container, 96 min wall time (MCMF 30 min, SEE 50 min, NBV-Net 9 min, PB 6 min, including Gazebo spawn and sleep overheads).

## Result

```
[demo] method  object                     views  coverage  mean_time_s  total_time_s  coverage_per_view
[demo] mcmf    hb_models/obj_000001          10     0.889       12.362        123.62  curve=0.45,0.56,0.58,0.87,0.88,0.88,0.88,0.88,0.88,0.89
[demo] mcmf    hb_models/obj_000010          10     0.651       44.911        449.11  curve=0.10,0.32,0.47,0.50,0.54,0.61,0.64,0.65,0.65,0.65
[demo] mcmf    lm_models/obj_000001          10     0.993        4.849         48.49
[demo] mcmf    lm_models/obj_000005          10     0.967       17.498        174.98
[demo] mcmf    stanford_models/obj_000001    10     0.897       23.953        239.53
[demo] mcmf    stanford_models/obj_000003    10     0.859       63.761        637.61
[demo] see     hb_models/obj_000001           5     0.996        0.173          0.87
[demo] see     hb_models/obj_000010          10     0.642        1.643         16.43
[demo] see     lm_models/obj_000001           5     0.894        0.174          0.87
[demo] see     lm_models/obj_000005          10     0.542        0.357          3.57
[demo] see     stanford_models/obj_000001    10     0.894        0.557          5.57
[demo] see     stanford_models/obj_000003    10     0.493        5.808         58.08
[demo] nbvnet  hb_models/obj_000001          10     0.929        5.954         59.54
[demo] nbvnet  hb_models/obj_000010          10     0.755        8.573         85.73
[demo] nbvnet  lm_models/obj_000001          10     0.914        5.806         58.06
[demo] nbvnet  lm_models/obj_000005          10     0.904        6.392         63.92
[demo] nbvnet  stanford_models/obj_000001    10     0.958        6.473         64.73
[demo] nbvnet  stanford_models/obj_000003    10     0.746        7.586         75.86
[demo] pb      hb_models/obj_000001          10     1.000        2.540         25.40  curve=0.46,0.79,0.96,1.00,1.00,1.00,1.00,1.00,1.00,1.00
[demo] pb      hb_models/obj_000010          10     0.968        2.859         28.59  curve=0.10,0.52,0.77,0.78,0.85,0.96,0.96,0.97,0.97,0.97
[demo] pb      lm_models/obj_000001          10     1.000        2.283         22.83
[demo] pb      lm_models/obj_000005          10     1.000        2.952         29.52
[demo] pb      stanford_models/obj_000001    10     1.000        3.007         30.07
[demo] pb      stanford_models/obj_000003     9     0.941        2.520         22.68
[demo] ---- mean over objects ----
[demo] mcmf    objects=6  final_coverage=0.876  planning_time_per_view=27.889 s
[demo] see     objects=6  final_coverage=0.744  planning_time_per_view=1.452 s
[demo] nbvnet  objects=6  final_coverage=0.868  planning_time_per_view=6.797 s
[demo] pb      objects=6  final_coverage=0.985  planning_time_per_view=2.694 s
[demo] pb vs mcmf: coverage +0.109, time ratio 10.4x
[demo] pb vs see: coverage +0.241, time ratio 0.5x
[demo] pb vs nbvnet: coverage +0.117, time ratio 2.5x
[demo] RESULT: PASS
```

Comparison with the paper's Table I (55 objects, i7-14700F):

| Method | Coverage paper | Coverage here (6 obj.) | Time/view paper | Time/view here |
|---|---|---|---|---|
| PB (Ours-F, full sphere, the driver's default `pb-4-10-0.9,0,0`) | 98.41% | 98.5% | 5.10 s | 2.69 s |
| MCMF | 88.46% | 87.6% | 27.16 s | 27.9 s |
| NBV-Net | 85.40% | 86.8% | 6.91 s | 6.80 s |
| SEE | 73.24% | 74.4% | 14.49 s | 1.45 s |
| SCVP | 86.08% | not run (weights on Kaggle, login needed) | 1.45 s | - |

## How to reproduce

```
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/dspangpang__pb_nbv.git
cd dspangpang__pb_nbv
docker build -t osrr/dspangpang__pb_nbv:demo .
# download models.zip from the README's Google Drive link and unzip it into <data> (gives <data>/models/...)
mkdir -p <out> && chmod 777 <out>
docker run --rm --memory=20g -v <data>/models:/data/models:ro -v <out>:/out \
  -e OBJECTS="lm_models/obj_000001 lm_models/obj_000005 hb_models/obj_000001 hb_models/obj_000010 stanford_models/obj_000001 stanford_models/obj_000003" \
  -e METHODS="mcmf see nbvnet pb" -e METHOD_TIMEOUT=3000 osrr/dspangpang__pb_nbv:demo
```

The default (no `OBJECTS`/`METHODS`) runs one LINEMOD and one Stanford object with all four
methods. `-e METHODS=pb` with one object takes about 2 minutes.

## Limitations / notes

- 6 of the paper's 55 objects (2 per set), one run each. The per-object spread is large: MCMF ranges from 4.8 to 63.8 s/view depending on object size.
- Absolute times: CPU only. gzserver renders the D435 through Xvfb/Mesa and uses several cores during planning, so times are not directly comparable to the paper's machine. PB was faster here than in the paper (2.7 vs 5.1 s), while MCMF and NBV-Net matched it.
- SEE stopped by its own termination criterion after 5 views on hb obj_000001 and lm obj_000001. Like upstream, the coverage is the last view's. Its planning time here (1.45 s) is much lower than the paper's 14.49 s. The SEE driver took 50 min of wall time, mostly waiting and retrying in the driver, not planning.
- PB on stanford obj_000003 stored 9 views. The 10th iteration produced no point cloud, and `pb.log` has many `Error in search: [nan nan ...] is out of OcTree bounds!` messages. The coverage reported is after 9 views (0.941).
- SCVP and MA-SCVP not compared: SCVP weights are only on Kaggle (login required), and the MA-SCVP checkpoint is not released. NBV-Net ran with the bundled checkpoint on CPU torch.
- The real-robot and arm/turntable simulation platforms are "coming soon" in the README and were not built.
- The drivers rewrite tracked config files (`pb_core/config/config.json`, `scvp_core/config/DefaultConfiguration.yaml`, `see_core/launch/run_see.launch`) inside the container only.
- The image runs as the non-root user `nbv`. `/root` is made world-readable because of the hard-coded `/root/work_place/pb_nbv` paths.
