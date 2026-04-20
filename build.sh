#!/bin/bash
apt install xutils-dev
./autogen.sh   --prefix=/usr   --libdir=/usr/lib/aarch64-linux-gnu   --disable-static   --enable-thread-safety-constructor
