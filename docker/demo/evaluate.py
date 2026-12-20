"""Coverage / planning-time summary of the PB-NBV benchmark results.

Coverage follows the upstream draw_result_compare.py: fraction of ground-truth model points
with an accumulated scanned point within 5 mm, after each NBV iteration.
"""
import os
import sys

import numpy as np
import open3d as o3d


def evaluate_object(obj_dir, gt_path, threshold=0.005):
    gt = np.asarray(o3d.io.read_point_cloud(gt_path).points)
    iters = sorted((d for d in os.listdir(obj_dir) if d.startswith("iter_")), key=lambda d: int(d.split("_")[1]))
    acc = o3d.geometry.PointCloud()
    coverage, times = [], []
    for it in iters:
        pcd = os.path.join(obj_dir, it, "point_cloud.pcd")
        tfile = os.path.join(obj_dir, it, "time.txt")
        if not os.path.exists(pcd):
            continue
        if os.path.exists(tfile):
            with open(tfile, encoding="utf-8") as f:
                times.append(float(f.read().split()[0]))
        acc += o3d.io.read_point_cloud(pcd)
        dist = np.asarray(o3d.geometry.PointCloud(o3d.utility.Vector3dVector(gt)).compute_point_cloud_distance(acc))
        coverage.append(float(np.mean(dist < threshold)))
    return coverage, times


def main():
    res_dir, model_dir, methods = sys.argv[1], sys.argv[2], sys.argv[3:]
    folder_of = {"pb": "pb-4-10-0.9,0,0", "mcmf": "mcmf", "see": "see", "nbvnet": "nbvnet"}
    ok = True
    print("[demo] method  object                     views  coverage  mean_time_s  total_time_s  coverage_per_view")
    summary = {}
    for m in methods:
        covs, mtimes = [], []
        for d in sorted(os.listdir(res_dir)):
            if not d.endswith("_" + folder_of[m]):
                continue
            model_set = d[: -len(folder_of[m]) - 1]
            for obj in sorted(os.listdir(os.path.join(res_dir, d))):
                obj_dir = os.path.join(res_dir, d, obj)
                if not os.path.isdir(obj_dir):
                    continue
                cov, times = evaluate_object(obj_dir, os.path.join(model_dir, model_set, "pcd", obj + ".pcd"))
                if not cov:
                    print(f"[demo] {m:7s} {model_set}/{obj:16s} no scans")
                    ok = False
                    continue
                mean_t = float(np.mean(times)) if times else float("nan")
                print(f"[demo] {m:7s} {model_set + '/' + obj:26s} {len(cov):5d}  {cov[-1]:8.3f}  {mean_t:11.3f}  {sum(times):12.2f}  curve=" + ",".join(f"{c:.2f}" for c in cov))
                covs.append(cov[-1])
                mtimes.append(mean_t)
        if covs:
            summary[m] = (float(np.mean(covs)), float(np.nanmean(mtimes)), len(covs))
        else:
            ok = False
    print("[demo] ---- mean over objects ----")
    for m, (c, t, n) in summary.items():
        print(f"[demo] {m:7s} objects={n}  final_coverage={c:.3f}  planning_time_per_view={t:.3f} s")
    if "pb" in summary:
        for m, (c, t, _) in summary.items():
            if m != "pb" and summary["pb"][1] > 0:
                print(f"[demo] pb vs {m}: coverage {summary['pb'][0] - c:+.3f}, time ratio {t / summary['pb'][1]:.1f}x")
    print("[demo] RESULT: " + ("PASS" if ok and summary else "FAIL"))
    return 0 if ok and summary else 1


if __name__ == "__main__":
    sys.exit(main())
