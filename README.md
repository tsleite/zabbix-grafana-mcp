# zabbix-grafana-mcp

Configurações e notas de laboratório para expor o Zabbix 8.0 e o Grafana a agentes (LLM) usando os MCP servers oficiais dos dois projetos, com o mínimo de permissão possível.

English: configs and lab notes for exposing Zabbix 8.0 and Grafana to LLM agents through their official MCP servers, least privilege first. Docs are in Portuguese; configs and the script are self-explanatory.

## Contexto

O Zabbix 8.0 trouxe o `zabbix_mcp_server` e a Grafana Labs mantém o `mcp-grafana`. Os dois funcionam bem, mas os padrões são permissivos para produção: o MCP do Zabbix escuta em `0.0.0.0` sem TLS, qualquer tool que não casa com uma regra é liberada, e o do Grafana sobe aberto se você esquecer o token de chamador.

Montei este repositório para ter um ponto de partida seguro antes de ligar os dois em qualquer ambiente que importe.

## Conteúdo

```
config/
  zabbix_mcp_server.readonly.conf   perfil só leitura (ponto de partida)
  zabbix_mcp_server.operator.conf   leitura + ack/comentário/severidade, sem ações irreversíveis
  docker-compose.grafana-mcp.yml    mcp-grafana em streamable-http, TLS e --disable-write
  grafana-mcp.env.example
  mcp-client.example.json
docs/
  01-zabbix-mcp-server.md           instalação no Rocky 9, papel/token, parâmetros, teste
  02-grafana-mcp.md                 service account, Docker, flags que importam
  03-seguranca.md                   ameaças e checklist
  04-runbooks.md                    prompts de triagem e operação
scripts/
  check-zabbix-mcp.sh               testa conexão/token/AllowedIP e lista as tools expostas
```

## Arquitetura

```mermaid
flowchart LR
    A[Cliente MCP] -- "HTTPS + token Zabbix" --> Z[zabbix_mcp_server :8443/mcp]
    A -- "HTTPS + MCP_GRAFANA_SERVER_TOKEN" --> G[mcp-grafana :8443/mcp]
    Z -- "api_jsonrpc.php" --> ZF[Zabbix API]
    G -- "service account" --> GF[Grafana]
    GF --> P[(Prometheus / Loki / Zabbix datasource)]
```

Três decisões guiam o resto:

- O agente só enxerga os MCP servers. Frontend do Zabbix e API do Grafana ficam fora do alcance dele; se ele puder chamar a API direto, as regras do MCP não valem nada.
- Um token por pessoa ou agente. No Zabbix a permissão e o audit log são do dono do token, não do MCP.
- Leitura por padrão. Escrita só no perfil operador e só com aprovação no cliente.

## Uso rápido

```bash
# Zabbix MCP server (Rocky 9 com o repo oficial do Zabbix 8.0)
sudo dnf install -y zabbix-mcp-server
sudo cp config/zabbix_mcp_server.readonly.conf /etc/zabbix/zabbix_mcp_server.conf
sudo vi /etc/zabbix/zabbix_mcp_server.conf      # FrontendURL, AllowedIP, ListenIP, TLS
sudo zabbix_mcp_server -c /etc/zabbix/zabbix_mcp_server.conf -T
sudo systemctl enable --now zabbix-mcp-server

export ZABBIX_API_TOKEN='...'
bash scripts/check-zabbix-mcp.sh https://mcp.exemplo.local:8443/mcp --expect-readonly

# Grafana MCP
cp config/grafana-mcp.env.example config/grafana-mcp.env && chmod 600 config/grafana-mcp.env
docker compose -f config/docker-compose.grafana-mcp.yml up -d
```

O `--expect-readonly` faz o script sair com código 3 se aparecer qualquer tool de escrita. Dá para usar em pipeline depois de mudar a config.

## O que cada um expõe

Zabbix 8.0: leitura de host groups, templates, hosts, triggers, problemas e manutenções; ack, comentário, severidade, supressão e fechamento de problemas; CRUD de manutenção. `item_get`, `lld_get`, `interface_get`, `macro_get` e `history_get` já vêm negados no arquivo oficial porque podem carregar credencial.

Grafana: dashboards, datasources, Prometheus, Loki, alertas, incidentes, OnCall, anotações. `--disable-write` tira todas as tools de escrita.

## Status

As configs seguem a documentação oficial do Zabbix 8.0 e do mcp-grafana. O script foi testado contra um endpoint MCP simulado (JSON e SSE). Se algo não bater no seu ambiente, abra uma issue com a versão e o erro.

## Licença

MIT

---

Tiago Silva Leite · [LinkedIn](https://www.linkedin.com/in/tsleite35) · [Medium](https://medium.com/@tsleite35)
