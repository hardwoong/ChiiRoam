#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p .build/local
swiftc Sources/ChiiRoam/{Meadow,TokenTracker}.swift Tests/ChiiRoamTests/MeadowTests.swift -o .build/local/checks
.build/local/checks
