# zabbix-grafana-mcp

**Agentes de IA na operação de Zabbix 8.0 e Grafana, com os MCP servers oficiais e segurança desde o primeiro dia.**

> **EN —** A hands-on guide to connecting AI agents to Zabbix 8.0 and Grafana through their official MCP servers: least-privilege tokens, read-only profiles, TLS, IP allowlists, and ready-to-use operational runbooks (triage, correlation, maintenance windows). Docs in Brazilian Portuguese; configs and scripts are language-neutral.

---

## Por que isso importa

O Zabbix 8.0 passou a trazer um **MCP server oficial** (`zabbix_mcp_server`), e a Grafana Labs mantém o **`mcp-grafana`**. Com os dois, um agente de IA consegue consultar problemas, hosts, triggers, histórico, dashboards, Prometheus e Loki, e também **agir**: reconhecer problemas, mudar severidade, abrir janela de manutenção.

Isso reduz o tempo de triagem. Também abre uma porta nova para o seu ambiente. Este guia mostra como ligar os dois **sem entregar a chave da casa**.

## O que tem aqui

| Caminho | Conteúdo |
|---|---|
| [`docs/01-zabbix-mcp-server.md`](docs/01-zabbix-mcp-server.md) | Instalação no Rocky Linux 9, configuração, TLS, systemd e teste |
| [`docs/02-grafana-mcp.md`](docs/02-grafana-mcp.md) | Service account com privilégio mínimo, Docker, modo somente leitura |
| [`docs/03-seguranca.md`](docs/03-seguranca.md) | Modelo de ameaça e checklist de hardening |
| [`docs/04-runbooks.md`](docs/04-runbooks.md) | Prompts de operação prontos: triagem, correlação, manutenção, revisão de triggers |
| [`config/`](config/) | Perfis `zabbix_mcp_server.readonly.conf` e `.operator.conf`, `docker-compose` do Grafana MCP, exemplo de cliente MCP |
| [`scripts/check-zabbix-mcp.sh`](scripts/check-zabbix-mcp.sh) | Valida conectividade, token, AllowedIP e lista as tools expostas |

## Arquitetura

```mermaid
flowchart LR
    A[Cliente MCP<br/>agente de IA] -- "HTTPS + Bearer (token Zabbix)" --> Z[zabbix_mcp_server<br/>:8443/mcp]
    A -- "HTTPS + Bearer (MCP_GRAFANA_SERVER_TOKEN)" --> G[mcp-grafana<br/>:8000/mcp]
    Z -- "JSON-RPC<br/>api_jsonrpc.php" --> ZF[Zabbix frontend / API]
    G -- "HTTP API<br/>service account" --> GF[Grafana]
    GF --> P[(Prometheus / Loki / Zabbix datasource)]
```

Pontos-chave do desenho:

- **O agente fala só com os MCP servers.** O frontend do Zabbix e a API do Grafana não devem ser alcançáveis pelo agente, senão ele contorna os controles do MCP.
- **Cada pessoa usa o próprio token.** No Zabbix, as permissões e o audit log são do dono do token.
- **Escrita é exceção.** O perfil padrão deste guia é somente leitura. O perfil "operador" libera apenas ações reversíveis.

## Início rápido (15 minutos)

```bash
# 1. Zabbix MCP server (Rocky Linux 9, repositório oficial do Zabbix 8.0 já configurado)
sudo dnf install -y zabbix-mcp-server
sudo cp config/zabbix_mcp_server.readonly.conf /etc/zabbix/zabbix_mcp_server.conf
sudo vi /etc/zabbix/zabbix_mcp_server.conf        # FrontendURL, AllowedIP, TLS
sudo zabbix_mcp_server -c /etc/zabbix/zabbix_mcp_server.conf -T   # valida a config
sudo systemctl enable --now zabbix-mcp-server

# 2. Teste ponta a ponta
export ZABBIX_API_TOKEN='...'   # token de um usuário com papel somente leitura
bash scripts/check-zabbix-mcp.sh https://mcp.exemplo.local:8443/mcp

# 3. Grafana MCP (somente leitura, Streamable HTTP)
cp config/grafana-mcp.env.example config/grafana-mcp.env   # preencha os tokens
docker compose -f config/docker-compose.grafana-mcp.yml up -d
```

Depois, aponte seu cliente MCP para os dois endpoints usando [`config/mcp-client.example.json`](config/mcp-client.example.json).

## O que o agente consegue fazer

**Zabbix (MCP oficial, 8.0)**
- Ler: host groups, template groups, hosts, templates, triggers, problemas, manutenções. Itens, LLD, interfaces, macros e histórico vêm **negados por padrão** porque podem expor credenciais.
- Escrever: reconhecer, comentar, mudar severidade, suprimir ou fechar problemas; criar, alterar e remover manutenções.

**Grafana (`mcp-grafana`)**
- Dashboards (busca, resumo), datasources, consultas Prometheus e Loki, alertas, incidentes, OnCall, anotações e mais.
- `--disable-write` remove todas as tools de escrita.

## Licença

[MIT](LICENSE). Use, adapte e contribua.

## Contribua

Encontrou um caso de uso de operação que vale virar runbook? Abra uma issue ou um PR.

---

Mantido por **Tiago Silva Leite** · [LinkedIn](https://www.linkedin.com/in/tsleite35) · [Medium](https://medium.com/@tsleite35) · [GitHub](https://github.com/tsleite)
