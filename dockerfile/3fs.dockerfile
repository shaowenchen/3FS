# syntax=docker/dockerfile:1
#
# Build a 3FS image containing the runtime binaries.
#
# BASE_IMAGE must provide the 3FS build toolchain and dependencies
# (for example the image built from dockerfile/dev.dockerfile).
# dockerfile/dev.dockerfile installs Rust, Clang, FDB, libfuse, etc.
#
# The build context must contain a source tree with initialized submodules,
# since CMake and patches/apply.sh inspect the git metadata.

ARG BASE_IMAGE=3fs-dev:latest

FROM ${BASE_IMAGE} AS build

ARG BUILD_JOBS=8
ARG SHUFFLE_METHOD=g++11
ARG CMAKE_BUILD_TYPE=RelWithDebInfo

ENV CARGO_BUILD_JOBS=${BUILD_JOBS}

WORKDIR /src
COPY . /src

RUN git config --global --add safe.directory /src \
 && ./patches/apply.sh \
 && cargo build --release \
 && cmake -S . -B build \
      -DCMAKE_CXX_COMPILER=clang++-14 \
      -DCMAKE_C_COMPILER=clang-14 \
      -DCMAKE_BUILD_TYPE=${CMAKE_BUILD_TYPE} \
      -DCMAKE_EXPORT_COMPILE_COMMANDS=ON \
      -DSHUFFLE_METHOD=${SHUFFLE_METHOD} \
 && cmake --build build --parallel ${BUILD_JOBS} --target \
      admin_cli \
      hf3fs-admin \
      hf3fs_fuse_main \
      meta_main \
      mgmtd_main \
      migration_main \
      monitor_collector_main \
      simple_example_main \
      storage_main \
 && mkdir -p /out/bin /out/etc \
 && cp build/bin/* /out/bin/ \
 && cp target/release/trash_cleaner /out/bin/ \
 && cp -r configs/. /out/etc/

FROM ${BASE_IMAGE}

RUN ldconfig
COPY --from=build /out /opt/3fs
ENV PATH="/opt/3fs/bin:${PATH}"
WORKDIR /opt/3fs
