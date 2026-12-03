#!/usr/bin/env bash
# check-zabbix-mcp.sh - valida um Zabbix MCP server (Zabbix 8.0)
#
# Uso:
#   export ZABBIX_API_TOKEN='...'
#   bash scripts/check-zabbix-mcp.sh https://mcp.exemplo.local:8443/mcp [--expect-readonly]
#
# Variáveis opcionais:
#   CURL_CA_BUNDLE=/caminho/ca.pem   CA para validar o certificado do MCP server
#
# Saída: 0 = ok; 1 = falha de conectividade/autorização; 2 = uso incorreto;
#        3 = perfil readonly esperado, mas há tools de escrita expostas.

set -euo pipefail

URL="${1:-}"
EXPECT_RO="${2:-}"

if [[ -z "$URL" || -z "${ZABBIX_API_TOKEN:-}" ]]; then
  echo "uso: ZABBIX_API_TOKEN=... $0 https://<host>:<porta>/mcp [--expect-readonly]" >&2
  exit 2
fi
command -v curl >/dev/null || { echo "curl não encontrado" >&2; exit 2; }
command -v python3 >/dev/null || { echo "python3 não encontrado" >&2; exit 2; }

TMP="$(mktemp)"
HDR="$(mktemp)"
trap 'rm -f "$TMP" "$HDR"' EXIT

# O token vai por arquivo de header para não aparecer na lista de processos.
chmod 600 "$HDR"
printf 'Authorization: Bearer %s\n' "$ZABBIX_API_TOKEN" > "$HDR"

CODE="$(curl -sS -o "$TMP" -w '%{http_code}' --max-time 15 "$URL" \
  -H @"$HDR" \
  -H 'Content-Type: application/json' \
  -H 'Accept: application/json, text/event-stream' \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/list"}' || true)"

case "$CODE" in
  200) echo "[ok]   HTTP 200 - MCP server alcançável e token aceito" ;;
  400) echo "[erro] HTTP 400 - header Accept sem application/json e text/event-stream"; exit 1 ;;
  401) echo "[erro] HTTP 401 - header Authorization ausente"; exit 1 ;;
  403) echo "[erro] HTTP 403 - IP deste cliente não está em AllowedIP"; exit 1 ;;
  000) echo "[erro] sem resposta - rede, firewall, ListenIP ou TLS (confira CURL_CA_BUNDLE)"; exit 1 ;;
  *)   echo "[erro] HTTP $CODE"; head -c 500 "$TMP"; echo; exit 1 ;;
esac

# A resposta pode vir como JSON puro ou como stream SSE ("data: {...}").
python3 - "$TMP" "$EXPECT_RO" <<'PY'
import json, re, sys

raw = open(sys.argv[1], encoding="utf-8", errors="replace").read()
expect_ro = sys.argv[2] == "--expect-readonly"

payload = None
for chunk in [raw] + re.findall(r"^data:\s*(.+)$", raw, flags=re.M):
    try:
        payload = json.loads(chunk)
        break
    except ValueError:
        continue

if not payload or "result" not in payload:
    print("[erro] resposta inesperada:", raw[:300])
    sys.exit(1)

tools = sorted(t["name"] for t in payload["result"].get("tools", []))
print(f"[info] {len(tools)} tools expostas:")
for name in tools:
    print("       -", name)

write = [t for t in tools if not t.endswith("_get")]
sensitive = [t for t in tools if re.search(r"(^|_)(item|lld|interface|macro|history)_get$", t)]

if sensitive:
    print("[alerta] tools que podem expor dados sensíveis:", ", ".join(sensitive))
if write:
    print("[info] tools de escrita:", ", ".join(write))
    if expect_ro:
        print("[erro] perfil somente leitura esperado, mas há tools de escrita")
        sys.exit(3)
elif expect_ro:
    print("[ok]   perfil somente leitura confirmado")
PY
