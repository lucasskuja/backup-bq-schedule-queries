# Backup de Scheduled Queries pausadas (BigQuery)

Este projeto contém um **script Bash** que faz backup de **consultas agendadas pausadas** (`disabled=true`) do **BigQuery Data Transfer Service (BDTS)**.

Para cada consulta pausada encontrada, o script salva:

- Um **log** em `./logs/log-<data_execucao>.txt` com a relação de consultas exportadas e, se selecionado, deletadas
- A **SQL** em: `<PROJECT_ID>/<NOME_DA_CONSULTA>__<CONFIG_ID>/query.sql`
- Os **metadados**:
  - `metadado-ls.json` → snapshot da listagem (`bq ls`)
  - `metadado-show.json` → detalhes completos (`bq show`)

> **Por que três arquivos?**
> - `query.sql`: facilita reuso da query sem abrir JSON.
> - `metadado-ls.json`: visão rápida (leve) da configuração retornada pelo `bq ls`.
> - `metadado-show.json`: detalhes completos para recriação/auditoria (retorno do `bq show`).


## Pré-requisitos

- **Google Cloud SDK** com `bq` no `PATH`
- **jq** instalado
- **Bash** (Linux, macOS, WSL ou Git Bash no Windows)
- **API** BigQuery Data Transfer habilitada no projeto
- Permissões para listar/descrever/deletar transfer configs

Validação rápida:
```bash
bq version
jq --version
gcloud services enable bigquerydatatransfer.googleapis.com --project=<PROJECT_ID>
```


## Utilização

1) Permissão de execução
```bash
chmod +x backup-paused-scheduled-queries.sh
```

2) Executar (backup sem deletar — filtra pausadas por padrão)
```bash
./backup-paused-scheduled-queries.sh <PROJECT_ID>
```

3) (Opcional) Deletar após o backup
```bash
./backup-paused-scheduled-queries.sh <PROJECT_ID> deletar=true
```

4) (Opcional) Filtrar por **status** da consulta agendada
```bash
./backup-paused-scheduled-queries.sh <PROJECT_ID> status=ativas
./backup-paused-scheduled-queries.sh <PROJECT_ID> status=pausadas   # padrão
./backup-paused-scheduled-queries.sh <PROJECT_ID> status=todas
```

> Os parâmetros `deletar=true` e `status=` podem ser combinados em qualquer ordem:
> ```bash
> ./backup-paused-scheduled-queries.sh <PROJECT_ID> deletar=true status=ativas
> ```

5) (Opcional) Personalizar **locations** via `BQ_LOCATIONS` (separadas por espaço)
```bash
BQ_LOCATIONS="us eu southamerica-east1" ./backup-paused-scheduled-queries.sh <PROJECT_ID> [deletar=true]
```

6) (Opcional) **Modo mínimo**: salvar somente a query (`query.sql`), sem os metadados
```bash
MINIMAL=true ./backup-paused-scheduled-queries.sh <PROJECT_ID>
```


## Estrutura gerada (exemplo)

```
./logs/log-2025-10-02_16-10-47.txt
./meu-projeto/
  └── Copa_incremental__638944b9-0000-2a32-a1a9-f403045f3116/
      ├── query.sql
      ├── metadado-ls.json
      └── metadado-show.json
```

> Se `MINIMAL=true`, apenas `query.sql` será salvo.


## Como funciona (resumo)

- Para cada location, executa `bq ls --transfer_config --transfer_location=<loc> --format=prettyjson`.
- Filtra `.dataSourceId == "scheduled_query"` com `jq`, aplicando o status selecionado (`ativas`, `pausadas` ou `todas`).
- Exporta:
  - **query.sql** a partir de `.params.query` (do `ls` ou, se necessário, do `show`).
  - **metadado-ls.json** (sempre, exceto quando `MINIMAL=true`).
  - **metadado-show.json** (quando `MINIMAL=false`).
- Mantém um **log** em `./logs` com totais.
- Se `deletar=true`, remove a Scheduled Query via `bq rm --transfer_config`.


## Solução de problemas

- **Nada é listado**: confira `BQ_LOCATIONS` (ex.: `us`, `eu`, `southamerica-east1`) e se há SQs no status selecionado.
- **PermissionDenied**: verifique IAM e se a API `bigquerydatatransfer` está habilitada.
- **`jq` ou `bq` não encontrado**: instale/configure e reabra o terminal.
- **Erro `jq: error: writing output failed` no Git Bash**: já tratado no script (incr. com `++TOTAL` e decodificação base64 tolerante a `\r`).


## Referências

- BigQuery — Scheduling queries (usa BDTS)
- BigQuery Data Transfer — TransferConfig
- `bq` CLI — Referência oficial (`ls`, `show`, `rm`)
- `jq` — Manual e filtros JSON