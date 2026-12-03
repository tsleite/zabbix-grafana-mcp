# 01 · Zabbix MCP server (Zabbix 8.0)

O `zabbix_mcp_server` é um processo novo no Zabbix 8.0. Recebe requisições MCP e traduz para chamadas na API. É stateless: não guarda sessão nem o token, só repassa o token ao Zabbix a cada chamada.

Suporte oficial só com a mesma versão do Zabbix: MCP server 8.0 com Zabbix 8.0.

## 1. Pré-requisitos

| Item | Detalhe |
|---|---|
| SO | Rocky Linux 9 (ou outro suportado pelo repositório oficial) |
| Zabbix | 8.0, com o repositório oficial configurado (ver [zabbix.com/download](https://www.zabbix.com/download)) |
| Rede | O host do MCP server alcança `https://<zabbix>/api_jsonrpc.php`; os clientes MCP alcançam a porta do MCP server (padrão 8443) |
| Usuário Zabbix | Um usuário por pessoa ou agente, com papel de privilégio mínimo e token de API com validade |

## 2. Usuário, papel e token (privilégio mínimo)

No frontend do Zabbix:

1. **Users → User roles → Create**: crie o papel `mcp-leitura`.
   - User type: *User*.
   - Acesso à API: habilitado. Em **API methods**, use *Allow list* com apenas os métodos de leitura que você vai expor (`hostgroup.get`, `templategroup.get`, `host.get`, `template.get`, `trigger.get`, `problem.get`, `maintenance.get`).
   - Para o perfil operador, acrescente `event.acknowledge` (e `maintenance.update` se o agente puder ajustar janelas de manutenção existentes).
2. **Users → User groups**: crie `mcp-agentes` com permissão Read apenas nos host groups que o agente precisa ver.
3. **Users → Users**: crie `mcp.<nome>` com o papel e o grupo acima.
4. **Users → API tokens → Create API token**: defina data de expiração (sugestão: 30 a 90 dias) e guarde o token num cofre.

Importante: o MCP server não cria permissões. Quem decide o que o agente vê e faz é o Zabbix, pelo token. `AllowTool`/`DenyTool` só escondem tools; não reduzem o que o token pode fazer na API.

## 3. Instalação

```bash
sudo dnf install -y zabbix-mcp-server
rpm -ql zabbix-mcp-server | grep -E 'bin|conf|systemd'
```

Sem pacote? É possível compilar a partir do código-fonte (`make`) e criar o unit do systemd manualmente:

```ini
# /etc/systemd/system/zabbix-mcp-server.service
[Unit]
Description=Zabbix MCP server
After=network-online.target

[Service]
User=zabbix
ExecStart=/usr/local/sbin/zabbix_mcp_server -c /etc/zabbix/zabbix_mcp_server.conf
Restart=on-failure

[Install]
WantedBy=multi-user.target
```

## 4. Configuração

Use um dos perfis deste repositório como ponto de partida:

| Perfil | Arquivo | Para quê |
|---|---|---|
| Leitura | [`config/zabbix_mcp_server.readonly.conf`](../config/zabbix_mcp_server.readonly.conf) | Triagem, investigação, relatórios. Comece por ele. |
| Operador | [`config/zabbix_mcp_server.operator.conf`](../config/zabbix_mcp_server.operator.conf) | Reconhecer/comentar problemas e gerenciar manutenção, sem ações irreversíveis |

Parâmetros para revisar sempre:

| Parâmetro | Valor sugerido | Observação |
|---|---|---|
| `FrontendURL` | `https://zabbix.exemplo.local/api_jsonrpc.php` | **Obrigatório.** Termina em `api_jsonrpc.php` |
| `AllowedIP` | IPs/CIDR dos clientes MCP | **Obrigatório.** Aceita IP, CIDR e nome DNS |
| `ListenIP` | IP interno do host | Padrão `0.0.0.0`; restrinja |
| `ListenPort` | `8443` | Faixa 1024–32767; caminho fixo `/mcp` |
| `TLSAccept` | `cert` | Padrão é `unencrypted`. Com `cert`, informe `TLSCertFile` e `TLSKeyFile` |
| `IgnoreURLCertErrors` | `false` | `true` só em laboratório |
| `MaxResponseSize` | `64K` | Faixa 16K–256K; limita o volume devolvido ao modelo |
| `Timeout` | `10` | Segundos de espera pela API (3–30) |
| `ToolPrefix` | `zbx_` | Evita conflito de nomes com outros MCP servers |
| `LogType` / `LogFile` | `file` / `/var/log/zabbix/zabbix_mcp_server.log` | O padrão do processo é `/tmp` |

Valores aceitam variáveis de ambiente no formato `${NOME}`.

### Regras de tools

`AllowTool`, `DenyTool`, `AllowToolRegexp` e `DenyToolRegexp` formam uma lista única, avaliada em ordem; a primeira regra que casar decide. Tool que não casa com nenhuma regra é permitida. Por isso os dois perfis terminam com um "nega tudo":

```ini
AllowToolRegexp=^(hostgroup|templategroup|host|template|trigger|problem|maintenance)_get$
DenyToolRegexp=.*
```

O arquivo de configuração oficial já vem negando `item_get`, `lld_get`, `interface_get`, `macro_get` e `history_get`, porque chaves de item, macros, interfaces e valores de log podem conter senhas, community strings e endereços internos.

### Valide e suba

```bash
sudo zabbix_mcp_server -c /etc/zabbix/zabbix_mcp_server.conf -T
sudo systemctl daemon-reload
sudo systemctl enable --now zabbix-mcp-server   # confira o nome com: systemctl list-unit-files | grep -i mcp
# Libera a porta só para a rede dos clientes MCP (defesa em camadas com o AllowedIP)
sudo firewall-cmd --permanent --add-rich-rule='rule family="ipv4" source address="10.0.10.0/24" port port="8443" protocol="tcp" accept'
sudo firewall-cmd --reload
```

Com SELinux em `enforcing` e porta diferente de 8443, libere o rótulo de porta conforme o contexto do processo (`ausearch -m avc -ts recent` mostra o que foi negado).

## 5. Teste

```bash
export ZABBIX_API_TOKEN='...'
bash scripts/check-zabbix-mcp.sh https://mcp.exemplo.local:8443/mcp
```

Ou manualmente:

```bash
curl -sS https://mcp.exemplo.local:8443/mcp \
  -H "Authorization: Bearer $ZABBIX_API_TOKEN" \
  -H "Content-Type: application/json" \
  -H "Accept: application/json, text/event-stream" \
  -d '{"jsonrpc":"2.0","id":1,"method":"tools/list"}'
```

| HTTP | Significado |
|---|---|
| 200 | Alcançável, token aceito; a resposta lista as tools expostas |
| 400 | O header `Accept` não tem `application/json` e `text/event-stream` |
| 401 | Header `Authorization` ausente |
| 403 | O IP do cliente não está em `AllowedIP` |

## 6. Conectar o cliente MCP

Qualquer cliente com suporte a Streamable HTTP:

| Configuração | Valor |
|---|---|
| Transporte | Streamable HTTP |
| URL | `https://<host>:<ListenPort>/mcp` |
| Header | `Authorization: Bearer <token da API do Zabbix>` |

Exemplo em [`config/mcp-client.example.json`](../config/mcp-client.example.json).

## 7. Aprovação de mudanças

Se o cliente MCP suporta form elicitation, toda escrita é mostrada ao usuário e só é aplicada após confirmação; a aprovação vale por 5 minutos e só para aquela mudança. Se o cliente não suporta, a mudança é aplicada na hora. Nesse caso, fique no perfil de leitura.

## 8. Limites

- `history_get` aceita janela de no máximo 7 dias, começando há no máximo 7 dias. O `type` precisa bater com o tipo de valor do item; tipo errado devolve vazio, indistinguível de "sem dados".
- Respostas de leitura param no `limit` (padrão 100, máximo 1000) ou no `MaxResponseSize`, o que vier antes. Não há paginação: refine o filtro.
- Não há rate limiting. Um agente em loop gera carga real na API.
- Problemas não podem ser criados nem apagados pelo MCP; só atualizados.
- `maintenance_update` substitui listas (`hostids`, `groupids`, `timeperiods`), não acrescenta.
- `maintenance_delete` é a única operação irreversível. Negue-a.

Referências: [MCP server](https://www.zabbix.com/documentation/8.0/en/manual/concepts/mcp_server) · [Parâmetros](https://www.zabbix.com/documentation/8.0/en/manual/concepts/mcp_server/mcp_server_params) · [Tools e resources](https://www.zabbix.com/documentation/8.0/en/manual/concepts/mcp_server/tools)
