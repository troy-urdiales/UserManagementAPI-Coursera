param([switch]$Production)
$ErrorActionPreference = 'Stop'
$project = Join-Path $PSScriptRoot 'UserManagementAPI'
$env:DOTNET_CLI_TELEMETRY_OPTOUT = '1'
$env:DOTNET_CLI_HOME = Join-Path $PSScriptRoot '.cli'
$hostProject = if ($Production) { 'UserManagementAPI/UserManagementAPI.csproj' } else { 'PruebasServidor/PruebasServidor.csproj' }
& dotnet build (Join-Path $PSScriptRoot $hostProject) --nologo
if ($LASTEXITCODE -ne 0) { throw 'Falló la compilación.' }

# Selecciona un puerto local libre para esta ejecución.
$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
$listener.Start()
$port = $listener.LocalEndpoint.Port
$listener.Stop()
$base = "http://127.0.0.1:$port"
$dll = if ($Production) { Join-Path $project 'bin/Debug/net10.0/UserManagementAPI.dll' } else {
    Join-Path $PSScriptRoot 'PruebasServidor/bin/Debug/net10.0/PruebasServidor.dll'
}
$token = [Convert]::ToHexString([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
$start = [System.Diagnostics.ProcessStartInfo]::new('dotnet')
$start.UseShellExecute = $false
$start.CreateNoWindow = $true
$start.Environment['Auth__Token'] = $token
$start.RedirectStandardOutput = $true
$start.RedirectStandardError = $true
$start.ArgumentList.Add($dll)
$start.ArgumentList.Add('--urls')
$start.ArgumentList.Add($base)
$process = [System.Diagnostics.Process]::Start($start)
$output = $process.StandardOutput.ReadToEndAsync()
$errors = $process.StandardError.ReadToEndAsync()
$script:passed = 0
$checks = [System.Collections.Generic.List[object]]::new()
function Invoke-ApiCheck {
    param([string]$Method, [string]$Path, [int]$Expected, $Body = $null, [string]$RawBody,
        [ValidateSet('Valid','Missing','Invalid')][string]$TokenMode = 'Valid')
    $arguments = @{ Uri = "$base$Path"; Method = $Method; SkipHttpErrorCheck = $true }
    if ($TokenMode -eq 'Valid') { $arguments.Headers = @{ Authorization = "Bearer $token" } }
    if ($TokenMode -eq 'Invalid') { $arguments.Headers = @{ Authorization = 'Bearer invalid' } }
    if ($null -ne $Body) {
        $arguments.ContentType = 'application/json; charset=utf-8'
        $arguments.Body = $Body | ConvertTo-Json -Compress
    }
    if ($PSBoundParameters.ContainsKey('RawBody')) {
        $arguments.ContentType = 'application/json; charset=utf-8'
        $arguments.Body = $RawBody
    }
    $response = Invoke-WebRequest @arguments
    if ([int]$response.StatusCode -ne $Expected) {
        throw "$Method $Path devolvió $($response.StatusCode), se esperaba $Expected. $($response.Content)"
    }
    $trace = [string]$response.Headers['X-Request-ID'][0]
    if (!$trace) { throw 'Falta el identificador de auditoría.' }
    $checks.Add(@{ method = $Method; path = $Path; status = $Expected; traceId = $trace })
    if ($Expected -ge 400) {
        $problem = $response.Content | ConvertFrom-Json
        if ($problem.status -ne $Expected -or $problem.traceId -ne $trace -or !$problem.message) {
            throw 'Formato de error incorrecto.'
        }
        if ($response.Content -match 'Detalle privado|InvalidOperationException|StackTrace') { throw 'Se expusieron detalles internos.' }
    }
    $script:passed++
    Write-Host "OK $Method $Path $Expected"
    if ($response.Content) { return ($response.Content | ConvertFrom-Json -NoEnumerate) }
}
try {
    $ready = $false
    for ($i = 0; $i -lt 100; $i++) {
        if ($process.HasExited) { throw "La API terminó: $($errors.Result)" }
        try { $null = Invoke-WebRequest "$base/api/users" -Headers @{ Authorization = "Bearer $token" } -TimeoutSec 1; $ready = $true; break }
        catch { Start-Sleep -Milliseconds 200 }
    }
    if (!$ready) { throw 'La API no inició a tiempo.' }
    $null = Invoke-ApiCheck GET '/api/users' 401 -TokenMode Missing
    $null = Invoke-ApiCheck POST '/api/users' 401 -TokenMode Invalid
    if ($Production) {
        $null = Invoke-ApiCheck GET '/__test/failure' 404
    } else {
        $null = Invoke-ApiCheck GET '/__test/failure' 401 -TokenMode Missing
        $null = Invoke-ApiCheck GET '/__test/failure' 500
    }
    $list = Invoke-ApiCheck GET '/api/users' 200
    if ($list.Count -lt 2) { throw 'Faltan usuarios iniciales.' }
    $null = Invoke-ApiCheck GET '/api/users/1' 200
    $null = Invoke-ApiCheck GET '/api/users/99999' 404
    $null = Invoke-ApiCheck POST '/api/users' 400 @{ name = ''; email = 'incorrecto'; department = 'Ventas' }
    $null = Invoke-ApiCheck POST '/api/users' 400 @{ name = '   '; email = 'a@'; department = 'TI' }
    $null = Invoke-ApiCheck POST '/api/users' 400 @{ name = ('a' * 101); email = 'a@b.example'; department = 'TI' }
    $null = Invoke-ApiCheck POST '/api/users' 400 -RawBody '{"name":'
    $null = Invoke-ApiCheck POST '/api/users' 400 -RawBody 'null'
    $null = Invoke-ApiCheck GET '/api/users/no-numero' 404
    $null = Invoke-ApiCheck GET '/api/users/-1' 404
    $body = @{ name = 'María Ruiz'; email = 'maria@techhive.example'; department = 'TI' }
    $created = Invoke-ApiCheck POST '/api/users' 201 $body
    $id = $created.id
    $null = Invoke-ApiCheck POST '/api/users' 409 $body
    $null = Invoke-ApiCheck POST '/api/users' 409 @{ name = 'Otro'; email = 'MARIA@TECHHIVE.EXAMPLE'; department = 'TI' }
    $listAfterCreate = Invoke-ApiCheck GET '/api/users' 200
    if ($listAfterCreate.id -notcontains $id) { throw 'La lista no refleja la creación.' }
    $found = Invoke-ApiCheck GET "/api/users/$id" 200
    if ($found.email -ne $body.email) { throw 'Correo creado incorrecto.' }
    $body.department = 'Recursos Humanos'
    $updated = Invoke-ApiCheck PUT "/api/users/$id" 200 $body
    if ($updated.department -ne $body.department) { throw 'Actualización incorrecta.' }
    $null = Invoke-ApiCheck PUT "/api/users/$id" 400 @{ name = ''; email = 'incorrecto'; department = 'TI' }
    $null = Invoke-ApiCheck PUT "/api/users/$id" 409 @{ name = 'María'; email = 'ana@techhive.example'; department = 'TI' }
    $listAfterUpdate = Invoke-ApiCheck GET '/api/users' 200
    if (($listAfterUpdate | Where-Object id -eq $id).department -ne 'Recursos Humanos') { throw 'La lista no refleja la actualización.' }
    $null = Invoke-ApiCheck PUT '/api/users/99999' 404 $body
    $null = Invoke-ApiCheck DELETE "/api/users/$id" 204
    $null = Invoke-ApiCheck GET "/api/users/$id" 404
    $listAfterDelete = Invoke-ApiCheck GET '/api/users' 200
    if ($listAfterDelete.id -contains $id) { throw 'La lista no refleja la eliminación.' }
    $null = Invoke-ApiCheck DELETE "/api/users/$id" 404
    Write-Host "Pruebas HTTP correctas: $script:passed"
}
finally {
    if (!$process.HasExited) { $process.Kill(); $process.WaitForExit() }
    $process.Dispose()
}
$log = $output.GetAwaiter().GetResult()
$entries = @($log -split "`n" | Where-Object { $_.StartsWith('AUDIT ') } | ForEach-Object {
    $_.Substring(6).Trim() | ConvertFrom-Json
})
foreach ($check in $checks) {
    $match = @($entries | Where-Object { $_.traceId -eq $check.traceId })
    if ($match.Count -ne 1 -or $match[0].method -ne $check.method -or
        $match[0].path -ne $check.path -or $match[0].status -ne $check.status) {
        throw "Auditoría incorrecta para $($check.method) $($check.path) $($check.status)."
    }
}
Write-Host "Auditoría verificada para $($checks.Count) respuestas HTTP."
