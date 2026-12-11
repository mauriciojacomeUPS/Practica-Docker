# Laboratorio Docker I

**Universidad Politécnica Salesiana — Sistemas Distribuidos**  
**Docente:** J. Proaño  
**Estudiante:** Mauricio Jácome

## Objetivo

Practicar la administración de contenedores, límites de recursos, monitoreo, redes bridge, resolución DNS, publicación de puertos, copia de archivos y espacios de nombres de red con Docker.

## Requisitos

- Windows con PowerShell y Docker Desktop iniciado en modo de contenedores Linux.
- Puerto 8080 disponible.
- Para el ejercicio 9, comprobar la configuración de host networking de Docker Desktop.

## Ejecución

Clonar el repositorio y ejecutar desde PowerShell:

```powershell
git clone https://github.com/mauriciojacomeUPS/Practica-Docker.git
cd Practica-Docker
powershell -NoProfile -ExecutionPolicy Bypass -File .\laboratorio-docker.ps1
```

Guardar una captura al final de cada ejercicio y pulsar Enter. El script registra la salida de los comandos en una carpeta de evidencias con fecha y hora. Si hay un error inesperado, revisar el registro antes de repetir el laboratorio.

## Desarrollo

| Ejercicio | Tema | Comandos principales |
|---|---|---|
| 1 | Cuotas y reinicio | docker run, ps, inspect |
| 2 | Monitoreo | docker stats, top, logs |
| 3 | Ciclo de vida | docker pause, unpause, stop, rm, system df, container prune |
| 4 | Redes bridge | docker network create, ls, inspect |
| 5 | Publicación selectiva | docker run --network, -p, docker port |
| 6 | Aislamiento DNS | docker exec, nslookup |
| 7 | Alias dinámico | docker network connect --alias, disconnect |
| 8 | Copia de archivos | docker cp, exec, inspect --format |
| 9 | Modos none y host | docker run --network, ip addr |
| 10 | Namespace compartido | docker run --network container:, wget, limpieza |

## Evidencias e informe

Pendientes de la ejecución real en Docker Desktop. Los resultados esperados no constituyen evidencias de ejecución.

La limpieza del script se limita a los recursos del laboratorio y no elimina imágenes descargadas.
