# Laboratorio Docker I - Windows / PowerShell / Docker Desktop
param([switch]$NoPause)
$ErrorActionPreference = 'Stop'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$label = "laboratorio.docker.i=$stamp"
$folder = Join-Path $PSScriptRoot "evidencias-docker-$stamp"
New-Item -ItemType Directory -Path $folder -Force | Out-Null
$log = Join-Path $folder 'resultados.txt'

function D {
    param([string[]]$A, [switch]$ExpectedFailure, [switch]$Optional)
    Write-Host ('PS> docker ' + ($A -join ' ')) -ForegroundColor Cyan
    & docker @A
    $code = $LASTEXITCODE
    if ($ExpectedFailure) {
        if ($code -eq 0) { Write-Warning 'El fallo esperado no se produjo; revisar la evidencia.' }
        else { Write-Host "Codigo de salida: $code. Verificar que se trata de un fallo DNS." }
    } elseif ($code -ne 0) {
        if ($Optional) { Write-Warning "Comando no disponible o fallo: $code. Documentar el resultado." }
        else { throw "Docker fallo con codigo $code." }
    }
}
function Section([int]$n, [string]$title) {
    Write-Host ''
    Write-Host "========== EJERCICIO $n - $title ==========" -ForegroundColor Yellow
}
function Evidence {
    if (-not $NoPause) { [void](Read-Host 'Guarda una captura y pulsa Enter para continuar') }
}

Start-Transcript -Path $log | Out-Null
try {
    Get-Command docker -ErrorAction Stop | Out-Null
    D @('version')
    D @('info','--format','{{.OperatingSystem}} / {{.OSType}}')
    $os = & docker info --format '{{.OSType}}'
    if ($LASTEXITCODE -ne 0 -or $os -ne 'linux') { throw 'Se requieren contenedores Linux.' }
    $names = & docker ps -a --format '{{.Names}}'
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo consultar Docker.' }
    $nets = & docker network ls --format '{{.Name}}'
    if ($LASTEXITCODE -ne 0) { throw 'No se pudo consultar las redes.' }
    foreach ($n in @('almacen-cache','pulso-sistema','bd-redis','web-publica','inspector-app','servicio-objetivo')) {
        if ($names -contains $n) { throw "Ya existe $n. Revisar antes de continuar." }
    }
    foreach ($n in @('red-frontal','red-interna')) {
        if ($nets -contains $n) { throw "Ya existe $n. Revisar antes de continuar." }
    }
    D @('ps','-a')
    D @('network','ls')

    Section 1 'Cuotas y reinicio'
    D @('run','-d','--name','almacen-cache','--label',$label,'--memory=128m','--cpus=0.5','--restart=unless-stopped','redis:alpine')
    D @('ps','--filter','name=almacen-cache')
    D @('inspect','--format','{{.Name}} Estado={{.State.Status}} Memoria={{.HostConfig.Memory}} NanoCPUs={{.HostConfig.NanoCpus}} Reinicio={{.HostConfig.RestartPolicy.Name}}','almacen-cache')
    Evidence

    Section 2 'Procesos, consumo y logs'
    D @('run','-d','--name','pulso-sistema','--label',$label,'alpine','sh','-c','while true; do date; sleep 3; done')
    Start-Sleep -Seconds 15
    D @('stats','--no-stream','pulso-sistema')
    D @('top','pulso-sistema')
    D @('logs','--tail','5','pulso-sistema')
    Evidence

    Section 3 'Ciclo de vida y limpieza selectiva'
    D @('pause','pulso-sistema')
    D @('ps','--filter','name=pulso-sistema')
    D @('unpause','pulso-sistema')
    D @('ps','--filter','name=pulso-sistema')
    D @('stop','pulso-sistema')
    D @('ps','-a','--filter','name=pulso-sistema')
    D @('rm','pulso-sistema')
    D @('system','df')
    D @('container','prune','--force','--filter',"label=$label")
    D @('ps','-a')
    Evidence

    Section 4 'Redes bridge'
    D @('network','create','--driver','bridge','--label',$label,'red-frontal')
    D @('network','create','--driver','bridge','--label',$label,'red-interna')
    D @('network','ls')
    D @('network','inspect','red-frontal','red-interna')
    Evidence

    Section 5 'Despliegue segmentado y puertos'
    D @('run','-d','--name','bd-redis','--label',$label,'--network','red-interna','redis:alpine')
    D @('run','-d','--name','web-publica','--label',$label,'--network','red-frontal','-p','8080:80','nginx:alpine')
    D @('ps')
    D @('inspect','--format','{{.Name}} {{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{$v.IPAddress}}{{end}}','bd-redis','web-publica')
    D @('port','web-publica')
    D @('port','bd-redis')
    D @('inspect','--format','{{json .NetworkSettings.Ports}}','bd-redis')
    Start-Sleep -Seconds 3
    Write-Host 'PS> curl.exe -f -i http://localhost:8080/'
    & curl.exe -f -i --retry 4 --retry-connrefused --retry-delay 2 http://localhost:8080/
    if ($LASTEXITCODE -ne 0) { throw 'Nginx no responde en el puerto 8080.' }
    Write-Host 'Abrir tambien http://localhost:8080/ en el navegador.'
    Evidence

    Section 6 'Aislamiento y DNS interno'
    D -A @('exec','web-publica','nslookup','bd-redis','127.0.0.11') -ExpectedFailure
    D @('run','--rm','--label',$label,'--network','red-interna','alpine','nslookup','bd-redis','127.0.0.11')
    Evidence

    Section 7 'Conexion dinamica y alias'
    D @('network','connect','--alias','cache-compartida','red-interna','web-publica')
    D @('network','inspect','--format','{{range .Containers}}{{.Name}} {{.IPv4Address}}{{println}}{{end}}','red-interna')
    D @('run','--rm','--label',$label,'--network','red-interna','alpine','nslookup','cache-compartida','127.0.0.11')
    D @('network','disconnect','red-interna','web-publica')
    D -A @('run','--rm','--label',$label,'--network','red-interna','alpine','nslookup','cache-compartida','127.0.0.11') -ExpectedFailure
    Evidence

    Section 8 'Archivos e inspeccion'
    D @('run','-d','--name','inspector-app','--label',$label,'--network','red-frontal','alpine','sleep','1800')
    $note = Join-Path $folder 'nota-lab.txt'
    $out = Join-Path $folder 'salida-lab.txt'
    Set-Content -Path $note -Value 'Laboratorio Docker I - UPS' -Encoding ASCII
    D @('cp',$note,'inspector-app:/tmp/nota-lab.txt')
    D @('exec','inspector-app','sh','-c','cat /tmp/nota-lab.txt > /tmp/salida-lab.txt; date >> /tmp/salida-lab.txt')
    D @('cp','inspector-app:/tmp/salida-lab.txt',$out)
    Get-Content $out
    D @('inspect','--format','{{.Name}} {{.State.Status}} {{range $k, $v := .NetworkSettings.Networks}}{{$k}} {{$v.IPAddress}}{{end}}','inspector-app')
    Evidence

    Section 9 'Modos none y host'
    D @('run','--rm','--label',$label,'--network','none','alpine','ip','addr')
    D @('info','--format','{{.OperatingSystem}}')
    D -A @('run','--rm','--label',$label,'--network','host','alpine','ip','addr') -Optional
    Write-Host 'En Docker Desktop las interfaces observadas no equivalen necesariamente a las interfaces fisicas de Windows.'
    Evidence

    Section 10 'Namespace compartido y limpieza final'
    D @('run','-d','--name','servicio-objetivo','--label',$label,'--network','red-frontal','alpine','sleep','300')
    D @('inspect','--format','{{.Name}} {{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}','servicio-objetivo')
    D @('run','--rm','--label',$label,'--network','container:servicio-objetivo','alpine','sh','-c','ip addr; ip route; wget -O - http://web-publica/')
    Evidence
    D @('rm','-f','almacen-cache','bd-redis','web-publica','inspector-app','servicio-objetivo')
    D @('network','rm','red-frontal','red-interna')
    D @('ps','-a')
    D @('network','ls')
    Evidence
    Write-Host 'Fin de los comandos. Revisar las evidencias antes de entregar.' -ForegroundColor Green
} catch {
    Write-Warning $_.Exception.Message
    Write-Warning 'Laboratorio interrumpido. No se borran recursos automaticamente. Revisar el registro antes de repetir.'
    exit 1
} finally {
    Stop-Transcript | Out-Null
    Write-Host "Registro guardado en: $log"
}
