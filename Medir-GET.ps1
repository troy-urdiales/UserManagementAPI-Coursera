param([string]$Etiqueta = 'actual')
$ErrorActionPreference = 'Stop'
$project = Join-Path $PSScriptRoot 'UserManagementAPI'
$env:DOTNET_CLI_TELEMETRY_OPTOUT = '1'
$env:DOTNET_CLI_HOME = Join-Path $PSScriptRoot '.cli'
& dotnet build (Join-Path $project 'UserManagementAPI.csproj') --nologo
if ($LASTEXITCODE -ne 0) { throw 'Falló la compilación.' }
$listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
$listener.Start(); $port = $listener.LocalEndpoint.Port; $listener.Stop()
$base = "http://127.0.0.1:$port"
$start = [System.Diagnostics.ProcessStartInfo]::new('dotnet')
$start.UseShellExecute = $false; $start.CreateNoWindow = $true
$token = [Convert]::ToHexString([System.Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
$start.Environment['Auth__Token'] = $token
$start.RedirectStandardOutput = $true; $start.RedirectStandardError = $true
$start.ArgumentList.Add((Join-Path $project 'bin/Debug/net10.0/UserManagementAPI.dll'))
$start.ArgumentList.Add('--urls'); $start.ArgumentList.Add($base)
$process = [System.Diagnostics.Process]::Start($start)
$stdout = $process.StandardOutput.ReadToEndAsync(); $stderr = $process.StandardError.ReadToEndAsync()
$client = [System.Net.Http.HttpClient]::new()
$client.DefaultRequestHeaders.Authorization = [System.Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $token)
try {
    $ready = $false
    for ($i = 0; $i -lt 100; $i++) {
        if ($process.HasExited) { throw "La API terminó: $($stderr.Result)" }
        try { $null = $client.GetStringAsync("$base/api/users").GetAwaiter().GetResult(); $ready = $true; break }
        catch { Start-Sleep -Milliseconds 200 }
    }
    if (!$ready) { throw 'La API no inició a tiempo.' }
    for ($i = 0; $i -lt 50; $i++) { $null = $client.GetStringAsync("$base/api/users").GetAwaiter().GetResult() }
    $times = [double[]]::new(500)
    $watch = [System.Diagnostics.Stopwatch]::new()
    for ($i = 0; $i -lt $times.Length; $i++) {
        $watch.Restart()
        $null = $client.GetStringAsync("$base/api/users").GetAwaiter().GetResult()
        $watch.Stop(); $times[$i] = $watch.Elapsed.TotalMilliseconds
    }
    $sorted = @($times | Sort-Object)
    $result = [ordered]@{ etiqueta = $Etiqueta; usuarios = 2; solicitudes = 500; calentamiento = 50; mediaMs = [math]::Round(($times | Measure-Object -Average).Average, 3); p95Ms = [math]::Round($sorted[474], 3) }
    $result | ConvertTo-Json
}
finally {
    $client.Dispose()
    if (!$process.HasExited) { $process.Kill(); $process.WaitForExit() }
    $process.Dispose()
}
