#!/bin/bash
# Checks the engine key gate in bootstrap/bootstrap: bash tests/bootstrap_key_test.sh
set -u
cd "$(dirname "$0")/.."
BOOTSTRAP_TEST=1 . bootstrap/bootstrap
fail=0
expect() { # expect <wanted> <description> <event json> [ENGINE_API_KEY]
  got=$(ENGINE_API_KEY="${4-}" engine_key_status "$3")
  if [ "$got" = "$1" ]; then echo "ok   - $2"; else echo "FAIL - $2 (got $got, wanted $1)"; fail=1; fi
}
ev() { printf '{"version":"2.0","rawPath":"/astronomy","headers":{"content-type":"application/json"%s,"host":"x"},"body":%s,"isBase64Encoded":false}' "$1" "${2:-\"{}\"}"; }

expect ok             "right key"                  "$(ev ',"x-api-key":"k1"')"                 k1
expect denied         "no key"                     "$(ev '')"                                  k1
expect denied         "wrong key"                  "$(ev ',"x-api-key":"k2"')"                 k1
expect denied         "longer key"                 "$(ev ',"x-api-key":"k1k1"')"               k1
expect denied         "empty key"                  "$(ev ',"x-api-key":""')"                   k1
expect denied         "key smuggled in the body"   "$(ev '' '"{\"headers\":{\"x-api-key\":\"k1\"}}"')" k1
expect not-configured "Lambda without ENGINE_API_KEY" "$(ev ',"x-api-key":"k1"')"              ""
expect ok             "pretty-printed event"       "$(printf '{\n "headers": {\n  "x-api-key": "k1"\n }\n}')" k1

# The rejection replies must be valid JSON whose body is valid JSON too.
for r in $(grep -o "REJECTION='[^']*'" bootstrap/bootstrap | sed "s/^REJECTION='//; s/'\$//" | tr ' ' '~'); do
  r=${r//\~/ }
  if node -e 'const o=JSON.parse(process.argv[1]); const b=JSON.parse(o.body); if(!(o.statusCode>=400 && b.ok===false)) process.exit(1)' "$r"; then echo "ok   - reply $(node -p 'JSON.parse(process.argv[1]).statusCode' "$r") is valid JSON"; else echo "FAIL - reply not valid: $r"; fail=1; fi
done
exit $fail
