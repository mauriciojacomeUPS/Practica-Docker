#!/usr/bin/env bash
set -Eeuo pipefail
mkdir -p evidencias
export LC_ALL=C
label="laboratorio.docker.i=ci"
run(){ printf '\n$'; printf ' %q' "$@"; printf '\n'; "$@"; }
expected_dns_failure(){ if run "$@"; then echo "ERROR: se esperaba un fallo DNS"; return 1; else echo "Fallo DNS esperado: revisar salida anterior."; fi; }
section(){ printf '\n=== Ejercicio %s: %s ===\n' "$1" "$2"; }
cleanup(){ docker ps -aq --filter "label=$label" | xargs -r docker rm -f; docker network ls -q --filter "label=$label" | xargs -r docker network rm; }
trap cleanup EXIT
{
section 1 'Cuotas y reinicio'
run docker version
run docker run -d --name almacen-cache --label "$label" --memory=128m --cpus=0.5 --restart=unless-stopped redis:alpine
run docker ps --filter name=almacen-cache
run docker inspect -f '{{.Name}} Estado={{.State.Status}} Memoria={{.HostConfig.Memory}} NanoCPUs={{.HostConfig.NanoCpus}} Reinicio={{.HostConfig.RestartPolicy.Name}}' almacen-cache
} 2>&1 | tee evidencias/01.txt
{
section 2 'Monitoreo'
run docker run -d --name pulso-sistema --label "$label" alpine sh -c 'while true; do date; sleep 3; done'
sleep 15
run docker stats --no-stream pulso-sistema
run docker top pulso-sistema
run docker logs --tail 5 pulso-sistema
} 2>&1 | tee evidencias/02.txt
{
section 3 'Ciclo de vida'
run docker pause pulso-sistema
run docker ps --filter name=pulso-sistema
run docker unpause pulso-sistema
run docker ps --filter name=pulso-sistema
run docker stop pulso-sistema
run docker rm pulso-sistema
run docker system df
run docker container prune -f --filter "label=$label"
} 2>&1 | tee evidencias/03.txt
{
section 4 'Redes bridge'
run docker network create --driver bridge --label "$label" red-frontal
run docker network create --driver bridge --label "$label" red-interna
run docker network ls
run docker network inspect red-frontal red-interna
} 2>&1 | tee evidencias/04.txt
{
section 5 'Puertos'
run docker run -d --name bd-redis --label "$label" --network red-interna redis:alpine
run docker run -d --name web-publica --label "$label" --network red-frontal -p 8080:80 nginx:alpine
run docker ps
run docker port web-publica
run docker port bd-redis
run docker inspect -f '{{json .NetworkSettings.Ports}}' bd-redis
run curl -fsSI --retry 5 --retry-connrefused http://localhost:8080/
} 2>&1 | tee evidencias/05.txt
{
section 6 'Aislamiento DNS'
expected_dns_failure docker exec web-publica nslookup bd-redis 127.0.0.11
run docker run --rm --network red-interna alpine nslookup bd-redis 127.0.0.11
} 2>&1 | tee evidencias/06.txt
{
section 7 'Alias'
run docker network connect --alias cache-compartida red-interna web-publica
run docker network inspect -f '{{range .Containers}}{{.Name}} {{.IPv4Address}}{{println}}{{end}}' red-interna
run docker run --rm --network red-interna alpine nslookup cache-compartida 127.0.0.11
run docker network disconnect red-interna web-publica
expected_dns_failure docker run --rm --network red-interna alpine nslookup cache-compartida 127.0.0.11
} 2>&1 | tee evidencias/07.txt
{
section 8 'Copia de archivos'
run docker run -d --name inspector-app --label "$label" --network red-frontal alpine sleep 1800
printf 'Laboratorio Docker I - UPS\n' > evidencias/nota-lab.txt
run docker cp evidencias/nota-lab.txt inspector-app:/tmp/nota-lab.txt
run docker exec inspector-app sh -c 'cat /tmp/nota-lab.txt > /tmp/salida-lab.txt; date >> /tmp/salida-lab.txt'
run docker cp inspector-app:/tmp/salida-lab.txt evidencias/salida-lab.txt
run cat evidencias/salida-lab.txt
run docker inspect -f '{{.Name}} {{.State.Status}} {{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' inspector-app
} 2>&1 | tee evidencias/08.txt
{
section 9 'None y host'
run uname -s
run docker info --format '{{.OperatingSystem}}'
run docker run --rm --network none alpine ip addr
run docker run --rm --network host alpine ip addr
} 2>&1 | tee evidencias/09.txt
{
section 10 'Namespace compartido'
run docker run -d --name servicio-objetivo --label "$label" --network red-frontal alpine sleep 300
run docker inspect -f '{{.Name}} {{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' servicio-objetivo
run docker run --rm --network container:servicio-objetivo alpine sh -c 'ip addr; ip route; wget -O - http://web-publica/'
run docker rm -f almacen-cache bd-redis web-publica inspector-app servicio-objetivo
run docker network rm red-frontal red-interna
run docker ps -a
run docker network ls
} 2>&1 | tee evidencias/10.txt
