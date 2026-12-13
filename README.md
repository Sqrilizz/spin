# Spin

[![CI](https://github.com/Sqrilizz/spin/actions/workflows/ci.yml/badge.svg)](https://github.com/Sqrilizz/spin/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-ee5a2b.svg)](LICENSE)

Open-source live prize wheel for streams, events and giveaways. Players join with a nickname,
the host spins once, and every phone, projector and stream sees the same winner at the same time.

![Spin landing page](docs/home.webp)

## What it does

- Hosts sign in with an account. Players can join immediately with a nickname, Kahoot-style,
  without registering. Signing in is optional and keeps win history.
- Multiple events per host. Every wheel has a short join code and a public link.
- Live wheel over Phoenix LiveView and PubSub. The server picks the winner, clients only animate.
- Host controls: close registration, lock renaming, spin duration, kick players, clear the wheel,
  delete the event.
- Winner history is stored per event.
- Public screen view for projectors and a transparent OBS overlay.
- Minecraft-friendly player names: `3-16` characters, letters, numbers and `_`, with a basic
  profanity filter.
- Server-rendered QR code for the join link.
- Mobile layout for both hosts and players.

![Host panel](docs/host.webp)

## Stack

- Elixir 1.17+ and Erlang/OTP 27+
- Phoenix 1.8 with LiveView
- PostgreSQL through Ecto
- Tailwind CSS with custom components
- A canvas wheel driven by a small LiveView hook
- No Node.js build step, no JavaScript framework

## Quick start

You need Elixir, Erlang and PostgreSQL installed. Then:

```bash
mix setup
mix phx.server
```

Open <http://localhost:4000>. Create an account, create an event, share the code, and open the
host panel. Players only need the link and a nickname; they can join from an incognito window
without registering.

The default development database configuration expects a local PostgreSQL role:

```sql
CREATE ROLE spin LOGIN PASSWORD 'spin' CREATEDB;
```

Override it with `POSTGRES_USER`, `POSTGRES_PASSWORD`, `POSTGRES_HOST`, `POSTGRES_PORT` and
`POSTGRES_DB` if needed.

`mix setup` installs dependencies, creates and migrates the database, and builds assets.

## How an event works

1. A signed-in user creates an event. The app generates a six-character code such as `DCT9H4`.
2. Players open `/w/DCT9H4`, enter a display name and take a slot. No account is required; an
   account is optional and keeps their history.
3. The host opens `/events/:id`, shares the link or QR code, and starts the spin.
4. The server chooses a winner and broadcasts the same spin payload to every connected page.
5. The winner appears in an overlay on every participant page, the host panel and the screen.

![Guest join](docs/join.webp)

One browser session gets one guest slot per event, and one account gets one slot per event. Names
are unique per event, case-insensitively. Hosts cannot join their own wheel.

### Stream screen

- `/w/:code/screen` is a clean projector view with the wheel, player count, join link and QR code.
- `/w/:code/screen?overlay=1` has a transparent background and no chrome. Add it as a Browser
  Source in OBS, for example at 1920×1080.

The screen updates live, including joins, spins and winner announcements.

![Screen view](docs/screen.webp)

## Configuration

| Variable | Purpose |
| --- | --- |
| `DATABASE_URL` | Production PostgreSQL URL |
| `SECRET_KEY_BASE` | Phoenix cookie signing secret |
| `PHX_HOST` | Public host name for generated URLs |
| `PORT` | HTTP port, defaults to `4000` |
| `POSTGRES_*` | Development/test database settings |
| `MAIL_FROM`, `MAIL_FROM_NAME` | Sender for account emails |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USERNAME`, `SMTP_PASSWORD` | SMTP delivery in production |

Hosts register with a username and password; an email address is optional. Accounts are confirmed
on registration, so hosts can start immediately. Guest players need no account at all. Email is
only used for magic-link sign-in and account recovery when one is set; adding an email needs SMTP.
In development, emails can be viewed at `/dev/mailbox`.

### Production

```bash
export DATABASE_URL="ecto://user:pass@host/spin_prod"
export SECRET_KEY_BASE="$(mix phx.gen.secret)"
export PHX_HOST="spin.example.com"
export PORT=4000
export PHX_SERVER=true
# Optional: force TLS when the database URL has no sslmode parameter
export DATABASE_SSL=true

MIX_ENV=prod mix deps.get --only prod
MIX_ENV=prod mix assets.deploy
MIX_ENV=prod mix compile
MIX_ENV=prod mix release

_build/prod/rel/spin/bin/spin eval "Spin.Release.migrate"
_build/prod/rel/spin/bin/spin start
```

The endpoint binds to all interfaces in production. Terminate TLS at a reverse proxy or use a
platform that provides it. Phoenix is configured to rewrite URLs from `X-Forwarded-Proto`.

### Docker

```bash
docker compose up --build
```

Docker Compose starts PostgreSQL and the app on <http://localhost:4000>. Change
`SECRET_KEY_BASE` before exposing it anywhere.

### Free hosting: Render + Neon

This repository ships a `render.yaml` blueprint, so the app can run on free tiers without a
server or a credit card:

1. Create a free Postgres project at [neon.com](https://neon.com) in the Frankfurt region and
   copy its connection string. Keep the `sslmode=require` parameter; the app enables TLS from it.
2. At [render.com](https://render.com), choose **New → Blueprint**, connect the GitHub repository
   and apply it. Render reads `render.yaml` and builds the `Dockerfile`.
3. When Render asks for `DATABASE_URL`, paste the Neon connection string. `SECRET_KEY_BASE` is
   generated automatically, and `PHX_HOST` is taken from `RENDER_EXTERNAL_HOSTNAME`.
4. Open the generated `https://spin-xxxx.onrender.com` URL.

Free Render web services sleep after 15 minutes without traffic and take about a minute to wake
up, so the first request after a pause is slow. The monthly allowance is 750 instance hours; a
small uptime pinger every 10 minutes keeps one service warm around the clock and still fits.
Render's own free Postgres expires after 30 days, which is why the database lives on Neon.

On Fly.io, a VPS or any Docker host, use `docker-compose.prod.yml` with Caddy for automatic
HTTPS. Copy `.env.production.example` to `.env`, set `DOMAIN` and the secrets, then run:

```bash
docker compose -f docker-compose.prod.yml up -d --build
```

### Fly.io

The repository includes a `fly.toml`. Change its `app` and `PHX_HOST` to your own name, then:

```bash
fly apps create spin-prize-wheel
fly secrets set \
  SECRET_KEY_BASE="$(mix phx.gen.secret)" \
  DATABASE_URL="postgresql://...neon.tech/neondb?sslmode=require"
fly deploy --ha=false
```

Use the direct, unpooled Neon connection string for Ecto. PgBouncer's transaction pooling can
conflict with Postgres prepared statements. The machine scales to zero when idle, so the app
wakes on the first request.

## Development

```bash
mix test
mix format --check-formatted
mix compile --warnings-as-errors
mix precommit
```

The test suite covers accounts, event rules, the per-event spin server, LiveView access control,
joining, winning, the screen view and the OBS overlay flag.

## Architecture

- `Spin.Accounts` handles users, sessions and account settings.
- `Spin.Events` owns events, participants and winner history. Signed-in players are keyed by
  account; guests are keyed by a hashed session identifier, one slot per browser.
- `Spin.Rooms.Room` is a supervised GenServer per active event. It validates the host, snapshots
  participants, chooses the winner, schedules the end of the spin and persists the result.
- `Spin.Rooms` starts rooms lazily through a `DynamicSupervisor` and a `Registry`.
- `SpinWeb.EventHostLive`, `EventJoinLive` and `EventScreenLive` subscribe to the event topic and
  render the wheel, controls and winner overlay.
- `assets/js/hooks/wheel.js` draws the canvas and animates to the winner angle implied by the
  server payload. `confetti.js` and `copy.js` are small helpers.

Spins are intentionally in-memory: a room process snapshots the wheel at the moment of the spin,
so joins and edits during a spin cannot change the current result. Winners are written to
PostgreSQL when the spin finishes.

## License

MIT. See [LICENSE](LICENSE).
