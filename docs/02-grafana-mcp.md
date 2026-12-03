# 02 · Grafana MCP (`mcp-grafana`)

O `mcp-grafana` é o MCP server oficial da Grafana Labs ([github.com/grafana/mcp-grafana](https://github.com/grafana/mcp-grafana)). Ele expõe dashboards, datasources, consultas Prometheus e Loki, alertas, incidentes, OnCall, anotações e outras áreas como tools para o agente.

Requer **Grafana 9.0+** para funcionalidade completa (algumas tools pedem versões mais novas).

## 1. Service account com privilégio mínimo

Em **Administration → Users and access → Service accounts**:

1. Crie `mcp-leitura`.
2. Dê a ela **apenas** as permissões das tools que você vai usar. Exemplos de escopo:
   - Consultas: `datasources:query` e `datasources:read`, **limitados aos UIDs** das datasources que fazem sentido (ex.: Prometheus e Loki de produção).
   - Dashboards: `dashboards:read`.
   - Incidentes: `plugins.app:access`; OnCall: `grafana-irm-app.schedules:read`.
3. Gere um token com validade e guarde num cofre.

O papel **Editor** funciona "de primeira", mas é bem mais permissivo e libera escrita (criar incidentes, alterar investigações). Evite em produção.

## 2. Rodando em Docker (Streamable HTTP, somente leitura)

Use [`config/docker-compose.grafana-mcp.yml`](../config/docker-compose.grafana-mcp.yml) e [`config/grafana-mcp.env.example`](../config/grafana-mcp.env.example):

```bash
cp config/grafana-mcp.env.example config/grafana-mcp.env
chmod 600 config/grafana-mcp.env
vi config/grafana-mcp.env
docker compose -f config/docker-compose.grafana-mcp.yml up -d
docker compose -f config/docker-compose.grafana-mcp.yml logs -f
```

Pontos importantes:

| Item | Detalhe |
|---|---|
| Imagem | `grafana/mcp-grafana` (fixe a versão em produção) |
| Transporte | `-t streamable-http`. **Atenção:** a imagem sobe em SSE se você não passar `-t` |
| Endereço / caminho | `--address` (padrão do binário `localhost:8000`; a imagem usa `0.0.0.0:8000`), endpoint `/mcp` (SSE usa `/sse`) |
| Validação de Host | `--allowed-hosts`: por padrão só nomes de loopback passam; acesso por DNS retorna **403** até você listar o nome (ex.: `grafana-mcp.exemplo.local:8443`) |
| Autenticação do cliente | `MCP_GRAFANA_SERVER_TOKEN`: o cliente envia `Authorization: Bearer <token>`. Sem ele, em endereço não-loopback o servidor sobe **aberto** e só registra um erro de segurança no log |
| Autenticação no Grafana | `GRAFANA_SERVICE_ACCOUNT_TOKEN` |
| Somente leitura | `--disable-write` remove todas as tools de escrita |
| TLS do servidor | `--server.tls-cert-file` e `--server.tls-key-file` (apenas streamable-http) |
| TLS até o Grafana | `--tls-cert-file`, `--tls-key-file`, `--tls-ca-file` (evite `--tls-skip-verify`) |
| Organização | `GRAFANA_ORG_ID` como padrão; header `X-Grafana-Org-Id` sobrescreve por requisição |

## 3. Reduzindo a superfície

Além de `--disable-write`, desligue categorias que você não usa com `--disable-<categoria>` (ex.: `--disable-oncall`, `--disable-navigation`). Categorias opcionais como `admin`, `sql` e `cloudwatch` ficam **desligadas por padrão** e só sobem com `--enabled-tools`.

Regra prática: **cada tool habilitada é uma pergunta a mais que o agente pode fazer ao seu ambiente.** Comece pequeno.

## 4. Modo stdio (máquina local)

Para testes na sua estação, sem expor porta:

```bash
docker run --rm -i \
  -e GRAFANA_URL=https://grafana.exemplo.local \
  -e GRAFANA_SERVICE_ACCOUNT_TOKEN="$GRAFANA_SA_TOKEN" \
  grafana/mcp-grafana -t stdio --disable-write
```

## 5. Zabbix dentro do Grafana

Se você usa o plugin de datasource do Zabbix no Grafana, as consultas a essa datasource passam pelo `mcp-grafana` com as permissões da service account. Isso dá ao agente uma segunda via de leitura do Zabbix: aplique o mesmo cuidado de escopo (limite `datasources:query` aos UIDs necessários).

Referência: [README do mcp-grafana](https://github.com/grafana/mcp-grafana#readme)
