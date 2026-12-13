#!/bin/sh
set -e

/app/bin/spin eval "Spin.Release.migrate"

exec "$@"
