# 04 · Runbooks: prompts de operação prontos

Prompts testáveis para o dia a dia do NOC e do time de SRE. Copie, ajuste os nomes de grupos e hosts e use em qualquer cliente MCP conectado aos dois servidores deste guia.

Os prompts 1, 2, 5, 6 e 7 funcionam com o perfil **somente leitura**. Os prompts 3 e 4 exigem o perfil **operador**.

Boas práticas para todos:

- **Peça a fonte.** Exija que a resposta cite o ID do evento, o host e o painel consultado. Resposta sem evidência não vai para o chamado.
- **Delimite.** Sempre informe grupo, severidade mínima e janela de tempo. O MCP do Zabbix não pagina: filtro amplo = resposta truncada.
- **Escrita só com aprovação.** Nos prompts que alteram algo, a ação deve aparecer para você confirmar.

---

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

---

Tem um runbook que funciona no seu ambiente? Abra um PR com o prompt, o perfil necessário (leitura/operador) e um exemplo de saída sanitizado.
