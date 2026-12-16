#!/command/with-contenv bash
# shellcheck shell=bash

# The API answers through nginx only when nginx, skystats and the database are all up
if ! curl --silent --fail --max-time 10 --output /dev/null http://127.0.0.1/api/stats/seen/totals; then
    echo "UNHEALTHY: the skystats API did not answer"
    exit 1
fi

echo "HEALTHY"
exit 0
