# 04 · Runbooks: prompts de operação prontos

Prompts para o dia a dia de NOC/SRE. Ajuste grupos e hosts para o seu ambiente.

1, 2, 5, 6 e 7 rodam no perfil de leitura. 3 e 4 precisam do perfil operador.

Em todos:

- Peça a fonte: eventid, host e painel consultado. Sem evidência, não vai para o chamado.
- Delimite grupo, severidade e janela. O MCP do Zabbix não pagina; filtro amplo volta truncado.
- Escrita só com aprovação no cliente.

## 1. Triagem do turno

```text
Liste os problemas ativos no Zabbix com severidade Average ou maior,
nos host groups "Producao/*", não reconhecidos e não suprimidos.
Agrupe por host e por trigger. Para cada grupo, diga:
- há quanto tempo está aberto
- se há manutenção ativa ou programada para o host
- os 3 itens mais prováveis de verificar primeiro
Ordene pelo impacto (severidade, depois número de hosts afetados).
Cite o eventid de cada problema.
```

## 2. Correlação Zabbix + Grafana

```text
Para o problema de eventid <ID> no Zabbix:
1. Identifique host, trigger e horário de início.
2. No Grafana, busque dashboards relacionados ao host ou ao serviço.
3. Consulte no Prometheus as métricas de CPU, memória, latência e taxa de erro
   do serviço, de 30 minutos antes até agora.
4. Consulte no Loki os logs de erro do mesmo serviço na mesma janela.
Monte uma linha do tempo única (Zabbix + métricas + logs) e indique
a causa mais provável e o que ainda falta confirmar.
Não altere nada; apenas leitura.
```

## 3. Reconhecer com contexto (perfil operador)

```text
Para os eventids <ID1>, <ID2>, reconheça os problemas e registre o comentário:
"Em análise por <seu nome>. Hipótese: <hipótese>. Próxima ação: <ação>. Chamado: <número>."
Mostre exatamente o que será enviado antes de aplicar.
```

## 4. Janela de manutenção (perfil operador, maintenance_update)

```text
Na manutenção "<nome>", estenda o fim para hoje às 23:00 (America/Sao_Paulo).
Antes de aplicar, mostre os hostids, groupids e timeperiods atuais e os novos.
Atenção: listas são substituídas, não somadas. Preserve os hosts atuais.
```

## 5. Higiene de triggers (revisão semanal)

```text
Para o host group "<grupo>":
- liste os problemas ativos e os recém-resolvidos (problem_get com recent=true)
  e agrupe por triggerid
- aponte triggers que aparecem repetidas vezes (sinal de flapping)
- sugira ajuste de expressão, histerese ou dependência para cada uma
Não altere nada; gere apenas a recomendação em tabela.
```

## 6. Passagem de turno

```text
Gere um resumo de passagem de turno com:
- problemas Average+ abertos agora, por serviço
- problemas reconhecidos e o último comentário de cada um
- manutenções ativas e as que começam nas próximas 12 horas
- painéis do Grafana com alerta disparado
Formato: tópicos curtos, no máximo 15 linhas, pronto para colar no Teams.
```

## 7. Auditoria de exposição (segurança)

```text
Leia o recurso zabbix://about e informe: versão do Zabbix, identidade do token
e lista de tools expostas. Compare com o perfil esperado (somente leitura:
apenas *_get de hostgroup, templategroup, host, template, trigger, problem,
maintenance). Aponte qualquer tool a mais.
```

PRs com outros runbooks são bem-vindos: prompt, perfil necessário e um exemplo de saída sanitizado.
