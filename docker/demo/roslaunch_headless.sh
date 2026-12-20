#!/bin/bash
# Shim placed before /opt/ros/noetic/bin in PATH: the benchmark scripts start Gazebo with
# "roslaunch env_startup benchmark_gazebo_env_startup.launch" (gui:=true by default);
# run it headless instead. Every other roslaunch call is passed through unchanged.
if [ "$1" = "env_startup" ] && [ "$2" = "benchmark_gazebo_env_startup.launch" ]; then
  exec /opt/ros/noetic/bin/roslaunch "$@" gui:=false headless:=true
fi
exec /opt/ros/noetic/bin/roslaunch "$@"
