# PB-NBV (RA-L 2025) - Simulation Comparison Platform in Docker (ROS Noetic + Gazebo 11, headless)
#
# Build:
#   docker build -t osrr/dspangpang__pb_nbv:demo .
# Data: the authors' test models (Google Drive, ~1.5 GB zip, see README) unzipped so that
#   <data>/models/{hb_models,lm_models,stanford_models}/{dae,pcd,sdf} exist.
# Run (PB vs. MCMF/SEE/NBV-Net on a few objects, 10 NBV iterations each, headless Gazebo):
#   docker run --rm -v <data>/models:/data/models:ro -v <out>:/out \
#     -e OBJECTS="lm_models/obj_000001 hb_models/obj_000001" -e METHODS="pb mcmf see nbvnet" \
#     osrr/dspangpang__pb_nbv:demo
# Prints a per-method table (coverage after 10 views, mean planning time per view) and
# "[demo] RESULT: PASS|FAIL". Results (point clouds, poses, times) are written to /out.
FROM osrf/ros:noetic-desktop-full

SHELL ["/bin/bash", "-o", "pipefail", "-c"]
ENV DEBIAN_FRONTEND=noninteractive

# snapshots.ros.org (set in the base image) now answers 403: use packages.ros.org with the current key
RUN rm -f /etc/apt/sources.list.d/ros1-snapshots.list \
    && curl -sSL https://raw.githubusercontent.com/ros/rosdistro/master/ros.key -o /usr/share/keyrings/ros-archive-keyring.gpg \
    && echo "deb [signed-by=/usr/share/keyrings/ros-archive-keyring.gpg] http://packages.ros.org/ros/ubuntu focal main" > /etc/apt/sources.list.d/ros1.list

RUN apt-get update && apt-get install -y --no-install-recommends \
      libnlopt-dev libnlopt-cxx-dev ros-noetic-geometric-shapes libjsoncpp-dev libcgal-dev \
      liboctomap-dev ros-noetic-octomap-msgs ros-noetic-octomap-ros \
      psmisc unzip cmake build-essential python3-pip python3-catkin-tools xvfb \
    && rm -rf /var/lib/apt/lists/*

# Bundled third-party libraries (README: lemon, gflags shared, glog)
COPY 3rdparty /opt/3rdparty
RUN cd /opt/3rdparty && for z in lemon-1.3.1 gflags-2.2.2 glog-0.6.0; do unzip -q $z.zip; done \
    && cmake -S lemon-1.3.1 -B lemon-1.3.1/build -DCMAKE_BUILD_TYPE=Release && make -C lemon-1.3.1/build -j"$(nproc)" install \
    && cmake -S gflags-2.2.2 -B gflags-2.2.2/build -DBUILD_SHARED_LIBS=ON -DCMAKE_BUILD_TYPE=Release && make -C gflags-2.2.2/build -j"$(nproc)" install \
    && cmake -S glog-0.6.0 -B glog-0.6.0/build -DCMAKE_BUILD_TYPE=Release -DWITH_GTEST=OFF && make -C glog-0.6.0/build -j"$(nproc)" install \
    && ldconfig && rm -rf /opt/3rdparty

# Python deps (README); CPU torch is enough for the bundled NBV-Net checkpoint
RUN pip3 install --no-cache-dir -U "pip<25" \
    && python3 -m pip install --no-cache-dir --ignore-installed "PyYAML>=5.4" \
    && python3 -m pip install --no-cache-dir networkx==3.1 open3d==0.18.0 trimesh pycollada scipy \
    && python3 -m pip install --no-cache-dir torch==2.4.1 --index-url https://download.pytorch.org/whl/cpu

# The code hard-codes /root/work_place/pb_nbv (configs); keep that path
COPY src /root/work_place/pb_nbv/src
WORKDIR /root/work_place/pb_nbv
# Real-robot packages (Elfin arm, MoveIt, behaviour trees) are not needed for the comparison platform
RUN touch src/hardware/CATKIN_IGNORE src/arm_turntable_nbv_bt/CATKIN_IGNORE \
    && mkdir -p src/pb_core/cache \
    && source /opt/ros/noetic/setup.bash \
    && catkin_make -DCMAKE_BUILD_TYPE=Release -j"$(nproc)" \
    && rm -rf build

COPY docker /root/work_place/pb_nbv/docker
RUN useradd -m -s /bin/bash nbv && chmod 755 /root && chown -R nbv:nbv /root/work_place \
    && mkdir -p /out && chown nbv:nbv /out \
    && install -D -m 755 docker/demo/roslaunch_headless.sh /usr/local/lib/pbnbv-shim/roslaunch

ENV WORK_DIR=/root/work_place/pb_nbv/
USER nbv
CMD ["bash", "docker/demo/run_demo.sh"]
