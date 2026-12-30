# Deploy and Host PeerTube on Railway

[![Deploy on Railway](https://railway.com/button.svg)](https://railway.com/new/template/peertube?referralCode=sLjDXb&utm_medium=integration&utm_source=button&utm_campaign=peertube)

[PeerTube](https://joinpeertube.org/) is the leading free and open source, decentralized video platform — your own YouTube: upload videos, transcode them to multiple resolutions with HLS, stream live via RTMP, build channels and playlists, and optionally federate with thousands of other PeerTube instances over ActivityPub.

## Screenshots

![PeerTube video browsing across federated platforms](https://raw.githubusercontent.com/two-workspaces/peertube/main/images/01.jpg)

![PeerTube video watch page](https://raw.githubusercontent.com/two-workspaces/peertube/main/images/02.jpg)

## About Hosting PeerTube

This template runs PeerTube as three Railway services: the PeerTube server (Node.js, serving the web client, API, and HLS video from one container), PostgreSQL, and Redis for job queues. Videos, thumbnails, and admin-panel configuration persist on a single volume at `/data`. RTMP live-streaming ingest is exposed through a Railway TCP proxy on port 1935. The admin `root` account is created on first boot from the `PT_INITIAL_ROOT_PASSWORD` variable. Transcoding runs on CPU via the bundled ffmpeg.

## Common Use Cases

- Personal or creator-owned video hosting with no ads and full data ownership
- Community/company video portal with channels, playlists, and user accounts
- Federated instance connected to the wider PeerTube/Fediverse network
- Live streaming to your own audience via OBS

## Dependencies for PeerTube Hosting

- All bundled: PostgreSQL 17 and Redis are provisioned by the template

### Deployment Dependencies

- [PeerTube documentation](https://docs.joinpeertube.org/)
- [Template source on GitHub](https://github.com/two-workspaces/peertube)

### Implementation Details

**Your instance is the `peertube` service's Railway domain.** Log in with username `root` and the `PT_INITIAL_ROOT_PASSWORD` variable's value, then change it in your account settings.

To live stream (after enabling Live in Administration → Configuration → Live streaming):

1. Create a live video in the UI to get your stream key.
2. Add a TCP proxy to the service: Settings → Networking → TCP Proxy → application port `1935`.
3. In OBS set Server to `rtmp://PROXY-HOST:PROXY-PORT/live` and paste the stream key.

Notes and limits:

- **Transcoding is CPU-only** (Railway has no GPU) — expect roughly real-time or slower encodes for HD; reduce enabled resolutions in the admin panel to lighten the load.
- Media lives on the `/data` volume; volume size is plan-dependent on Railway. For larger libraries, PeerTube supports S3-compatible object storage (Railway buckets work) via `PEERTUBE_OBJECT_STORAGE_*` variables.
- Redis is intentionally ephemeral: a restart loses only queued-but-unstarted transcode jobs, which can be re-run from the admin.
- Federation works out of the box on the Railway domain; if you attach a custom domain later, set `PEERTUBE_WEBSERVER_HOSTNAME` accordingly **before** federating — the hostname is your instance's federated identity.
- To send email (user registration, password resets), set the `PEERTUBE_SMTP_*` variables.

### Updating from PeerTube 7.3 to 9.0

Take this update soon: versions before 8.3.2 have critical security holes, and one of them (SQL injection) has been used in attacks since May 2026.

- **Back up the `Postgres` and `peertube` volumes first** (service → Backups). The database is migrated on the first start and PeerTube 7.3 can't be used with it afterwards; going back means restoring both backups.
- The first start usually takes under a minute, longer on an instance that follows many others. If Railway stops it at the healthcheck, set `RAILWAY_HEALTHCHECK_TIMEOUT_SEC` to `1800` on the `peertube` service and redeploy.
- Everyone is signed out once. Afterwards check for users, videos and plugins you don't recognise, and for unknown code in Administration → Settings → Customization. If you use remote runners, regenerate their tokens.
- PeerTube now asks for your password again when you install a plugin, change an administrator or edit custom JavaScript/CSS.
- Downloads are limited to 5 MB/s in total and 2 MB/s per address (on Railway, several visitors can share one address). Change this with `PEERTUBE_DOWNLOAD_MAX_TOTAL_BYTES_PER_SECOND` and `PEERTUBE_DOWNLOAD_MAX_BYTES_PER_IP_PER_SECOND`. Watching videos is not affected.
- **Object storage:** PeerTube 9 also puts thumbnails, avatars, torrents and temporary uploads there. They go to your streaming playlists bucket unless you set another one, and your existing files stay where they are. If you relied on the default `captions`, `user-exports` or `original-video-files` buckets, set `PEERTUBE_OBJECT_STORAGE_CAPTIONS_BUCKET_NAME` (and so on) to those names before updating.

## Why Deploy PeerTube on Railway?

Railway is a singular platform to deploy your infrastructure stack. Railway will host your infrastructure so you don't have to deal with configuration, while allowing you to vertically and horizontally scale it.

By deploying PeerTube on Railway, you are one step closer to supporting a complete full-stack application with minimal burden. Host your servers, databases, AI agents, and more on Railway.
