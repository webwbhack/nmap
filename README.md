# nmap

![Bash](https://img.shields.io/badge/bash-5.x-1f425f?logo=gnubash&logoColor=white)
![Kali](https://img.shields.io/badge/Kali-Linux-557C94?logo=kalilinux&logoColor=white)
![nmap](https://img.shields.io/badge/nmap-7.x-red)
![Plataforma](https://img.shields.io/badge/plataforma-Debian%20%2F%20Kali-orange)
![Licencia](https://img.shields.io/badge/licencia-MIT-green)

Escáner todo en uno construido sobre `nmap`, pensado para Kali Linux. Menú de 2 columnas que ejecuta el escaneo en el momento: reconocimiento, puertos, servicios, versiones, vulnerabilidades, recolección web, dominios y DNS, cloud (AWS/VPS/Azure/GCP), bases de datos, contenedores, paneles de administración, cámaras IP e IoT.

**Autor y programador: webwbhack**

---

## Índice

- [Características](#características)
- [Requisitos](#requisitos)
- [Instalación](#instalación)
- [Uso rápido](#uso-rápido)
- [Referencia del menú](#referencia-del-menú)
- [Estructura de salida](#estructura-de-salida)
- [Cómo funciona](#cómo-funciona)
- [Solución de problemas](#solución-de-problemas)
- [Aviso legal](#aviso-legal)
- [Contribuir](#contribuir)
- [Licencia](#licencia)

---

## Características

- **129 acciones** organizadas por categoría y ejecutadas al elegir el número, sin pasos intermedios.
- Escaneo forzado con `-Pn`: detecta hosts que bloquean ICMP, sitios detrás de CDN y objetivos en redes privadas.
- Reintentos, timeouts amplios y user-agent de navegador en los scripts NSE para reducir bloqueos.
- Toda la información en pantalla: salida en vivo, resumen de puertos abiertos e informe completo al terminar.
- Cada objetivo con su propia carpeta `objetivos/<objetivo>/` para no mezclar resultados.
- Descarga de archivos, fotos y vídeos a la carpeta del objetivo.
- Extracción de correos, enlaces, IPs y teléfonos de las páginas.
- Detección de IP real detrás de CDN mediante DNS, certificado y cabeceras.
- Fuzzing de rutas, directorios, configuraciones y backups expuestos.
- Bases de datos con fuerza bruta: MySQL, MSSQL, PostgreSQL, Oracle, MongoDB, Redis, CouchDB, Cassandra, Memcached.
- Detección de CVEs por servicio con NSE.
- Evasión: fragmentación, decoys, spoof MAC, puerto origen, modo sigiloso.
- Sin escrituras fuera de la carpeta del script.

## Requisitos

- Kali Linux o cualquier Debian con `nmap`.
- Paquetes: `nmap`, `curl`, `openssl`, `dnsutils`.
- Permisos de root (el script se auto-eleva con `sudo`).

```bash
sudo apt update
sudo apt install -y nmap curl openssl dnsutils
git clone https://github.com/webwbhack/nmap.git
cd nmap
chmod +x nmap.sh
sudo ./nmap.sh
