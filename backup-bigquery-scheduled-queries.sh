#!/usr/bin/env bash
set -euo pipefail

# ==============================================
# Backup de Scheduled Queries
# - Cria pasta com data/hora da execução
# - Salva arquivos com nome da query (não cria pasta por query)
# - Pode deletar após backup (deletar=true)
# - Filtra por status: ativas | pausadas | todas (padrão: pausadas)
# ==============================================

usage() {
  cat <<'EOF'
Uso: backup-bigquery-scheduled-queries.sh <PROJECT_ID> [deletar=true] [status=ativas|pausadas|todas]

Variáveis de ambiente:
  BQ_LOCATIONS   Lista de locations separadas por espaço (ex.: "us eu southamerica-east1").
  MINIMAL        Se "true", salva apenas query.sql (sem metadados). Padrão: false

Parâmetros opcionais:
  deletar=true                   Ao final do backup, deleta as scheduled queries processadas
  status=ativas|pausadas|todas   Filtra queries pelo status. Padrão: pausadas
EOF
}

PROJECT="${1:-}"
if [[ -z "$PROJECT" ]]; then
  usage; exit 1
fi

DELETE_FLAG=false
if [[ "${2:-}" == "deletar=true" ]]; then
  DELETE_FLAG=true
fi

STATUS_FILTER="pausadas"
for ARG in "${@:2}"; do
  if [[ "$ARG" == status=* ]]; then
    STATUS_FILTER="${ARG#status=}"
  fi
done

if [[ "$STATUS_FILTER" != "ativas" && "$STATUS_FILTER" != "pausadas" && "$STATUS_FILTER" != "todas" ]]; then
  echo "Erro: valor inválido para status='$STATUS_FILTER'. Use: ativas | pausadas | todas" >&2
  exit 1
fi

command -v bq >/dev/null 2>&1 || { echo "Erro: 'bq' não encontrado no PATH." >&2; exit 2; }
command -v jq >/dev/null 2>&1 || { echo "Erro: 'jq' não encontrado no PATH." >&2; exit 3; }
command -v base64 >/dev/null 2>&1 || { echo "Erro: 'base64' não encontrado no PATH." >&2; exit 4; }

if base64 --help 2>&1 | grep -qi -- '--decode'; then
  B64_DECODE_FLAG="--decode"
else
  B64_DECODE_FLAG="-d"
fi

LOCATIONS="$(echo "${BQ_LOCATIONS:-us eu southamerica-east1 us-central1 europe-west1}" | tr '[:upper:]' '[:lower:]')"
MINIMAL="${MINIMAL:-false}"

DATE_EXEC="$(date +'%Y-%m-%d_%H-%M-%S')"
LOG_DIR="logs"
mkdir -p "$LOG_DIR"
LOG_FILE="${LOG_DIR}/log-${DATE_EXEC}.txt"

# 🔹 Agora cria pasta com data/hora
PROJ_DIR="$PROJECT/$DATE_EXEC"
mkdir -p "$PROJ_DIR"

sanitize_name() {
  local s="$1"
  if command -v iconv >/dev/null 2>&1; then
    s="$(printf '%s' "$s" | iconv -f UTF-8 -t ASCII//TRANSLIT 2>/dev/null || printf '%s' "$s")"
  fi
  s="$(printf '%s' "$s" | tr '[:space:]' '_' | tr -cd '[:alnum:]_.-')"
  s="$(printf '%s' "$s" | sed -E 's/_+/_/g')"
  s="$(printf '%s' "$s" | sed -E 's/^[_\.-]+//; s/[_\.-]+$//')"
  [[ -z "$s" ]] && s="scheduled_query"
  printf '%s' "$s"
}

clean_for_log() {
  printf '%s' "$1" | tr -d '\r\n' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//; s/[[:space:]]+/ /g'
}

decode_b64_to_str() {
  printf '%s' "$1" | tr -d '\r' | base64 "$B64_DECODE_FLAG"
}


TOTAL=0

{
  echo "===== Backup de Scheduled Queries ====="
  echo "Projeto: $PROJECT"
  echo "Locations: $LOCATIONS"
  echo "Deletar após backup: $DELETE_FLAG"
  echo "Modo mínimo: $MINIMAL"
  echo "Início: $DATE_EXEC"
  echo
} | tee -a "$LOG_FILE"

for LOC in $LOCATIONS; do
  echo ">>> Verificando location: $LOC" | tee -a "$LOG_FILE"

  TMP_LIST="$(mktemp)"
  if ! bq ls --transfer_config \
        --project_id="$PROJECT" \
        --transfer_location="$LOC" \
        --max_results=100000 \
        --format=prettyjson 2>/dev/null \
        | grep -v '^WARNING:' > "$TMP_LIST"; then
    echo "  [AVISO] Falha ao listar configs em $LOC" | tee -a "$LOG_FILE"
    rm -f "$TMP_LIST"
    continue
  fi

  jq -r -c --arg df "$STATUS_FILTER" '
    (if type=="array" then . else . end)
    | .[]
    | select(
        .dataSourceId=="scheduled_query"
        and (
          ($df=="ativas"   and (.disabled==false or .disabled==null)) or
          ($df=="pausadas" and .disabled==true) or
          ($df=="todas")
        )
      )
    | @base64
  ' "$TMP_LIST" \
  | while IFS= read -r ROW_B64 || [[ -n "$ROW_B64" ]]; do

      if ! JSON_OBJ="$(decode_b64_to_str "$ROW_B64" 2>/dev/null)"; then
        echo "  [ERRO] Falha ao decodificar item base64 em $LOC" | tee -a "$LOG_FILE"
        continue
      fi

      NAME="$(jq -r '.name' <<<"$JSON_OBJ")"
      DISPLAY_RAW="$(jq -r '.displayName // "scheduled_query"' <<<"$JSON_OBJ")"
      DISPLAY_LOG="$(clean_for_log "$DISPLAY_RAW")"
      DISPLAY_SAFE="$(sanitize_name "$DISPLAY_RAW")"
      CFG_ID="${NAME##*/}"

      BASE_NAME="${DISPLAY_SAFE}__${CFG_ID}"
      QUERY_DIR="$PROJ_DIR/${BASE_NAME}"
      mkdir -p "$QUERY_DIR"
      SQL_FILE="$QUERY_DIR/query.sql"
      META_LS_FILE="$QUERY_DIR/metadado-ls.json"
      META_SHOW_FILE="$QUERY_DIR/metadado-show.json"

      QUERY="$(jq -r '.params.query // empty' <<<"$JSON_OBJ")"

      if [[ "$MINIMAL" != "true" ]]; then
        TMP_SHOW="$(mktemp)"
        if bq show --format=prettyjson --transfer_config "$NAME" > "$TMP_SHOW" 2>/dev/null; then
          [[ -z "$QUERY" ]] && QUERY="$(jq -r '.params.query // empty' "$TMP_SHOW" 2>/dev/null || echo "")"
          cp "$TMP_SHOW" "$META_SHOW_FILE"
        fi
        printf '%s' "$JSON_OBJ" > "$META_LS_FILE"
      fi

      if [[ -z "$QUERY" ]]; then
        echo "-- Nenhuma query detectada em params.query --" > "$SQL_FILE"
      else
        printf "%s\n" "$QUERY" > "$SQL_FILE"
      fi

      echo "  [BACKUP] ($LOC) $DISPLAY_LOG -> $SQL_FILE" | tee -a "$LOG_FILE"
      ((++TOTAL))

      if [[ "$DELETE_FLAG" == true ]]; then
        if bq --quiet rm -f --transfer_config "$NAME"; then
          echo "  [DELETADA] ($LOC) $DISPLAY_LOG" | tee -a "$LOG_FILE"
        else
          echo "  [ERRO] Falha ao deletar $NAME" | tee -a "$LOG_FILE"
        fi
      fi

      [[ "${TMP_SHOW:-}" ]] && rm -f "$TMP_SHOW" || true
    done

  rm -f "$TMP_LIST"

done

echo >> "$LOG_FILE"
echo "Total de consultas ativas salvas: $TOTAL" | tee -a "$LOG_FILE"
echo "Fim: $DATE_EXEC" | tee -a "$LOG_FILE"
echo "Log gerado: $(pwd)/$LOG_FILE" | tee -a "$LOG_FILE"
echo "===== Fim do backup =====" | tee -a "$LOG_FILE"
