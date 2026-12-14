# Informe técnico: Laboratorio Docker I

**Universidad Politécnica Salesiana — Ingeniería en Ciencias de la Computación**  
**Asignatura:** Sistemas Distribuidos  
**Estudiante:** Mauricio Jácome  
**Docente:** J. Proaño — 2026

> **Ejecución exitosa verificada en Ubuntu 26.04.1 LTS / Docker Engine 29.4.2**, el 11 de diciembre de 2026. [GitHub Actions #1](https://github.com/mauriciojacomeUPS/Practica-Docker/actions/runs/48894784672).

## Introducción y objetivos

Aplicar Docker para desplegar, supervisar, configurar y eliminar contenedores y redes. Se utilizan Redis, Nginx y Alpine, controlando recursos, conectividad, archivos y espacios de nombres. La solución incluye scripts para Windows/PowerShell y Linux/Bash.

## Desarrollo

### 1. Cuotas de recursos y reinicio

```powershell
docker run -d --name almacen-cache --memory=128m --cpus=0.5 --restart=unless-stopped redis:alpine
docker ps --filter name=almacen-cache
docker inspect -f '{{.HostConfig.Memory}} {{.HostConfig.NanoCpus}} {{.HostConfig.RestartPolicy.Name}} {{.State.Status}}' almacen-cache
```

Resultado esperado: memoria 134217728 bytes, NanoCpus 500000000, política unless-stopped y estado running.

**Resultado obtenido (Linux):** Memoria 134217728 bytes; NanoCPUs 500000000; Reinicio=unless-stopped; Estado=running.

### 2. Monitoreo

```powershell
docker run -d --name pulso-sistema alpine sh -c 'while true; do date; sleep 3; done'
docker stats --no-stream pulso-sistema
docker top pulso-sistema
docker logs --tail 5 pulso-sistema
```

Esperar al menos 15 segundos. Resultado esperado: consumo instantáneo, procesos internos y cinco líneas de fecha y hora. Las mediciones deben obtenerse durante la ejecución.

**Resultado obtenido (Linux):** CPU 0.00%, memoria 908 KiB / 15.33 GiB, dos PIDS. Logs: 23:05:29, 23:05:32, 23:05:35, 23:05:38 y 23:05:41 UTC; procesos sh y sleep.

### 3. Ciclo de vida y limpieza

```powershell
docker pause pulso-sistema
docker unpause pulso-sistema
docker stop pulso-sistema
docker rm pulso-sistema
docker system df
docker container prune
```

Resultado esperado: el contenedor pasa por pausa, ejecución y detención hasta ser eliminado. La limpieza de contenedores detenidos no elimina imágenes ni redes. Los scripts utilizan un filtro por etiqueta para proteger recursos externos.

**Resultado obtenido (Linux):** Pausa, reanudación, detención y eliminación confirmadas; el prune filtrado recuperó 0 B.

### 4. Redes bridge aisladas

```powershell
docker network create --driver bridge red-frontal
docker network create --driver bridge red-interna
docker network ls
docker network inspect red-frontal red-interna
```

Resultado esperado: ambas redes bridge tienen subredes asignadas y la sección Containers está vacía inicialmente.

**Resultado obtenido (Linux):** red-frontal 172.18.0.0/16 y red-interna 172.19.0.0/16; ambas bridge con Containers: {}.

### 5. Despliegue segmentado y publicación de puertos

```powershell
docker run -d --name bd-redis --network red-interna redis:alpine
docker run -d --name web-publica --network red-frontal -p 8080:80 nginx:alpine
docker port web-publica
docker port bd-redis
curl.exe -I http://localhost:8080/
```

Resultado esperado: Nginx responde en localhost:8080 y Redis no publica puertos al host. En Linux se utiliza curl.

**Resultado obtenido (Linux):** Nginx: HTTP/1.1 200 OK y puerto 8080. Redis: {"6379/tcp":null}.

### 6. DNS interno y aislamiento

```powershell
docker exec web-publica nslookup bd-redis 127.0.0.11
docker run --rm --network red-interna alpine nslookup bd-redis 127.0.0.11
```

Resultado esperado: resolución fallida desde red-frontal y exitosa desde red-interna.

**Resultado obtenido (Linux):** Desde web-publica: SERVFAIL; desde red-interna: bd-redis 172.19.0.2.

### 7. Conexión dinámica y alias

```powershell
docker network connect --alias cache-compartida red-interna web-publica
docker run --rm --network red-interna alpine nslookup cache-compartida 127.0.0.11
docker network disconnect red-interna web-publica
docker run --rm --network red-interna alpine nslookup cache-compartida 127.0.0.11
```

Resultado esperado: el alias resuelve a la IP de web-publica en red-interna hasta que se desconecta.

**Resultado obtenido (Linux):** cache-compartida resolvió 172.19.0.3 y dejó de resolver después de desconectar.

### 8. Copia de archivos e inspección

```powershell
docker run -d --name inspector-app --network red-frontal alpine sleep 1800
Set-Content nota-lab.txt 'Laboratorio Docker I'
docker cp nota-lab.txt inspector-app:/tmp/nota-lab.txt
docker exec inspector-app sh -c 'cat /tmp/nota-lab.txt > /tmp/salida-lab.txt; date >> /tmp/salida-lab.txt'
docker cp inspector-app:/tmp/salida-lab.txt salida-lab.txt
docker inspect -f '{{.Name}} {{.State.Status}} {{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' inspector-app
```

Resultado esperado: archivo recuperado con texto y fecha, nombre /inspector-app, estado running y dirección IP asignada en red-frontal.

**Resultado obtenido (Linux):** /inspector-app running 172.18.0.3; archivo de salida con texto y fecha real.

### 9. Modos none y host

```powershell
docker run --rm --network none alpine ip addr
docker run --rm --network host alpine ip addr
docker info --format '{{.OperatingSystem}}'
```

Resultado esperado: solo lo en none; interfaces del entorno anfitrión en host. Debe indicarse si se usa Linux nativo o Docker Desktop, donde existen limitaciones y requisitos de habilitación.

**Resultado obtenido (Linux):** Ubuntu 26.04.1 LTS. none: lo; host: lo, enp39s0, docker0 y otras interfaces.

### 10. Namespace compartido y limpieza final

```powershell
docker run -d --name servicio-objetivo --network red-frontal alpine sleep 300
docker run --rm --network container:servicio-objetivo alpine sh -c 'ip addr; ip route; wget -O - http://web-publica/'
docker rm -f almacen-cache bd-redis web-publica inspector-app servicio-objetivo
docker network rm red-frontal red-interna
docker ps -a
docker network ls
```

Resultado esperado: el auxiliar comparte la configuración de red del objetivo y accede a Nginx; tras limpiar, no quedan recursos de esta práctica.

**Resultado obtenido (Linux):** servicio-objetivo 172.18.0.4; wget obtuvo Welcome to nginx!; docker ps -a vacío y solo permanecieron bridge, host y none.

## Conclusiones

- Docker inspect permite comprobar la configuración de recursos y redes.
- Las redes bridge delimitan la resolución DNS entre contenedores; publicar un puerto es una operación distinta.
- La conexión dinámica y el modo container permiten modificar o compartir la conectividad.
- La limpieza selectiva protege recursos que no pertenecen al laboratorio.

## Evidencias

[Registro real de los diez ejercicios](evidencias/registro-linux.txt). [Artefacto de evidencias](https://github.com/mauriciojacomeUPS/Practica-Docker/actions/runs/48894784672/artifacts/16578909096). Los registros provienen de Linux, no de Docker Desktop.

## Referencia

Proaño, J. (2026). *Laboratorio de Docker*. Universidad Politécnica Salesiana. Ejercicios 1–10, pp. 1–3.
