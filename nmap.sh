#!/usr/bin/env bash
# ============================================================================
#  NMAP - TODO EN UNO
#  Escaner todo en uno: web, contenido, dominios, DNS, geo, cloud,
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
GUARDAR_AUTO=0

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
    if [[ "$GUARDAR_AUTO" -eq 1 ]]; then
        printf '%s\n' "${Y} GUARDADO:${N}  automatico activado (no pregunta)"
    else
        printf '%s\n' "${Y} GUARDADO:${N}  pregunta en cada informe"
    fi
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

# --------------------------------------------------------------- guardado --
pedir_guardado(){
    local base="$1" contenido="$2" c
    printf '%s\n' "$contenido"
    echo
    if [[ "$GUARDAR_AUTO" -eq 1 ]]; then
        printf '%s\n' "$contenido" > "$base"
        ok "Guardado: $base"
        return
    fi
    read -rp "${G}Guardar este informe? [S/n]: ${N}" c
    if [[ "${c,,}" != "n" ]]; then
        printf '%s\n' "$contenido" > "$base"
        ok "Guardado: $base"
    else
        warn "Informe no guardado."
    fi
}

toggle_guardado(){
    local c
    cabecera; barra "GUARDADO AUTOMATICO DE INFORMES"
    if [[ "$GUARDAR_AUTO" -eq 1 ]]; then
        echo "Estado actual: ACTIVADO (guarda sin preguntar)"
    else
        echo "Estado actual: DESACTIVADO (pregunta cada vez)"
    fi
    echo
    echo "Si lo activas, se aplica a todos los parametros y no volvera a preguntar."
    read -rp "${G}Aplicar guardado automatico a todos? [S/n]: ${N}" c
    if [[ "${c,,}" == "n" ]]; then
        GUARDAR_AUTO=0; warn "Preguntara en cada informe."
    else
        GUARDAR_AUTO=1; ok "Guardado automatico activado para todos."
    fi
    pause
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
        echo "${Y}   Prueba opcion 35 (TCP+UDP) o 120 (Bestia).${N}"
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
    sed -e 's/<script[^>]*>.*<\/script>//g' -e 's/<style[^>]*>.*<\/style>//g' -e 's/<[^>]*>//g' "$base" | grep -v '^[[:space:]]*$'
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
    local salida
    cabecera; barra "CERTIFICADO SSL"
    command -v openssl >/dev/null 2>&1 || { err "Falta openssl"; pause; return; }
    salida="$(echo | timeout 20 openssl s_client -connect "${TARGET}:443" -servername "$TARGET" 2>/dev/null \
        | openssl x509 -noout -subject -issuer -dates -ext subjectAltName 2>/dev/null)"
    [[ -z "$salida" ]] && { err "Sin TLS accesible."; pause; return; }
    pedir_guardado "$(dir_objetivo)/$(date +%Y%m%d_%H%M%S)_certificado.txt" "$salida"
    pause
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
        case "$u" in
            http*) ;;
            //*) u="https:$u" ;;
            /*)  u="https://$host$u" ;;
            *)   continue ;;
        esac
        curl -sSLk --max-time 15 -A "$UA" "$u" -O --output-dir "$d" 2>/dev/null && ((n++))
    done < <(grep -oiE '(src|href)="[^"]+"' "$base" | sed -E 's/^[^"]*"//; s/"$//' | sort -u)
    echo; ok "Pagina y $n recursos en: $d"
    ls -la "$d"
    pause
}

tecnologias(){
    ejecutar "Tecnologias del sitio" -p 80,443 -sV --script "http-generator,http-headers,http-server-header,http-favicon,http-title,http-devframework"
}

ip_real(){
    local d base salida
    cabecera; barra "IP REAL DETRAS DE CDN"
    d="$(dir_objetivo)"; base="$d/$(date +%Y%m%d_%H%M%S)_ipreal.txt"
    salida="$({
        echo "== Registros A =="; command -v dig >/dev/null 2>&1 && dig +short A "$TARGET" || getent hosts "$TARGET"
        echo; echo "== Registros AAAA =="; command -v dig >/dev/null 2>&1 && dig +short AAAA "$TARGET"
        echo; echo "== CNAME =="; command -v dig >/dev/null 2>&1 && dig +short CNAME "$TARGET"
        echo; echo "== NS =="; command -v dig >/dev/null 2>&1 && dig +short NS "$TARGET"
        echo; echo "== Cabeceras de CDN =="
        command -v curl >/dev/null 2>&1 && curl -sSILk --max-time 15 -A "$UA" "$(url_de)" 2>/dev/null \
            | grep -iE 'server|cf-ray|akamai|x-cache|x-served-by|x-azure|via|x-amz|fastly|cloudfront|incap|sucuri'
        echo; echo "== SANs del certificado =="
        command -v openssl >/dev/null 2>&1 && echo | timeout 15 openssl s_client -connect "${TARGET}:443" -servername "$TARGET" 2>/dev/null \
            | openssl x509 -noout -ext subjectAltName 2>/dev/null
    } 2>&1)"
    pedir_guardado "$base" "$salida"
    pause
}

# ------------------------------------------------------------- geolocalizacion --
jval(){ printf '%s' "$1" | grep -oP "\"$2\"\s*:\s*(\"[^\"]*\"|[0-9.]+|true|false)" | head -n1 | sed -E 's/^"[^"]+"\s*:\s*//; s/^"//; s/"$//'; }

geo_localizar(){
    local d base ip json1 json2 who rev mapa salida
    command -v curl >/dev/null 2>&1 || { err "Falta curl"; pause; return; }
    cabecera; barra "GEOLOCALIZACION E INFORMACION DE LA IP"
    ip="$(dig +short A "$TARGET" 2>/dev/null | grep -E '^([0-9]{1,3}\.){3}[0-9]{1,3}$' | head -n1)"
    [[ -z "$ip" ]] && ip="$(getent ahostsv4 "$TARGET" 2>/dev/null | awk '{print $1}' | head -n1)"
    if [[ -z "$ip" && "$TARGET" =~ ^([0-9]{1,3}\.){3}[0-9]{1,3}$ ]]; then ip="$TARGET"; fi
    [[ -z "$ip" ]] && { err "No se pudo resolver la IP de $TARGET"; pause; return; }
    echo "Objetivo: $TARGET"
    echo "IP resuelta: $ip"; echo

    d="$(dir_objetivo)"; base="$d/$(date +%Y%m%d_%H%M%S)_geo_${ip}.txt"
    json1="$(curl -sS --max-time 20 "http://ip-api.com/json/${ip}?fields=status,message,continent,continentCode,country,countryCode,region,regionName,city,district,zip,lat,lon,timezone,offset,currency,isp,org,as,asname,reverse,mobile,proxy,hosting,query" 2>/dev/null)"
    json2="$(curl -sS --max-time 20 "https://ipinfo.io/${ip}/json" 2>/dev/null)"
    who="$(command -v whois >/dev/null 2>&1 && timeout 25 whois "$ip" 2>/dev/null | grep -viE '^%|^#|^$' | head -n 60)"
    rev="$(command -v dig >/dev/null 2>&1 && dig +short -x "$ip" 2>/dev/null)"

    if [[ "$(jval "$json1" status)" == "fail" ]]; then
        err "La API de geolocalizacion respondio: $(jval "$json1" message)"
        pause; return
    fi

    mapa=""
    [[ -n "$(jval "$json1" lat)" ]] && mapa="https://www.google.com/maps?q=$(jval "$json1" lat),$(jval "$json1" lon)"

    salida="$(cat <<EOF
================= DATOS DE GEOLOCALIZACION =================
IP consultada            : $(jval "$json1" query)
Continente               : $(jval "$json1" continent)
Codigo de continente     : $(jval "$json1" continentCode)
Pais                     : $(jval "$json1" country)
Codigo de pais           : $(jval "$json1" countryCode)
Region                   : $(jval "$json1" regionName)
Codigo de region         : $(jval "$json1" region)
Ciudad                   : $(jval "$json1" city)
Distrito                 : $(jval "$json1" district)
Codigo postal            : $(jval "$json1" zip)
Latitud                  : $(jval "$json1" lat)
Longitud                 : $(jval "$json1" lon)
Coordenadas              : $(jval "$json1" lat), $(jval "$json1" lon)
Zona horaria             : $(jval "$json1" timezone)
Desfase UTC (segundos)   : $(jval "$json1" offset)
Moneda                   : $(jval "$json1" currency)
Proveedor de internet    : $(jval "$json1" isp)
Organizacion             : $(jval "$json1" org)
ASN                      : $(jval "$json1" as)
Nombre del ASN           : $(jval "$json1" asname)
DNS inverso              : ${rev:-$(jval "$json1" reverse)}
Es movil                 : $(jval "$json1" mobile)
Es proxy/VPN             : $(jval "$json1" proxy)
Es hosting/datacenter    : $(jval "$json1" hosting)
Mapa                     : ${mapa:- no disponible}
============================================================

============== DATOS SECUNDARIOS (ipinfo.io) ===============
Hostname : $(jval "$json2" hostname)
Ciudad   : $(jval "$json2" city)
Region   : $(jval "$json2" region)
Pais     : $(jval "$json2" country)
Ubicacion: $(jval "$json2" loc)
Organiz. : $(jval "$json2" org)
Zona hor.: $(jval "$json2" timezone)
============================================================

====================== WHOIS ===============================
${who:- (sin datos whois)}
============================================================
EOF
)"
    pedir_guardado "$base" "$salida"
    pause
}

fuzz_rutas(){
    ejecutar "Fuzzing de rutas y directorios" -p 80,443,8080,8443 -sV --script "http-enum,http-userdir-enum,http-backup-finder,http-config-backup,http-git,http-svn-enum,http-frontpage-login,http-default-accounts"
}

# ============================================================================
#                 CONTENIDO EXTRAIDO DE LA PAGINA
# ============================================================================
bajar_pagina_tmp(){
    local f; f="$(mktemp)"
    descargar_html "$f" || { rm -f "$f"; return 1; }
    printf '%s' "$f"
}

x_subdominios(){
    grep -oiE '(href|src|action)="[^"]+"' "$1" 2>/dev/null \
        | sed -E 's/^[^"]*"//; s/"$//' \
        | sed -E 's#^[a-zA-Z][a-zA-Z0-9+.-]*://##; s#^//##; s#/.*##; s#:.*##' \
        | tr 'A-Z' 'a-z' | grep -E '^[a-z0-9.-]+\.[a-z]{2,}$' \
        | grep -vxF "$(printf '%s' "$TARGET" | tr 'A-Z' 'a-z')" | sort -u
}

x_correos(){
    grep -oiE '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}' "$1" 2>/dev/null | sort -u
}

x_telefonos(){
    { grep -oiE 'tel:[^"'"'"' >]+' "$1" 2>/dev/null | sed 's/^tel://i'
      grep -oiE '(\+[0-9]{1,4}[ .-]?)?(\([0-9]{1,4}\)[ .-]?)?[0-9]{2,4}([ .-]?[0-9]{2,4}){2,4}' "$1" 2>/dev/null; } | sort -u
}

x_redes(){
    grep -oiE 'https?://(www\.)?(facebook|instagram|twitter|x|tiktok|linkedin|youtube|pinterest|telegram|whatsapp|github|threads|snapchat)\.[a-z.]+/[^"'"'"' <>]*' "$1" 2>/dev/null | sort -u
}

x_enlaces(){
    grep -oiE 'href="[^"]+"' "$1" 2>/dev/null | sed -E 's/^href="//; s/"$//' | sort -u
}

x_imagenes(){
    { grep -oiE '(src|data-src|srcset|poster)="[^"]+"' "$1" 2>/dev/null | sed -E 's/^[^"]*"//; s/"$//'
      grep -oiE 'url\(([^)]+)\)' "$1" 2>/dev/null | sed -E "s/^url\(//; s/\)$//; s/^[\"']//; s/[\"']$//"; } \
      | grep -viE '^data:' | sort -u
}

x_videos(){
    { grep -oiE '<(video|audio|source|iframe|embed|object)[^>]*>' "$1" 2>/dev/null
      grep -oiE '(https?://[^"'"'"' <>]+\.(mp4|webm|ogg|m3u8|mp3|wav|avi|mov|mkv))' "$1" 2>/dev/null; } | sort -u
}

x_formularios(){
    { grep -oiE '<form[^>]*>' "$1" 2>/dev/null
      grep -oiE '<(input|select|textarea|button)[^>]*>' "$1" 2>/dev/null; }
}

x_scripts(){
    { grep -oiE '<script[^>]*>' "$1" 2>/dev/null
      echo "--- bloques inline: $(grep -oiE '<script[^>]*>' "$1" | wc -l) ---"
      grep -oiE ' on[a-z]+="[^"]*"' "$1" 2>/dev/null; }
}

x_meta(){
    grep -oiE '<meta[^>]*>' "$1" 2>/dev/null
}

x_texto(){
    sed -e 's/<script[^>]*>.*<\/script>//g' -e 's/<style[^>]*>.*<\/style>//g' -e 's/<[^>]*>//g' "$1" 2>/dev/null | grep -v '^[[:space:]]*$'
}

contenido_generico(){
    local titulo="$1" nombre="$2" funcion="$3" d base tmp salida
    d="$(dir_objetivo)"; base="$d/$(date +%Y%m%d_%H%M%S)_${nombre}.txt"
    cabecera; barra "$titulo"
    echo "URL: $(url_de)"; echo
    tmp="$(bajar_pagina_tmp)" || { err "No se pudo descargar la pagina."; pause; return; }
    salida="$("$funcion" "$tmp")"
    rm -f "$tmp"
    [[ -z "$salida" ]] && salida="(no se encontro nada)"
    pedir_guardado "$base" "$salida"
    pause
}

contenido_subdominios(){ contenido_generico "SUBDOMINIOS REFERENCIADOS EN LA PAGINA" "subdominios_pagina" x_subdominios; }
contenido_correos(){     contenido_generico "CORREOS ENCONTRADOS EN LA PAGINA"      "correos_pagina"     x_correos; }
contenido_telefonos(){   contenido_generico "TELEFONOS ENCONTRADOS EN LA PAGINA"    "telefonos_pagina"   x_telefonos; }
contenido_redes(){       contenido_generico "REDES SOCIALES ENLAZADAS"              "redes_pagina"       x_redes; }
contenido_enlaces(){     contenido_generico "TODOS LOS ENLACES"                     "enlaces_pagina"     x_enlaces; }
contenido_imagenes(){    contenido_generico "TODAS LAS IMAGENES"                    "imagenes_pagina"    x_imagenes; }
contenido_videos(){      contenido_generico "VIDEOS Y MULTIMEDIA"                   "videos_pagina"      x_videos; }
contenido_formularios(){ contenido_generico "FORMULARIOS Y CAMPOS"                  "formularios_pagina" x_formularios; }
contenido_scripts(){     contenido_generico "SCRIPTS E IF RAMES"                    "scripts_pagina"     x_scripts; }
contenido_meta(){        contenido_generico "META ETIQUETAS COMPLETAS"              "meta_pagina"        x_meta; }
contenido_texto(){       contenido_generico "TEXTO VISIBLE COMPLETO"                "texto_pagina"       x_texto; }

contenido_informe(){
    local d base tmp salida
    d="$(dir_objetivo)"; base="$d/$(date +%Y%m%d_%H%M%S)_informe_contenido.txt"
    cabecera; barra "INFORME COMPLETO DEL CONTENIDO"
    echo "URL: $(url_de)"; echo
    tmp="$(bajar_pagina_tmp)" || { err "No se pudo descargar la pagina."; pause; return; }
    salida="$(
        echo "=========== SUBDOMINIOS ==========="; x_subdominios "$tmp"
        echo; echo "=========== CORREOS ==========="; x_correos "$tmp"
        echo; echo "=========== TELEFONOS ==========="; x_telefonos "$tmp"
        echo; echo "=========== REDES SOCIALES ==========="; x_redes "$tmp"
        echo; echo "=========== ENLACES ==========="; x_enlaces "$tmp"
        echo; echo "=========== IMAGENES ==========="; x_imagenes "$tmp"
        echo; echo "=========== VIDEOS Y MULTIMEDIA ==========="; x_videos "$tmp"
        echo; echo "=========== FORMULARIOS ==========="; x_formularios "$tmp"
        echo; echo "=========== SCRIPTS ==========="; x_scripts "$tmp"
        echo; echo "=========== META ETIQUETAS ==========="; x_meta "$tmp"
        echo; echo "=========== TEXTO VISIBLE ==========="; x_texto "$tmp"
    )"
    rm -f "$tmp"
    pedir_guardado "$base" "$salida"
    pause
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
        --script-args "http-fetch.destination=$(dir_objetivo),http-fetch.maxfiles=500,http-fetch.delay=1"
}

registros_dns(){
    local d base salida
    cabecera; barra "REGISTROS MX TXT SPF DMARC NS SOA"
    command -v dig >/dev/null 2>&1 || { err "Falta dig"; pause; return; }
    d="$(dir_objetivo)"; base="$d/$(date +%Y%m%d_%H%M%S)_dns.txt"
    salida="$({ echo "== MX =="; dig +short MX "$TARGET"; echo; echo "== TXT =="; dig +short TXT "$TARGET"
      echo; echo "== SPF =="; dig +short TXT "$TARGET" | grep -i spf
      echo; echo "== DMARC =="; dig +short TXT "_dmarc.$TARGET"
      echo; echo "== NS =="; dig +short NS "$TARGET"
      echo; echo "== SOA =="; dig +short SOA "$TARGET"; } 2>&1)"
    pedir_guardado "$base" "$salida"
    pause
}

subdominios_scan(){
    local d base subs c; local -a arr=()
    [[ -z "$TARGET" ]] && { err "Fija un dominio"; pause; return; }
    d="$(dir_objetivo)"; base="$d/$(date +%Y%m%d_%H%M%S)_subdominios"
    cabecera; barra "SUBDOMINIOS + ESCANEO"
    read -rp "${G}Continuar sobre ${TARGET}? [S/n]: ${N}" c
    [[ "${c,,}" == "n" ]] && return
    nmap -p 53 --script dns-brute --script-args dns-brute.threads=30 -oN "${base}.nmap" -oG "${base}.gnmap" "$TARGET" 2>&1 | tee "${base}.log"
    subs="$(grep -oE '([A-Za-z0-9_-]+\.)+[A-Za-z]{2,}' "${base}.log" | sort -u)"
    [[ -z "$subs" ]] && { warn "Sin subdominios"; pause; return; }
    printf '%s\n' "$subs" > "${base}_hosts.txt"
    echo; ok "Encontrados:"; printf '%s\n' "$subs"; echo
    read -rp "${G}Escanear ahora? [S/n]: ${N}" c
    [[ "${c,,}" == "n" ]] && { pause; return; }
    read -r -a arr <<< "$(printf '%s' "$subs" | tr '\n' ' ')"
    ejecutar "Escaneo de subdominios" -sS --top-ports 200 --open "${arr[@]}"
}

metadata_cloud(){
    local salida
    cabecera; barra "METADATA CLOUD (desde este host)"
    salida="$({ echo "${Y}AWS / generico${N}"
      curl -sS --max-time 6 "http://169.254.169.254/latest/meta-data/" 2>&1 || echo "  (sin respuesta)"
      echo; echo "${Y}Credenciales IAM${N}"
      curl -sS --max-time 6 "http://169.254.169.254/latest/meta-data/iam/security-credentials/" 2>&1 || echo "  (sin respuesta)"; } 2>&1)"
    pedir_guardado "$(dir_objetivo)/$(date +%Y%m%d_%H%M%S)_metadata.txt" "$salida"
    pause
}

metadata_azure(){
    local salida
    cabecera; barra "METADATA AZURE / GCP"
    salida="$({ echo "${Y}Azure${N}"
      curl -sS --max-time 6 -H "Metadata: true" \
        "http://169.254.169.254/metadata/instance?api-version=2021-02-01" 2>&1 || echo "  (sin respuesta)"
      echo; echo "${Y}GCP${N}"
      curl -sS --max-time 6 -H "Metadata-Flavor: Google" \
        "http://169.254.169.254/computeMetadata/v1/" 2>&1 || echo "  (sin respuesta)"; } 2>&1)"
    pedir_guardado "$(dir_objetivo)/$(date +%Y%m%d_%H%M%S)_metadata_azure_gcp.txt" "$salida"
    pause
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
#                        MENU (2 columnas)
# ============================================================================
OPC=(
"#OBJETIVO Y ARCHIVOS"
"1|Objetivo"
"2|Lista"
"3|Archivos"
"4|Ultimo"
"5|Abrir dir"
"6|Guardado auto"
"#WEB / PAGINA"
"7|Que es"
"8|Codigo"
"9|Cabeceras"
"10|Certificado SSL"
"11|Navegador"
"12|Bajar web"
"13|Tecnologias"
"14|IP real CDN"
"15|Geolocalizacion"
"16|Fuzz rutas"
"#CONTENIDO DE LA PAGINA"
"17|Subdominios pagina"
"18|Correos pagina"
"19|Telefonos pagina"
"20|Redes sociales"
"21|Enlaces"
"22|Imagenes"
"23|Videos multimedia"
"24|Formularios"
"25|Scripts iframes"
"26|Meta etiquetas"
"27|Texto visible"
"28|Informe contenido"
"#DESCUBRIMIENTO"
"29|Hosts vivos"
"30|Traceroute"
"31|ARP LAN"
"#PUERTOS"
"32|Rapido top 100"
"33|Top 1000"
"34|TCP completo"
"35|UDP top 100"
"36|TCP y UDP completo"
"37|TCP connect"
"38|Puertos concretos"
"39|Rango de puertos"
"40|ACK firewall"
"#DETECCION"
"41|Versiones"
"42|Sistema operativo"
"43|Agresivo completo"
"44|Banner grabbing"
"45|Detectar honeypot"
"#VULNERABILIDADES"
"46|Vulns generales"
"47|Script NSE libre"
"48|Vulns SMB"
"49|BlueKeep"
"50|Vulns SSL TLS"
"51|Detectar WAF"
"52|Vulns HTTP"
"53|Vulns bases de datos"
"54|CVE por servicio"
"#RECOLECCION"
"55|Correos NSE"
"56|Descargar archivos"
"57|Rutas ocultas"
"58|Config y backups"
"59|Robots y sitemap"
"60|WordPress"
"61|Joomla Drupal"
"62|Git y SVN"
"#SERVICIOS"
"63|SMB shares"
"64|FTP anonimo"
"65|SSH info"
"66|SMTP"
"67|IMAP POP3"
"#BASES DE DATOS"
"68|MySQL"
"69|MSSQL"
"70|PostgreSQL"
"71|Oracle"
"72|MongoDB"
"73|Redis"
"74|Elasticsearch"
"75|CouchDB"
"76|Memcached"
"77|Cassandra"
"78|Couchbase"
"79|Neo4j"
"80|ArangoDB"
"81|InfluxDB"
"#SERVICIOS VARIOS"
"82|LDAP Kerberos"
"83|RDP"
"84|VNC"
"85|Telnet WinRM"
"86|Docker API"
"87|Kubernetes etcd"
"88|Jenkins GitLab"
"89|Paneles admin BD"
"90|Impresoras"
"91|Camaras RTSP"
"92|VMware Proxmox"
"93|NAS Synology"
"94|NFS rsync"
"95|SNMP"
"96|NTP TFTP DHCP"
"#VPN VOIP"
"97|VPN"
"98|VoIP SIP"
"99|MQTT XMPP AMQP"
"100|Kafka Zookeeper"
"101|Puertos admin"
"#DOMINIOS DNS"
"102|Puertos web dominio"
"103|Info DNS"
"104|MX TXT SPF DMARC"
"105|WHOIS"
"106|DNS reverso"
"107|Subdominios y escaneo"
"108|Zona DNS"
"#CLOUD"
"109|Cloud completo"
"110|Cloud agresivo"
"111|Puertos cloud"
"112|Metadata AWS"
"113|Metadata Azure GCP"
"114|CIDR y rangos"
"#ESPECIAL"
"115|Sigiloso IDS"
"116|Spoof MAC"
"117|Decoys"
"118|Fragmentacion"
"119|IPv6"
"120|Custom"
"121|Modo bestia"
"122|Evasion maxima"
"123|Sin DNS"
"124|Puerto origen"
"#UTILIDADES"
"125|Interfaces"
"126|Version"
"127|Ayuda script"
"128|Listar scripts"
"129|Update NSE"
"0|Salir"
)

mostrar_menu(){
    local i=0 n=${#OPC[@]} e line cnt num txt
    while (( i < n )); do
        e="${OPC[$i]}"
        if [[ "$e" == \#* ]]; then
            (( i > 0 )) && printf '\n'
            printf '%s\n' "${R}--- ${e#\#} ---${N}"
            ((i++)); continue
        fi
        line=""; cnt=0
        while (( cnt < 2 )) && (( i < n )) && [[ "${OPC[$i]}" != \#* ]]; do
            num="${OPC[$i]%%|*}"; txt="${OPC[$i]#*|}"
            line+="$(printf ' %s%3s)%s %-26s' "${G}" "$num" "${N}" "$txt")"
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
         6) toggle_guardado ;;
         7) ver_pagina ;;
         8) ver_codigo ;;
         9) ver_cabeceras ;;
        10) ver_cert ;;
        11) abrir_navegador ;;
        12) descargar_pagina ;;
        13) tecnologias ;;
        14) ip_real ;;
        15) geo_localizar ;;
        16) fuzz_rutas ;;
        17) contenido_subdominios ;;
        18) contenido_correos ;;
        19) contenido_telefonos ;;
        20) contenido_redes ;;
        21) contenido_enlaces ;;
        22) contenido_imagenes ;;
        23) contenido_videos ;;
        24) contenido_formularios ;;
        25) contenido_scripts ;;
        26) contenido_meta ;;
        27) contenido_texto ;;
        28) contenido_informe ;;
        29) ejecutar "Hosts vivos" -sn ;;
        30) ejecutar "Traceroute" -sn --traceroute ;;
        31) ejecutar "ARP scan LAN" -PR -sn ;;
        32) ejecutar "Rapido top 100" -sS -F --open ;;
        33) ejecutar "Top 1000 SYN" -sS --top-ports 1000 --open ;;
        34) ejecutar "TCP completo" -sS -p- --open ;;
        35) ejecutar "UDP top 100" -sU --top-ports 100 ;;
        36) ejecutar "TCP y UDP todos los puertos" -sS -sU -p- --open ;;
        37) ejecutar "TCP connect" -sT --open ;;
        38) puertos_concretos ;;
        39) rango_puertos ;;
        40) ejecutar "ACK firewall" -sA ;;
        41) ejecutar "Servicios y versiones" -sV --open ;;
        42) ejecutar "Deteccion SO" -O --osscan-guess ;;
        43) ejecutar "Agresivo completo" -A ;;
        44) ejecutar "Banner grabbing" -sV --script banner ;;
        45) ejecutar "Detectar honeypot" -p 80,443 --script http-honeypot-detect ;;
        46) ejecutar "Vulns generales" -sV --script vuln ;;
        47) scripts_libre ;;
        48) ejecutar "Vulns SMB" -p 139,445 -sV --script "smb-vuln-*,smb-os-discovery,smb-enum-shares,smb-enum-users" ;;
        49) ejecutar "BlueKeep" -p 3389 --script rdp-vuln-ms12-020 ;;
        50) ejecutar "Vulns SSL TLS" -p 443,8443 -sV --script "ssl-heartbleed,ssl-poodle,ssl-ccs-injection,ssl-dh-params,ssl-cert,ssl-enum-ciphers" ;;
        51) ejecutar "Detectar WAF" -p 80,443 -sV --script "http-waf-detect,http-waf-fingerprint" ;;
        52) ejecutar "Vulns HTTP" -p 80,443,8080 -sV --script "http-vuln-*" ;;
        53) ejecutar "Vulns bases de datos" -p 3306,1433,5432,1521,27017,6379,5984,9042,11211,8091 -sV --script "mysql-brute,ms-sql-brute,pgsql-brute,oracle-brute,mongodb-brute,redis-brute,couchdb-brute,cassandra-brute,memcached-info,http-title" ;;
        54) ejecutar "CVE por servicio" -sV --script vulners ;;
        55) ejecutar "Correos enlaces tels" -p 80,443,8080 -sV --script http-grep --script-args "http-grep.builtins=email,url,ip,phone" ;;
        56) descargar_loot ;;
        57) ejecutar "Rutas ocultas" -p 80,443,8080 -sV --script "http-enum,http-userdir-enum,http-backup-finder,http-config-backup,http-frontpage-login,http-default-accounts" ;;
        58) ejecutar "Config y backups expuestos" -p 80,443 -sV --script "http-config-backup,http-backup-finder,http-git,http-svn-enum,http-svn-info" ;;
        59) ejecutar "Robots y sitemap" -p 80,443 -sV --script "http-robots.txt,http-sitemap-generator" ;;
        60) ejecutar "WordPress" -p 80,443 -sV --script "http-wordpress-enum,http-wordpress-users" ;;
        61) ejecutar "Joomla Drupal" -p 80,443 -sV --script "http-joomla-brute,http-drupal-enum" ;;
        62) ejecutar "Git SVN" -p 80,443 -sV --script "http-git,http-svn-enum,http-svn-info" ;;
        63) ejecutar "SMB shares" -p 139,445 -sV --script "smb-enum-shares,smb-enum-users,smb-os-discovery,smb-security-mode,smb2-security-mode" ;;
        64) ejecutar "FTP anonimo" -p 21 -sV --script "ftp-anon,ftp-syst,ftp-vsftpd-backdoor,ftp-proftpd-backdoor" ;;
        65) ejecutar "SSH info" -p 22 -sV --script "ssh-hostkey,ssh-auth-methods,ssh2-enum-algos" ;;
        66) ejecutar "SMTP" -p 25,465,587 -sV --script "smtp-commands,smtp-enum-users,smtp-open-relay" ;;
        67) ejecutar "IMAP POP3" -p 110,143,993,995 -sV --script "imap-capabilities,pop3-capabilities" ;;
        68) ejecutar "MySQL" -p 3306 -sV --script "mysql-info,mysql-databases,mysql-users,mysql-variables,mysql-brute" ;;
        69) ejecutar "MSSQL" -p 1433 -sV --script "ms-sql-info,ms-sql-config,ms-sql-ntlm-info,ms-sql-brute" ;;
        70) ejecutar "PostgreSQL" -p 5432 -sV --script "pgsql-brute" ;;
        71) ejecutar "Oracle" -p 1521,1522 -sV --script "oracle-tns-version,oracle-brute" ;;
        72) ejecutar "MongoDB" -p 27017 -sV --script "mongodb-info,mongodb-databases,mongodb-brute" ;;
        73) ejecutar "Redis" -p 6379 -sV --script "redis-info,redis-brute" ;;
        74) ejecutar "Elasticsearch" -p 9200,9300 -sV --script "http-title,http-headers" ;;
        75) ejecutar "CouchDB" -p 5984 -sV --script "couchdb-databases,couchdb-stats,couchdb-brute" ;;
        76) ejecutar "Memcached" -p 11211 -sV --script "memcached-info" ;;
        77) ejecutar "Cassandra" -p 9042,9160 -sV --script "cassandra-info,cassandra-brute" ;;
        78) ejecutar "Couchbase" -p 8091,8092 -sV --script "http-title,http-headers" ;;
        79) ejecutar "Neo4j" -p 7474,7687 -sV --script "http-title,http-headers" ;;
        80) ejecutar "ArangoDB" -p 8529 -sV --script "http-title,http-headers" ;;
        81) ejecutar "InfluxDB" -p 8086 -sV --script "http-title,http-headers" ;;
        82) ejecutar "LDAP Kerberos" -p 88,389,636,3268 -sV --script "ldap-rootdse,ldap-search,krb5-enum-users" ;;
        83) ejecutar "RDP" -p 3389 -sV --script "rdp-enum-encryption,rdp-ntlm-info" ;;
        84) ejecutar "VNC" -p 5900,5901,5800 -sV --script "vnc-info,vnc-title,realvnc-auth-bypass" ;;
        85) ejecutar "Telnet WinRM" -p 23,5985,5986 -sV --script "telnet-ntlm-info,http-title" ;;
        86) ejecutar "Docker API" -p 2375,2376 -sV --script "http-title,http-headers" ;;
        87) ejecutar "Kubernetes etcd" -p 6443,10250,10255,2379 -sV --script "http-title,http-headers" ;;
        88) ejecutar "Jenkins GitLab" -p 8080,8443,8009 -sV --script "http-title,http-headers,http-enum" ;;
        89) ejecutar "Paneles admin y BD" -p 80,443,8080,8081,8443,9090,10000 -sV --script "http-enum,http-default-accounts,http-frontpage-login,http-title" ;;
        90) ejecutar "Impresoras" -p 515,631,9100 -sV --script "http-title" ;;
        91) ejecutar "Camaras RTSP" -p 554,8554,8000,8080 -sV --script "rtsp-methods,http-title" ;;
        92) ejecutar "VMware Proxmox" -p 443,902,8333,8006 -sV --script "http-title,ssl-cert" ;;
        93) ejecutar "NAS Synology" -p 5000,5001,8080,443 -sV --script "http-title,http-headers" ;;
        94) ejecutar "NFS rsync" -p 111,2049,873 -sV --script "nfs-ls,nfs-showmount,nfs-statfs,rsync-list-modules" ;;
        95) ejecutar "SNMP" -sU -p 161 -sV --script "snmp-info,snmp-sysdescr,snmp-interfaces" ;;
        96) ejecutar "NTP TFTP DHCP" -sU -p 123,69,67 -sV --script "ntp-monlist,tftp-enum" ;;
        97) ejecutar "VPN" -sU -p 500,1194,1701,1723,4500,51820 -sV ;;
        98) ejecutar "VoIP SIP" -sU -p 5060,5061 -sV --script "sip-methods,sip-enum-users" ;;
        99) ejecutar "MQTT XMPP AMQP" -p 1883,5222,5672,8883 -sV ;;
       100) ejecutar "Kafka Zookeeper" -p 2181,9092 -sV ;;
       101) ejecutar "Puertos de administracion" -p 22,23,80,443,445,3389,5900,5985,8080,8443,10000 -sV --open ;;
       102) ejecutar "Puertos web dominio" -sS -p 21,22,25,53,80,110,143,443,445,3306,3389,8080 -sV ;;
       103) ejecutar "Info DNS" -sU -p 53 --script "dns-nsid,dns-recursion" ;;
       104) registros_dns ;;
       105) ejecutar "WHOIS" -sn --script "whois-domain,whois-ip" ;;
       106) ejecutar "DNS reverso" -sL -R ;;
       107) subdominios_scan ;;
       108) ejecutar "Zona DNS" -p 53 --script dns-zone-transfer ;;
       109) ejecutar "Cloud completo" -sS -sU -p- -sV --open ;;
       110) ejecutar "Cloud agresivo" -sS -p- -A ;;
       111) ejecutar "Puertos cloud" -p 22,80,443,2375,2376,3306,3389,5432,5985,6379,6443,8080,9200,10250,27017 -sV ;;
       112) metadata_cloud ;;
       113) metadata_azure ;;
       114) ejecutar "CIDR y rangos" -sS --top-ports 200 --open ;;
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
       127) limpiar; logo; read -rp "${Y}Script: ${N}" s; [[ -n "$s" ]] && nmap --script-help "$s" | head -n 80; pause ;;
       128) limpiar; logo; ls /usr/share/nmap/scripts 2>/dev/null; pause ;;
       129) limpiar; logo; nmap --script-updatedb; pause ;;
         0) limpiar; ok "Hasta luego."; exit 0 ;;
         *) warn "Opcion no valida"; sleep 1 ;;
    esac
done