#!/bin/sh
# Railway allows one volume per service, so admin-UI config (PEERTUBE_LOCAL_CONFIG)
# lives inside the /data volume instead of a second /config mount.
set -e
mkdir -p /data/config

# Remember once whether this volume comes from PeerTube 7.3 ("7", or "7-s3" when object
# storage was already on) or started on this release ("9"). The steps below need to know.
origin=/data/config/.railway-origin
if [ ! -s "$origin" ]; then
  if [ ! -d /data/streaming-playlists ]; then echo 9 > "$origin"
  elif [ "${PEERTUBE_OBJECT_STORAGE_ENABLED:-}" = true ]; then echo 7-s3 > "$origin"
  else echo 7 > "$origin"; fi
fi

if [ "${PEERTUBE_OBJECT_STORAGE_ENABLED:-}" = true ]; then
  var() { eval "printf %s \"\${PEERTUBE_OBJECT_STORAGE_$1:-}\""; }

  # PeerTube 8.1 changed the default buckets and gave every kind of file a default prefix.
  # Files 7.3 stored under the old defaults must stay reachable, and an empty prefix can only
  # be passed through NODE_CONFIG.
  if [ "$(cat "$origin")" = 7-s3 ] && [ -z "${NODE_CONFIG:-}" ]; then
    : "${PEERTUBE_OBJECT_STORAGE_STREAMING_PLAYLISTS_BUCKET_NAME:=streaming-playlists}"
    : "${PEERTUBE_OBJECT_STORAGE_WEB_VIDEOS_BUCKET_NAME:=web-videos}"
    export PEERTUBE_OBJECT_STORAGE_STREAMING_PLAYLISTS_BUCKET_NAME PEERTUBE_OBJECT_STORAGE_WEB_VIDEOS_BUCKET_NAME
    json=
    for s in streaming_playlists web_videos user_exports original_video_files captions; do
      S=$(echo "$s" | tr a-z A-Z)
      if [ -n "$(var "${S}_BUCKET_NAME")" ] && [ -z "$(var "${S}_PREFIX")" ]; then
        json="$json${json:+,}\"$s\":{\"prefix\":\"\"}"
      fi
    done
    if [ -n "$json" ]; then export NODE_CONFIG="{\"object_storage\":{$json}}"; fi
  fi

  # PeerTube 9 stores every kind of file in object storage and exits when a bucket is missing.
  # Kinds without a bucket of their own share the streaming playlists one, each under its prefix.
  bucket=$(var STREAMING_PLAYLISTS_BUCKET_NAME)
  url=$(var STREAMING_PLAYLISTS_BASE_URL)
  if [ -n "$bucket" ]; then
    for S in WEB_VIDEOS USER_EXPORTS ORIGINAL_VIDEO_FILES CAPTIONS AVATARS THUMBNAILS \
             STORYBOARDS TORRENTS UPLOADS STAGING CACHE REDUNDANCY; do
      [ -z "$(var "${S}_BUCKET_NAME")" ] || continue
      export "PEERTUBE_OBJECT_STORAGE_${S}_BUCKET_NAME=$bucket"
      if [ -n "$url" ] && [ "$S" != STAGING ] && [ -z "$(var "${S}_BASE_URL")" ]; then
        export "PEERTUBE_OBJECT_STORAGE_${S}_BASE_URL=$url"
      fi
    done
  fi
fi

# Coming from 7.3, upstream asks admins to run the 8.0 clean-up script by hand (9.0 runs the
# 8.1 and 8.3 ones itself). Run it once, after the database migration.
cleaned=/data/config/.peertube-8.0-script-done
if [ "$(cat "$origin")" != 9 ] && [ ! -e "$cleaned" ]; then
  (
    n=0
    until curl -fso /dev/null http://127.0.0.1:9000/api/v1/config; do
      n=$((n + 1)); [ "$n" -lt 720 ] || exit 0
      sleep 10
    done
    sleep 60
    echo "Running the PeerTube 8.0 clean-up script"
    if gosu peertube node dist/scripts/migrations/peertube-8.0.js; then touch "$cleaned"; fi
  ) &
fi

exec /usr/local/bin/entrypoint.sh "$@"
