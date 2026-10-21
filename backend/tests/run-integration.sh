#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
# Creates only an ephemeral, randomly named PostgreSQL container and volume.
# No credential is printed, committed or placed in command-line arguments.
container="manga-identity-test-$(python3 -c 'import uuid; print(uuid.uuid4().hex[:12])')"
export POSTGRES_PASSWORD
POSTGRES_PASSWORD="$(python3 -c 'import secrets; print(secrets.token_urlsafe(32))')"
log_file="$(mktemp)"
mailpit_container="${container}-mailpit"
api_pid=
cleanup() {
  if [ -n "$api_pid" ]; then
    kill "$api_pid" 2>/dev/null || true
    wait "$api_pid" 2>/dev/null || true
  fi
  docker rm -fv "$mailpit_container" >/dev/null 2>&1 || true
  docker rm -fv "$container" >/dev/null 2>&1 || true
  rm -f "$log_file"
}
trap cleanup EXIT
pg_image="${MANGA_TEST_POSTGRES_IMAGE:-postgres@sha256:ca0bd484cb98bf4b24eb1010e73fb3fcbd6714d240fbc1a10eea5b7dbecb641d}"
docker run --detach --name "$container" --memory=256m --cpus=1 \
  -e POSTGRES_PASSWORD -e POSTGRES_DB=manga_identity_test \
  -p 127.0.0.1::5432 "$pg_image" > /dev/null
for attempt in {1..60}; do
  if docker exec "$container" pg_isready -U postgres -d manga_identity_test >/dev/null 2>&1; then break; fi
  if [ "$attempt" = 60 ]; then echo 'PostgreSQL test startup failed.' >&2; exit 1; fi
  sleep 0.5
done
pg_port="$(docker port "$container" 5432/tcp | head -n 1 | cut -d : -f 2)"
export ConnectionStrings__Database="Host=127.0.0.1;Port=$pg_port;Database=manga_identity_test;Username=postgres;Password=$POSTGRES_PASSWORD;SSL Mode=Disable"
export Identity__GoogleClientIds__0=synthetic.apps.googleusercontent.com
# Override inherited delivery choices; integration tests must never use real mail.
export Identity__EmailEnabled=false
export Identity__EmailDelivery=Disabled
export Identity__AllowUnverifiedEmail=true
unset Identity__EmailTransport__SmtpUsername Identity__EmailTransport__SmtpPassword Identity__EmailTransport__ApiKey
export DOTNET_ENVIRONMENT=Development
export ASPNETCORE_ENVIRONMENT=Development
# Mailpit is bound only to loopback, with no relay or real credentials.
mailpit_image="${MANGA_TEST_MAILPIT_IMAGE:-axllent/mailpit@sha256:6abc8e633df15eaf785cfcf38bae48e66f64beecdc03121e249d0f9ec15f0707}"
docker run --detach --name "$mailpit_container" --memory=128m --cpus=1 \
  -e MP_MAX_MESSAGES=200 -p 127.0.0.1::1025 -p 127.0.0.1::8025 "$mailpit_image" > /dev/null
export MANGA_TEST_SMTP_PORT MANGA_TEST_MAILPIT_URL
MANGA_TEST_SMTP_PORT="$(docker port "$mailpit_container" 1025/tcp | head -n 1 | cut -d : -f 2)"
MANGA_TEST_MAILPIT_URL="http://127.0.0.1:$(docker port "$mailpit_container" 8025/tcp | head -n 1 | cut -d : -f 2)"
for attempt in {1..60}; do
  if curl --fail --silent "$MANGA_TEST_MAILPIT_URL/readyz" >/dev/null; then break; fi
  if [ "$attempt" = 60 ]; then echo 'Mailpit test startup failed.' >&2; exit 1; fi
  sleep 0.5
done
# Restore explicitly before this script; no network or real Google account in tests.
if ! dotnet test backend/tests/Api.Tests/Api.Tests.csproj --no-restore --nologo > "$log_file" 2>&1; then
  # Redact generated secrets if a framework diagnostic ever includes them.
  python3 - "$log_file" <<'PY'
import os, sys
print(open(sys.argv[1]).read().replace(os.environ['POSTGRES_PASSWORD'], '[redacted]'))
PY
  exit 1
fi
python3 - "$log_file" <<'PY'
import os, sys
print(open(sys.argv[1]).read().replace(os.environ['POSTGRES_PASSWORD'], '[redacted]'))
PY

# Exercise the documented migration command, then start an actual Kestrel process.
dotnet backend/src/Api/bin/Debug/net9.0/Api.dll --migrate > "$log_file" 2>&1
dotnet backend/src/Api/bin/Debug/net9.0/Api.dll --contentRoot "$PWD/backend/src/Api" --urls http://127.0.0.1:0 > "$log_file" 2>&1 &
api_pid=$!
python3 - "$log_file" <<'PYSMOKE'
import json, re, sys, time, urllib.request, urllib.error
path = sys.argv[1]
for _ in range(100):
    text = open(path).read()
    match = re.search(r'Now listening on: (http://127\.0\.0\.1:\d+)', text)
    if match:
        base = match.group(1)
        with urllib.request.urlopen(base + '/health/ready', timeout=5) as response:
            assert json.load(response)['status'] == 'ready'
        try:
            urllib.request.urlopen(base + '/v1/me', timeout=5)
            raise AssertionError('Private endpoint accepted anonymous request')
        except urllib.error.HTTPError as error:
            assert error.code == 401
        print('Kestrel smoke: CLI migration, database readiness and protected endpoint passed.')
        break
    time.sleep(0.1)
else:
    raise RuntimeError('Kestrel did not report a listening address')
PYSMOKE

if [ "${MANGA_TEST_FLUTTER:-0}" = 1 ]; then
  live_url="$(python3 - "$log_file" <<'PYURL'
import re,sys
print(re.search(r'Now listening on: (http://127\.0\.0\.1:\d+)',open(sys.argv[1]).read()).group(1))
PYURL
)"
  (cd apps/client && MANGA_SYNC_URL="$live_url" flutter test --no-pub test_live/sync_test.dart)
fi

# Separate opt-in local mailbox host. The CLI reads encrypted messages as the same
# local operator; no HTTP inbox, SMTP server or third-party account is involved.
if [ "${MANGA_TEST_FLUTTER:-0}" = 1 ]; then
  kill "$api_pid"
  wait "$api_pid" 2>/dev/null || true
  api_pid=
  export Identity__EmailEnabled=true
  export Identity__EmailDelivery=LocalMailbox
  export Identity__AllowUnverifiedEmail=false
  export MANGA_EMAIL_API_DLL="$PWD/backend/src/Api/bin/Debug/net9.0/Api.dll"
  export MANGA_EMAIL_CONTENT_ROOT="$PWD/backend/src/Api"
  dotnet "$MANGA_EMAIL_API_DLL" --contentRoot "$MANGA_EMAIL_CONTENT_ROOT" --urls http://127.0.0.1:0 > "$log_file" 2>&1 &
  api_pid=$!
  live_url="$(python3 - "$log_file" <<'PYMAIL'
import re,sys,time
for _ in range(100):
    match=re.search(r'Now listening on: (http://127\.0\.0\.1:\d+)',open(sys.argv[1]).read())
    if match:
        print(match.group(1))
        break
    time.sleep(.1)
else:
    raise RuntimeError('Local mailbox host did not start')
PYMAIL
)"
  (cd apps/client && MANGA_SYNC_URL="$live_url" flutter test --no-pub test_live/email_test.dart)
fi

# Exercise the real background dispatcher on a fresh Kestrel host with Mailpit.
kill "$api_pid"
wait "$api_pid" 2>/dev/null || true
api_pid=
export Identity__EmailEnabled=true
export Identity__EmailDelivery=Smtp
export Identity__AllowUnverifiedEmail=false
export Identity__EmailTransport__From=noreply@test.test
export Identity__EmailTransport__SmtpHost=127.0.0.1
export Identity__EmailTransport__SmtpPort="$MANGA_TEST_SMTP_PORT"
export Identity__EmailTransport__SmtpSecurity=None
# Test hosts do not need credentials; do not inherit an operator's real mail secrets.
unset Identity__EmailTransport__SmtpUsername Identity__EmailTransport__SmtpPassword Identity__EmailTransport__ApiKey
dotnet backend/src/Api/bin/Debug/net9.0/Api.dll --contentRoot "$PWD/backend/src/Api" --urls http://127.0.0.1:0 > "$log_file" 2>&1 &
api_pid=$!
live_url="$(python3 - "$log_file" <<'PYSMTP'
import re,sys,time
for _ in range(100):
    match=re.search(r'Now listening on: (http://127\.0\.0\.1:\d+)',open(sys.argv[1]).read())
    if match:
        print(match.group(1));break
    time.sleep(.1)
else:
    raise RuntimeError('SMTP host did not start')
PYSMTP
)"
python3 backend/tests/mailpit-smoke.py "$live_url" "$MANGA_TEST_MAILPIT_URL" "$api_pid"
