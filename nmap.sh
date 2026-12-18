#!/usr/bin/env bash
# ============================================================================
#  NMAP - TODO EN UNO
#  Escaner todo en uno: web, dominios, DNS, cloud (AWS/VPS/Azure/GCP),
#  servicios, bases de datos, contenedores, paneles, camaras e IoT.
#  Autor y programador: webwbhack
#  Plataforma: Kali Linux
# ----------------------------------------------------------------------------
#  Fuerza -Pn: detecta hosts que bloquean ping, detras de CDN y privados.
#  Cada objetivo se guarda en objetivos/<objetivo>/ dentro de esta carpeta.
# ============================================================================

set -o pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" >/dev/null 2>&1 && pwd -P)"
[[ -d "$SCRIPT_DIR" ]] || { echo "ERROR: carpeta del script no resuelta" >&2; exit 1; }
cd "$SCRIPT_DIR" || exit 1
umask 022

R=$'\e[1;31m'; G=$'\e[1;32m'; Y=$'\e[1;33m'; N=$'\e[0m'
UA="Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/125.0 Safari/537.36"

TARGET=""
TARGET_URL=""
TARGETS_FILE=""
OBJ_DIR=""
ULTIMO=""

limpiar(){ clear 2>/dev/null || printf '\e[H\e[2J'; }
ok(){   echo "${G}[+] $*${N}"; }
warn(){ echo "${Y}[!] $*${N}"; }
err(){  echo "${R}[-] $*${N}"; }
pause(){ echo; read -rp "${Y}    [Enter] para volver...${N}" _ || true; }
linea(){ printf '%s\n' "${R}==============================================================================${N}"; }
barra(){ printf '%s\n' "${Y}  >>> $* <<<${N}"; printf '%s\n' "${R}------------------------------------------------------------------------------${N}"; }

logo(){
    printf '%s\n' \
"${R}    _   _ __  __    _    ____  ${N}" \
"${R}   | \\ | |  \\/  |  / \\  |  _ \\ ${N}" \
"${R}   |  \\| | |\\/| | / _ \\ | |_) |${N}" \
"${R}   | |\\  | |  | |/ ___ \\|  __/ ${N}" \
"${R}   |_| \\_|_|  |_/_/   \\_\\_|    ${N}"
    printf '%s\n' "${Y}   ------------------------------------------------${N}"
    printf '%s\n' "${Y}        autor y programador: webwbhack${N}"
    printf '%s\n' "${Y}   ------------------------------------------------${N}"
    printf '%s\n' "${G}   Base: ${N}${SCRIPT_DIR}/objetivos"
    echo
}

cabecera(){
    limpiar; logo
    printf '%s\n' "${R}------------------------------------------------------------------------------${N}"
    printf '%s\n' "${Y} OBJETIVO:${N} ${TARGET:-${TARGETS_FILE:-NINGUNO -> opcion 1}}"
    [[ -n "$OBJ_DIR" ]] && printf '%s\n' "${Y} CARPETA:${N}  ${OBJ_DIR}"
    printf '%s\n' "${R}------------------------------------------------------------------------------${N}"
    echo
}

# ------------------------------------------------------------ normalizacion --
normalizar(){
    local v="$1"
    v="${v#http://}"; v="${v#https://}"; v="${v%%\?*}"; v="${v%%#*}"
    v="${v%/}"; v="${v%%/*}"
    printf '%s' "$v"
}

dir_objetivo(){
    local safe d
    if [[ -n "$TARGETS_FILE" ]]; then safe="lista_$(basename "$TARGETS_FILE")"; else safe="${TARGET:-sin_objetivo}"; fi
    safe="$(printf '%s' "$safe" | tr -c 'A-Za-z0-9._-' '_' | cut -c1-60)"
    d="$SCRIPT_DIR/objetivos/$safe"
    mkdir -p "$d" 2>/dev/null
    printf '%s' "$d"
}

url_de(){ printf '%s' "${TARGET_URL:-https://$TARGET}"; }

fetch(){
    local url="$1" out="$2"
    curl -sSLk --max-time 30 --retry 2 --connect-timeout 10 -A "$UA" "$url" -o "$out" 2>/dev/null && return 0
    return 1
}

descargar_html(){
    local out="$1"
    fetch "$(url_de)" "$out" && return 0
    fetch "http://$TARGET" "$out" && return 0
    return 1
}

# ============================================================================
#                        MOTOR DE EJECUCION
# ============================================================================
ejecutar(){
    local desc="$1"; shift
    local loot=""
    if [[ "$1" == "--loot" ]]; then loot="1"; shift; fi
    if [[ -z "$TARGET" && -z "$TARGETS_FILE" ]]; then err "Fija un objetivo (opcion 1)."; pause; return; fi

    local stamp slug base rc c dir
    local -a CMD=() T=()
    dir="$(dir_objetivo)"; OBJ_DIR="$dir"
    stamp="$(date +%Y%m%d_%H%M%S)"
    slug="$(printf '%s' "$desc" | tr -c 'A-Za-z0-9' '_' | cut -c1-30)"
    base="$dir/${stamp}_${slug}"

    CMD=(nmap -v --reason --max-retries 2 --host-timeout 20m)
    if [[ ! " $* " =~ " -sn " && ! " $* " =~ " -sL " ]]; then CMD+=(-Pn); fi
    if [[ ! " $* " =~ " -T[0-5] " ]]; then CMD+=(-T4); fi
    CMD+=(--script-args "http.useragent=$UA")
    CMD+=("$@" -oA "$base")

    if [[ -n "$TARGETS_FILE" ]]; then CMD+=(-iL "$TARGETS_FILE")
    else read -r -a T <<< "$TARGET"; CMD+=("${T[@]}"); fi

    cabecera; barra "$desc"
    echo "${Y}Comando:${N}"
    printf '%s' "${G}"; printf '%q ' "${CMD[@]}"; printf '%s\n' "${N}"
    echo
    echo "${Y}Carpeta:${N} ${dir}/"; echo
    read -rp "${G}Ejecutar? [S/n]: ${N}" c
    [[ "${c,,}" == "n" ]] && return

    printf '%q ' "${CMD[@]}" > "${base}.cmd"
    ULTIMO="$base"

    echo; linea
    if command -v stdbuf >/dev/null 2>&1; then stdbuf -oL -eL "${CMD[@]}" 2>&1 | tee "${base}.log"
    else "${CMD[@]}" 2>&1 | tee "${base}.log"; fi
    rc=${PIPESTATUS[0]}
    linea; echo

    echo "${Y}=========== RESUMEN DE PUERTOS ABIERTOS ===========${N}"
    if [[ -f "${base}.gnmap" ]] && grep -q "Ports:" "${base}.gnmap" 2>/dev/null; then
        grep "Ports:" "${base}.gnmap" | while IFS= read -r l; do
            printf '%s\n' "${G}Host: $(printf '%s' "$l" | awk '{print $2}')${N}"
            printf '%s\n' "$l" | awk '{for(i=1;i<=NF;i++) if($i=="Ports:"){for(j=i+1;j<=NF;j++) print "   "$j}}'
        done
    else
        echo "${R}   Ningun puerto abierto registrado.${N}"
        echo "${Y}   Prueba opcion 29 (TODOS) o 122 (Bestia).${N}"
    fi
    echo

    echo "${Y}=========== INFORME COMPLETO ===========${N}"
    if [[ -f "${base}.nmap" ]]; then cat "${base}.nmap"; else echo "(sin informe)"; fi
    echo

    if [[ -n "$loot" ]]; then
        echo "${G}Elementos en la carpeta:${N}"
        find "$dir" -type f -newer "${base}.cmd" ! -name "${stamp}_*" -printf '   - %P (%s bytes)\n' 2>/dev/null
        echo
    fi

    if [[ $rc -eq 0 ]]; then ok "Terminado: ${base}.*"; else warn "nmap codigo $rc"; fi
    pause
}

# ============================================================================
#                        WEB / PAGINA
# ============================================================================
ver_pagina(){
    local d base titulo descrip meta gen
    command -v curl >/dev/null 2>&1 || { err "Falta curl"; pause; return; }
    d="$(dir_objetivo)"; base="$d/$(date +%Y%m%d_%H%M%S)_pagina.html"
    cabecera; barra "DE QUE TRATA ESTA PAGINA"
    echo "URL: $(url_de)"; echo
    descargar_html "$base" || { err "No se pudo descargar."; pause; return; }
    curl -sSLk --max-time 20 -A "$UA" -D "${base}.headers" -o /dev/null "$(url_de)" 2>/dev/null
    titulo="$(grep -oiP '(?<=<title>).*?(?=</title>)' "$base" 2>/dev/null | head -n1)"
    descrip="$(grep -oiP '<meta[^>]+name=["'"'"']description["'"'"'][^>]+content=["'"'"'][^"'"'"']*' "$base" 2>/dev/null | head -n1 | sed 's/.*content=["'"'"']//')"
    meta="$(grep -oiP '<meta[^>]+name=["'"'"']keywords["'"'"'][^>]+content=["'"'"'][^"'"'"']*' "$base" 2>/dev/null | head -n1 | sed 's/.*content=["'"'"']//')"
    gen="$(grep -oiP '<meta[^>]+name=["'"'"']generator["'"'"'][^>]+content=["'"'"'][^"'"'"']*' "$base" 2>/dev/null | head -n1 | sed 's/.*content=["'"'"']//')"

    echo "${Y}--- CABECERAS ---${N}"; cat "${base}.headers" 2>/dev/null; echo
    echo "${Y}--- DATOS ---${N}"
    echo "Titulo:       ${titulo:- (sin titulo)}"
    echo "Descripcion:  ${descrip:- (sin descripcion)}"
    echo "Keywords:     ${meta:- (sin keywords)}"
    echo "Generador:    ${gen:- (no declarado)}"
    echo "Tamano:       $(wc -c < "$base") bytes"
    echo "Enlaces:      $(grep -oiE 'href="[^"]+"' "$base" | wc -l)"
    echo "Imagenes:     $(grep -oiE '<img[^>]*>' "$base" | wc -l)"
    echo "Videos:       $(grep -oiE '<video[^>]*>|<iframe[^>]*>' "$base" | wc -l)"
    echo "Formularios:  $(grep -oiE '<form[^>]*>' "$base" | wc -l)"
    echo "Scripts:      $(grep -oiE '<script[^>]*>' "$base" | wc -l)"
    echo "Correos:      $(grep -oiE '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' "$base" | sort -u | tr '\n' ' ')"
    echo
    echo "${Y}--- TEXTO VISIBLE ---${N}"
    sed -e 's/<script[^>]*>.*<\/script>//g' -e 's/<[^>]*>//g' "$base" | grep -v '^[[:space:]]*$' | head -n 25
    echo; ok "Guardado: $base"
    pause
}

ver_codigo(){
    local d base
    command -v curl >/dev/null 2>&1 || { err "Falta curl"; pause; return; }
    d="$(dir_objetivo)"; base="$d/$(date +%Y%m%d_%H%M%S)_codigo.html"
    cabecera; barra "CODIGO FUENTE COMPLETO"
    echo "URL: $(url_de)"; echo
    descargar_html "$base" || { err "No se pudo descargar."; pause; return; }
    linea; cat "$base"; linea
    echo; ok "Guardado: $base ($(wc -c < "$base") bytes)"
    pause
}

ver_cabeceras(){
    command -v curl >/dev/null 2>&1 || { err "Falta curl"; pause; return; }
    cabecera; barra "CABECERAS HTTP"
    curl -sSILk --max-time 20 -A "$UA" "$(url_de)" 2>&1 || warn "Sin respuesta"
    echo; pause
}

ver_cert(){
    cabecera; barra "CERTIFICADO SSL"
    command -v openssl >/dev/null 2>&1 || { err "Falta openssl"; pause; return; }
    echo | timeout 20 openssl s_client -connect "${TARGET}:443" -servername "$TARGET" 2>/dev/null \
        | openssl x509 -noout -subject -issuer -dates -ext subjectAltName 2>/dev/null \
        || err "Sin TLS accesible."
    echo; pause
}

abrir_navegador(){
    local url; url="$(url_de)"
    if command -v xdg-open >/dev/null 2>&1; then xdg-open "$url" >/dev/null 2>&1 & ok "Abriendo: $url"; sleep 1
    else echo "Abre manualmente: $url"; fi
    pause
}

descargar_pagina(){
    local d base u host n=0
    command -v curl >/dev/null 2>&1 || { err "Falta curl"; pause; return; }
    d="$(dir_objetivo)/recursos_$(date +%Y%m%d_%H%M%S)"; mkdir -p "$d"; base="$d/index.html"
    cabecera; barra "DESCARGAR PAGINA Y RECURSOS"
    descargar_html "$base" || { err "Fallo la descarga."; pause; return; }
    host="$(printf '%s' "$(url_de)" | sed -E 's#^https?://##; s#/.*##')"
    while IFS= read -r u; do
        [[ $n -ge 80 ]] && break
        case "$u" in
            http*) ;;
            //*) u="https:$u" ;;
            /*)  u="https://$host$u" ;;
            *)   continue ;;
        esac
        curl -sSLk --max-time 15 -A "$UA" "$u" -O --output-dir "$d" 2>/dev/null && ((n++))
    done < <(grep -oiE '(src|href)="[^"]+"' "$base" | sed -E 's/^[^"]*"//; s/"$//' | sort -u)
    echo; ok "Pagina y $n recursos en: $d"
    ls -la "$d" | head -n 40
    pause
}

tecnologias(){
    ejecutar "Tecnologias del sitio" -p 80,443 -sV --script "http-generator,http-headers,http-server-header,http-favicon,http-title,http-devframework"
}

ip_real(){
    local d base
    cabecera; barra "IP REAL DETRAS DE CDN"
    d="$(dir_objetivo)"; base="$d/$(date +%Y%m%d_%H%M%S)_ipreal.txt"
    {
        echo "== Registros A =="; command -v dig >/dev/null 2>&1 && dig +short A "$TARGET" || getent hosts "$TARGET"
        echo; echo "== Registros AAAA =="; command -v dig >/dev/null 2>&1 && dig +short AAAA "$TARGET"
        echo; echo "== CNAME =="; command -v dig >/dev/null 2>&1 && dig +short CNAME "$TARGET"
        echo; echo "== NS =="; command -v dig >/dev/null 2>&1 && dig +short NS "$TARGET"
        echo; echo "== Cabeceras CDN =="
        command -v curl >/dev/null 2>&1 && curl -sSILk --max-time 15 -A "$UA" "$(url_de)" 2>/dev/null \
            | grep -iE 'server|cf-ray|akamai|x-cache|x-served-by|x-azure|via|x-amz|fastly|cloudfront|incap|sucuri'
        echo; echo "== SANs del certificado =="
        command -v openssl >/dev/null 2>&1 && echo | timeout 15 openssl s_client -connect "${TARGET}:443" -servername "$TARGET" 2>/dev/null \
            | openssl x509 -noout -ext subjectAltName 2>/dev/null
    } | tee "$base"
    echo; ok "Guardado: $base"
    pause
}

fuzz_rutas(){
    ejecutar "Fuzzing de rutas" -p 80,443,8080,8443 -sV --script "http-enum,http-userdir-enum,http-backup-finder,http-config-backup,http-git"
}

fuzz_dirs(){
    ejecutar "Fuzzing de directorios" -p 80,443,8080 -sV --script "http-enum,http-userdir-enum,http-frontpage-login,http-default-accounts"
}

# ============================================================================
#                        OBJETIVO Y UTILIDADES
# ============================================================================
cambiar_objetivo(){
    local v h
    cabecera; barra "CAMBIAR OBJETIVO"
    echo "IP, dominio, URL, rango o CIDR:"
    echo "  192.168.1.10 | midominio.com | https://midominio.com | 10.0.0.0/24"
    echo
    read -rp "${Y}Objetivo: ${N}" v
    [[ -z "$v" ]] && { warn "Cancelado"; pause; return; }
    [[ "$v" == http://* || "$v" == https://* ]] && TARGET_URL="$v" || TARGET_URL=""
    h="$(normalizar "$v")"
    [[ -z "$h" ]] && { err "Invalido"; pause; return; }
    TARGET="$h"; TARGETS_FILE=""; OBJ_DIR="$(dir_objetivo)"
    ok "Objetivo: $TARGET"
    [[ -n "$TARGET_URL" ]] && ok "URL: $TARGET_URL"
    ok "Carpeta: $OBJ_DIR"
    pause
}

cargar_lista(){
    local v
    cabecera; barra "CARGAR LISTA"
    read -rp "${Y}Archivo (en la carpeta del script): ${N}" v
    [[ -z "$v" ]] && { warn "Cancelado"; pause; return; }
    [[ "$v" != /* ]] && v="$SCRIPT_DIR/$v"
    if [[ -f "$v" ]]; then TARGETS_FILE="$v"; TARGET=""; TARGET_URL=""; OBJ_DIR="$(dir_objetivo)"; ok "Lista: $v"
    else err "No existe"; fi
    pause
}

ver_estado(){
    local f n=0
    cabecera; barra "ESTADO Y ARCHIVOS"
    echo "${Y}Objetivo:${N} ${TARGET:-ninguno}"; echo "${Y}Carpeta:${N} ${OBJ_DIR:-ninguna}"; echo
    if [[ -n "$OBJ_DIR" && -d "$OBJ_DIR" ]]; then
        for f in "$OBJ_DIR"/*; do [[ -e "$f" ]] || continue; echo "  - $(basename "$f")"; ((n++)); done
        (( n == 0 )) && echo "  (vacio)"
    fi
    echo; [[ -n "$ULTIMO" && -f "${ULTIMO}.nmap" ]] && echo "${Y}Ultimo:${N} ${ULTIMO}.nmap"
    pause
}

ver_ultimo(){
    [[ -z "$ULTIMO" || ! -f "${ULTIMO}.nmap" ]] && { err "Sin informes."; pause; return; }
    limpiar; logo; barra "ULTIMO INFORME"; cat "${ULTIMO}.nmap"; echo; pause
}

abrir_carpeta(){
    local d; d="${OBJ_DIR:-$(dir_objetivo)}"
    if command -v xdg-open >/dev/null 2>&1; then xdg-open "$d" >/dev/null 2>&1 & ok "Abriendo: $d"; sleep 1
    else ls -la "$d"; fi
    pause
}

puertos_concretos(){
    local p
    cabecera; barra "PUERTOS CONCRETOS"; echo "Ej: 22,80,443"
    read -rp "${Y}Puertos: ${N}" p
    [[ -z "$p" ]] && { warn "Cancelado"; pause; return; }
    ejecutar "Puertos concretos" -sS -p "$p" -sV
}

rango_puertos(){
    local a b
    cabecera; barra "RANGO DE PUERTOS"
    read -rp "${Y}Desde: ${N}" a; read -rp "${Y}Hasta: ${N}" b
    [[ "$a" =~ ^[0-9]+$ && "$b" =~ ^[0-9]+$ ]] || { err "Solo numeros"; pause; return; }
    ejecutar "Rango de puertos" -sS -p "$a-$b" -sV
}

scripts_libre(){
    local s
    cabecera; barra "SCRIPT NSE LIBRE"; echo "Ej: vuln | smb-vuln-ms17-010"
    read -rp "${Y}Script: ${N}" s
    [[ -z "$s" ]] && { warn "Cancelado"; pause; return; }
    ejecutar "Script NSE" -sV --script "$s"
}

puerto_origen(){
    local p
    cabecera; barra "PUERTO ORIGEN"
    read -rp "${Y}Puerto origen: ${N}" p
    [[ "$p" =~ ^[0-9]+$ ]] || { err "Invalido"; pause; return; }
    ejecutar "Puerto origen $p" -sS -g "$p" --open
}

descargar_loot(){
    ejecutar "Descarga archivos" --loot -p 80,443,8080,8443 -sV \
        --script "http-fetch,http-sitemap-generator,http-enum" \
        --script-args "http-fetch.destination=$(dir_objetivo),http-fetch.maxfiles=300,http-fetch.delay=1"
}

registros_dns(){
    local d base
    cabecera; barra "REGISTROS DNS"
    command -v dig >/dev/null 2>&1 || { err "Falta dig"; pause; return; }
    d="$(dir_objetivo)"; base="$d/$(date +%Y%m%d_%H%M%S)_dns.txt"
    { echo "== MX =="; dig +short MX "$TARGET"; echo; echo "== TXT =="; dig +short TXT "$TARGET"
      echo; echo "== SPF =="; dig +short TXT "$TARGET" | grep -i spf
      echo; echo "== DMARC =="; dig +short TXT "_dmarc.$TARGET"
      echo; echo "== NS =="; dig +short NS "$TARGET"
      echo; echo "== SOA =="; dig +short SOA "$TARGET"; } | tee "$base"
    echo; ok "Guardado: $base"; pause
}

subdominios_scan(){
    local d base subs c; local -a arr=()
    [[ -z "$TARGET" ]] && { err "Fija un dominio"; pause; return; }
    d="$(dir_objetivo)"; base="$d/$(date +%Y%m%d_%H%M%S)_subdominios"
    cabecera; barra "SUBDOMINIOS + ESCANEO"
    read -rp "${G}Continuar sobre ${TARGET}? [S/n]: ${N}" c
    [[ "${c,,}" == "n" ]] && return
    nmap -p 53 --script dns-brute -oN "${base}.nmap" -oG "${base}.gnmap" "$TARGET" 2>&1 | tee "${base}.log"
    subs="$(grep -oE '([A-Za-z0-9_-]+\.)+[A-Za-z]{2,}' "${base}.log" | sort -u | head -n 200)"
    [[ -z "$subs" ]] && { warn "Sin subdominios"; pause; return; }
    printf '%s\n' "$subs" > "${base}_hosts.txt"
    echo; ok "Encontrados:"; printf '%s\n' "$subs"; echo
    read -rp "${G}Escanear ahora? [S/n]: ${N}" c
    [[ "${c,,}" == "n" ]] && { pause; return; }
    read -r -a arr <<< "$(printf '%s' "$subs" | tr '\n' ' ')"
    ejecutar "Escaneo de subdominios" -sS --top-ports 200 --open "${arr[@]}"
}

metadata_cloud(){
    cabecera; barra "METADATA CLOUD (desde este host)"
    echo "${Y}AWS / generico${N}"
    curl -sS --max-time 6 "http://169.254.169.254/latest/meta-data/" 2>&1 || echo "  (sin respuesta)"
    echo; echo "${Y}Credenciales IAM${N}"
    curl -sS --max-time 6 "http://169.254.169.254/latest/meta-data/iam/security-credentials/" 2>&1 || echo "  (sin respuesta)"
    echo; pause
}

metadata_azure(){
    cabecera; barra "METADATA AZURE / GCP"
    echo "${Y}Azure${N}"
    curl -sS --max-time 6 -H "Metadata: true" \
        "http://169.254.169.254/metadata/instance?api-version=2021-02-01" 2>&1 | head -c 1500 || echo "  (sin respuesta)"
    echo; echo "${Y}GCP${N}"
    curl -sS --max-time 6 -H "Metadata-Flavor: Google" \
        "http://169.254.169.254/computeMetadata/v1/" 2>&1 || echo "  (sin respuesta)"
    echo; pause
}

comando_libre(){
    local txt; local -a arr=()
    cabecera; barra "COMANDO PERSONALIZADO"
    echo "Solo argumentos, el objetivo se agrega solo. Ej: -sS -p- -sV"
    read -rp "${Y}nmap ${N}" txt
    [[ -z "$txt" ]] && { warn "Cancelado"; pause; return; }
    read -r -a arr <<< "$txt"
    ejecutar "Comando personalizado" "${arr[@]}"
}

# ============================================================================
#                        MENU (7 columnas)
# ============================================================================
OPC=(
"#OBJETIVO"
"1|Objetivo"
"2|Lista"
"3|Archivos"
"4|Ultimo"
"5|Abrir dir"
"#WEB / PAGINA"
"6|Que es"
"7|Codigo"
"8|Cabeceras"
"9|Cert SSL"
"10|Navegador"
"11|Bajar web"
"12|Tecnolog."
"13|IP real"
"14|Fuzz rutas"
"#DESCUBRIMIENTO"
"15|Vivos"
"16|Ping DNS"
"17|Sin ping"
"18|Traceroute"
"19|ARP LAN"
"#PUERTOS"
"20|Rapido 100"
"21|TCP full"
"22|Connect"
"23|UDP 100"
"24|TCP+UDP"
"25|Puertos"
"26|Rango"
"27|Top 1000"
"28|TODOS p."
"29|ACK fw"
"#DETECCION"
"30|Versiones"
"31|SO"
"32|Agresivo"
"33|Banner"
"34|Honeypot"
"#VULNERABILIDADES"
"35|Vulns gen"
"36|Script NSE"
"37|Vulns SMB"
"38|Eternal"
"39|BlueKeep"
"40|Vulns SSL"
"41|WAF"
"42|Vulns HTTP"
"43|Vulns DB"
"44|CVE serv"
"#RECOLECCION"
"45|Correos"
"46|Descargar"
"47|Ocultas"
"48|Config exp"
"49|Backups"
"50|Meta SSL"
"51|Robots"
"52|WordPress"
"53|CMS varios"
"54|Git SVN"
"#SERVICIOS"
"55|SMB shares"
"56|FTP anon"
"57|SSH info"
"58|SMTP"
"59|IMAP POP3"
"#BASES DE DATOS"
"60|MySQL"
"61|MSSQL"
"62|Postgres"
"63|Oracle"
"64|Mongo"
"65|Redis"
"66|Elastic"
"67|CouchDB"
"68|Memcache"
"69|Cassandra"
"70|Couchbase"
"71|Neo4j"
"72|ArangoDB"
"73|InfluxDB"
"74|Admin DB"
"#SERVICIOS VARIOS"
"75|LDAP Kerb"
"76|RDP"
"77|VNC"
"78|Telnet"
"79|Docker"
"80|K8s etcd"
"81|Jenkins"
"82|Paneles"
"83|Impresoras"
"84|Camaras"
"85|VMware"
"86|NAS"
"87|NFS rsync"
"88|SNMP"
"89|NTP TFTP"
"#VPN VOIP"
"90|VPN"
"91|VoIP"
"92|MQTT"
"93|Kafka"
"94|P. admin"
"#DOMINIOS DNS"
"95|Web ports"
"96|Info DNS"
"97|MX TXT"
"98|Subdomin."
"99|Subdom+"
"100|Zona DNS"
"101|WHOIS"
"102|DNS rev"
"103|Brute DNS"
"104|Cert SANs"
"#CLOUD"
"105|Cloud full"
"106|Cloud agre"
"107|CIDR cloud"
"108|CDN"
"109|Cloud p."
"110|Metadata"
"111|Azure GCP"
"112|Expuestos"
"113|Rango /16"
"114|Masivo"
"#ESPECIAL"
"115|Sigiloso"
"116|Spoof MAC"
"117|Decoys"
"118|Fragment."
"119|IPv6"
"120|Custom"
"121|Bestia"
"122|Evasion"
"123|Sin DNS"
"124|P. origen"
"#UTILIDADES"
"125|Interfaces"
"126|Version"
"127|Ayuda"
"128|Scripts"
"129|Update NSE"
"0|Salir"
)

mostrar_menu(){
    local i=0 n=${#OPC[@]} e line cnt num txt
    while (( i < n )); do
        e="${OPC[$i]}"
        if [[ "$e" == \#* ]]; then
            (( i > 0 )) && printf '  \n'
            printf '%s\n' "${R}--- ${e#\#} ---${N}"
            printf '  \n'
            ((i++)); continue
        fi
        line=""; cnt=0
        while (( cnt < 7 )) && (( i < n )) && [[ "${OPC[$i]}" != \#* ]]; do
            num="${OPC[$i]%%|*}"; txt="${OPC[$i]#*|}"
            line+="$(printf ' %s%2s)%s %-10s' "${G}" "$num" "${N}" "$txt")"
            ((i++)); ((cnt++))
        done
        printf '%s\n' "$line"
    done
}

# ============================================================================
#                        COMPROBACIONES
# ============================================================================
if ! command -v nmap >/dev/null 2>&1; then
    limpiar; err "nmap no esta instalado."
    read -rp "${Y}Instalar? [S/n]: ${N}" c
    [[ "${c,,}" != "n" ]] && { sudo apt update && sudo apt install -y nmap; }
    command -v nmap >/dev/null 2>&1 || { err "Sin nmap no se puede continuar."; exit 1; }
fi
if [[ ${EUID} -ne 0 ]]; then
    limpiar; warn "Se necesitan permisos de root."
    command -v sudo >/dev/null 2>&1 || { err "Ejecuta como root."; exit 1; }
    exec sudo -- bash "$0" "$@"
fi

trap 'echo; warn "Interrumpido."' INT

# ============================================================================
#                        BUCLE PRINCIPAL
# ============================================================================
while :; do
    cabecera
    mostrar_menu
    echo
    read -rp "${G}Opcion: ${N}" op || exit 0

    case "$op" in
         1) cambiar_objetivo ;;
         2) cargar_lista ;;
         3) ver_estado ;;
         4) ver_ultimo ;;
         5) abrir_carpeta ;;
         6) ver_pagina ;;
         7) ver_codigo ;;
         8) ver_cabeceras ;;
         9) ver_cert ;;
        10) abrir_navegador ;;
        11) descargar_pagina ;;
        12) tecnologias ;;
        13) ip_real ;;
        14) fuzz_rutas ;;
        15) ejecutar "Hosts vivos" -sn ;;
        16) ejecutar "Ping con DNS" -sn -R ;;
        17) ejecutar "Escaneo sin ping" -sS --open ;;
        18) ejecutar "Traceroute" -sn --traceroute ;;
        19) ejecutar "ARP scan LAN" -PR -sn ;;
        20) ejecutar "Rapido top 100" -sS -F --open ;;
        21) ejecutar "TCP completo" -sS -p- --open ;;
        22) ejecutar "TCP connect" -sT --open ;;
        23) ejecutar "UDP top 100" -sU --top-ports 100 ;;
        24) ejecutar "TCP y UDP" -sS -sU --top-ports 100 ;;
        25) puertos_concretos ;;
        26) rango_puertos ;;
        27) ejecutar "Top 1000 SYN" -sS --open ;;
        28) ejecutar "TODOS los puertos TCP y UDP" -sS -sU -p- --open ;;
        29) ejecutar "ACK firewall" -sA ;;
        30) ejecutar "Servicios y versiones" -sV --open ;;
        31) ejecutar "Deteccion SO" -O --osscan-guess ;;
        32) ejecutar "Agresivo completo" -A ;;
        33) ejecutar "Banner grabbing" -sV --script banner ;;
        34) ejecutar "Detectar honeypot" -p 80,443 --script http-honeypot-detect ;;
        35) ejecutar "Vulns generales" -sV --script vuln ;;
        36) scripts_libre ;;
        37) ejecutar "Vulns SMB" -p 139,445 -sV --script "smb-vuln-*,smb-os-discovery,smb-enum-shares,smb-enum-users" ;;
        38) ejecutar "EternalBlue" -p 445 --script smb-vuln-ms17-010 ;;
        39) ejecutar "BlueKeep" -p 3389 --script rdp-vuln-ms12-020 ;;
        40) ejecutar "Vulns SSL TLS" -p 443,8443 -sV --script "ssl-heartbleed,ssl-poodle,ssl-ccs-injection,ssl-dh-params,ssl-cert,ssl-enum-ciphers" ;;
        41) ejecutar "Detectar WAF" -p 80,443 -sV --script "http-waf-detect,http-waf-fingerprint" ;;
        42) ejecutar "Vulns HTTP" -p 80,443,8080 -sV --script "http-vuln-*" ;;
        43) ejecutar "Vulns bases de datos" -p 3306,1433,5432,1521,27017,6379,5984,9042,11211,8091 -sV --script "mysql-brute,ms-sql-brute,pgsql-brute,oracle-brute,mongodb-brute,redis-brute,couchdb-brute,cassandra-brute,memcached-info,http-title" ;;
        44) ejecutar "CVE por servicio" -sV --script vulners ;;
        45) ejecutar "Correos enlaces tels" -p 80,443,8080 -sV --script http-grep --script-args "http-grep.builtins=email,url,ip,phone" ;;
        46) descargar_loot ;;
        47) ejecutar "Rutas ocultas" -p 80,443,8080 -sV --script "http-enum,http-backup-finder,http-config-backup" ;;
        48) ejecutar "Config expuesta" -p 80,443 -sV --script "http-config-backup,http-git,http-svn-enum" ;;
        49) ejecutar "Backups expuestos" -p 80,443 -sV --script "http-backup-finder,http-config-backup" ;;
        50) ejecutar "Metadatos SSL" -p 443,8443 -sV --script ssl-cert ;;
        51) ejecutar "Robots y sitemap" -p 80,443 -sV --script "http-robots.txt,http-sitemap-generator" ;;
        52) ejecutar "WordPress" -p 80,443 -sV --script "http-wordpress-enum,http-wordpress-users" ;;
        53) ejecutar "Joomla Drupal" -p 80,443 -sV --script "http-joomla-brute,http-drupal-enum" ;;
        54) ejecutar "Git SVN" -p 80,443 -sV --script "http-git,http-svn-enum,http-svn-info" ;;
        55) ejecutar "SMB shares" -p 139,445 -sV --script "smb-enum-shares,smb-enum-users,smb-os-discovery,smb-security-mode,smb2-security-mode" ;;
        56) ejecutar "FTP anonimo" -p 21 -sV --script "ftp-anon,ftp-syst,ftp-vsftpd-backdoor,ftp-proftpd-backdoor" ;;
        57) ejecutar "SSH info" -p 22 -sV --script "ssh-hostkey,ssh-auth-methods,ssh2-enum-algos" ;;
        58) ejecutar "SMTP" -p 25,465,587 -sV --script "smtp-commands,smtp-enum-users,smtp-open-relay" ;;
        59) ejecutar "IMAP POP3" -p 110,143,993,995 -sV --script "imap-capabilities,pop3-capabilities" ;;
        60) ejecutar "MySQL" -p 3306 -sV --script "mysql-info,mysql-databases,mysql-users,mysql-variables,mysql-brute" ;;
        61) ejecutar "MSSQL" -p 1433 -sV --script "ms-sql-info,ms-sql-config,ms-sql-ntlm-info,ms-sql-brute" ;;
        62) ejecutar "PostgreSQL" -p 5432 -sV --script "pgsql-brute" ;;
        63) ejecutar "Oracle" -p 1521,1522 -sV --script "oracle-tns-version,oracle-brute" ;;
        64) ejecutar "MongoDB" -p 27017 -sV --script "mongodb-info,mongodb-databases,mongodb-brute" ;;
        65) ejecutar "Redis" -p 6379 -sV --script "redis-info,redis-brute" ;;
        66) ejecutar "Elasticsearch" -p 9200,9300 -sV --script "http-title,http-headers" ;;
        67) ejecutar "CouchDB" -p 5984 -sV --script "couchdb-databases,couchdb-stats,couchdb-brute" ;;
        68) ejecutar "Memcached" -p 11211 -sV --script "memcached-info" ;;
        69) ejecutar "Cassandra" -p 9042,9160 -sV --script "cassandra-info,cassandra-brute" ;;
        70) ejecutar "Couchbase" -p 8091,8092 -sV --script "http-title,http-headers" ;;
        71) ejecutar "Neo4j" -p 7474,7687 -sV --script "http-title,http-headers" ;;
        72) ejecutar "ArangoDB" -p 8529 -sV --script "http-title,http-headers" ;;
        73) ejecutar "InfluxDB" -p 8086 -sV --script "http-title,http-headers" ;;
        74) ejecutar "Paneles de bases de datos" -p 80,443,8080,8081,9090 -sV --script "http-enum,http-title,http-default-accounts" ;;
        75) ejecutar "LDAP Kerberos" -p 88,389,636,3268 -sV --script "ldap-rootdse,ldap-search,krb5-enum-users" ;;
        76) ejecutar "RDP" -p 3389 -sV --script "rdp-enum-encryption,rdp-ntlm-info" ;;
        77) ejecutar "VNC" -p 5900,5901,5800 -sV --script "vnc-info,vnc-title,realvnc-auth-bypass" ;;
        78) ejecutar "Telnet WinRM" -p 23,5985,5986 -sV --script "telnet-ntlm-info,http-title" ;;
        79) ejecutar "Docker API" -p 2375,2376 -sV --script "http-title,http-headers" ;;
        80) ejecutar "Kubernetes etcd" -p 6443,10250,10255,2379 -sV --script "http-title,http-headers" ;;
        81) ejecutar "Jenkins GitLab" -p 8080,8443,8009 -sV --script "http-title,http-headers,http-enum" ;;
        82) ejecutar "Paneles admin" -p 80,443,8080,8443,10000 -sV --script "http-enum,http-default-accounts,http-frontpage-login,http-title" ;;
        83) ejecutar "Impresoras" -p 515,631,9100 -sV --script "http-title" ;;
        84) ejecutar "Camaras RTSP" -p 554,8554,8000,8080 -sV --script "rtsp-methods,http-title" ;;
        85) ejecutar "VMware Proxmox" -p 443,902,8333,8006 -sV --script "http-title,ssl-cert" ;;
        86) ejecutar "NAS Synology" -p 5000,5001,8080,443 -sV --script "http-title,http-headers" ;;
        87) ejecutar "NFS rsync" -p 111,2049,873 -sV --script "nfs-ls,nfs-showmount,nfs-statfs,rsync-list-modules" ;;
        88) ejecutar "SNMP" -sU -p 161 -sV --script "snmp-info,snmp-sysdescr,snmp-interfaces" ;;
        89) ejecutar "NTP TFTP DHCP" -sU -p 123,69,67 -sV --script "ntp-monlist,tftp-enum" ;;
        90) ejecutar "VPN" -sU -p 500,1194,1701,1723,4500,51820 -sV ;;
        91) ejecutar "VoIP SIP" -sU -p 5060,5061 -sV --script "sip-methods,sip-enum-users" ;;
        92) ejecutar "MQTT XMPP AMQP" -p 1883,5222,5672,8883 -sV ;;
        93) ejecutar "Kafka Zookeeper" -p 2181,9092 -sV ;;
        94) ejecutar "Puertos admin" -p 22,23,80,443,445,3389,5900,5985,8080,8443 -sV --open ;;
        95) ejecutar "Puertos web dominio" -sS -p 21,22,25,53,80,110,143,443,445,3306,3389,8080 -sV ;;
        96) ejecutar "Info DNS" -sU -p 53 --script "dns-nsid,dns-recursion" ;;
        97) registros_dns ;;
        98) ejecutar "Subdominios" -p 53 --script dns-brute ;;
        99) subdominios_scan ;;
       100) ejecutar "Zona DNS" -p 53 --script dns-zone-transfer ;;
       101) ejecutar "WHOIS" -sn --script "whois-domain,whois-ip" ;;
       102) ejecutar "DNS reverse" -sL -R ;;
       103) ejecutar "Brute DNS" -p 53 --script dns-brute --script-args dns-brute.threads=20 ;;
       104) ver_cert ;;
       105) ejecutar "Cloud full" -sS -p- -sV --open ;;
       106) ejecutar "Cloud agresivo" -sS -p- -A ;;
       107) ejecutar "CIDR cloud" -sS --top-ports 1000 --open ;;
       108) ejecutar "Detectar CDN" -p 80,443 -sV --script "http-headers,http-server-header,ssl-cert" ;;
       109) ejecutar "Puertos cloud" -p 22,80,443,2375,2376,3306,3389,5432,5985,6379,6443,8080,9200,10250,27017 -sV ;;
       110) metadata_cloud ;;
       111) metadata_azure ;;
       112) ejecutar "Servicios expuestos" -p 21,22,23,25,80,110,143,443,445,1433,3306,3389,5432,5900,6379,8080,8443,9200,27017 -sV --open ;;
       113) ejecutar "Rango grande" -sS --top-ports 200 --open ;;
       114) ejecutar "Escaneo masivo" -sS -p- --open --min-rate 800 ;;
       115) ejecutar "Sigiloso IDS" -sS -T2 -f --data-length 24 -D RND:10 --randomize-hosts ;;
       116) ejecutar "Spoof MAC" -sS --spoof-mac 0 --open ;;
       117) ejecutar "Decoys" -sS -D "RND:10" --open ;;
       118) ejecutar "Fragmentacion" -sS -f --mtu 16 --open ;;
       119) ejecutar "IPv6" -6 -sS --open ;;
       120) comando_libre ;;
       121) ejecutar "MODO BESTIA" -sS -sU -p- -sV -sC -O --script "vuln,safe,banner" --open ;;
       122) ejecutar "Evasion maxima" -sS -T2 -f -D "RND:15" --data-length 32 --randomize-hosts --spoof-mac 0 ;;
       123) ejecutar "Sin resolucion DNS" -sS -n --open ;;
       124) puerto_origen ;;
       125) limpiar; logo; nmap --iflist; pause ;;
       126) limpiar; logo; nmap -V; pause ;;
       127) limpiar; logo; read -rp "${Y}Script: ${N}" s; [[ -n "$s" ]] && nmap --script-help "$s" | head -n 60; pause ;;
       128) limpiar; logo; ls /usr/share/nmap/scripts 2>/dev/null | head -n 150; pause ;;
       129) limpiar; logo; nmap --script-updatedb; pause ;;
         0) limpiar; ok "Hasta luego."; exit 0 ;;
         *) warn "Opcion no valida"; sleep 1 ;;
    esac
done
