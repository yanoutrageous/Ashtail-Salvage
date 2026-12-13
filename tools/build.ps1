param(
    [Parameter(Mandatory)][string]$Folder,
    [string]$ProjectRoot=(Split-Path -Parent $PSScriptRoot),
    [string]$Builder=$PSScriptRoot
)
$ErrorActionPreference='Stop'
$job=[IO.Path]::GetFullPath($Folder)
if (Test-Path -LiteralPath $job){throw "Use a fresh output directory"}
$rootPath = [IO.Path]::GetFullPath($ProjectRoot).TrimEnd('\') + '\'
if ($job.StartsWith($rootPath,[StringComparison]::OrdinalIgnoreCase)) { throw 'Select an output folder outside the source tree' }
$path=Join-Path $job 'copy'
$game=Join-Path $ProjectRoot 'game'
$deriver=Join-Path $Builder 'rule_digest.gd'
$driver=Join-Path $ProjectRoot 'runtime/Godot_v4.6.3-stable_win64_console.exe'
$sha='data/z2/rule_source_digest.json'
$mirrorDigest=Join-Path $path $sha
$env:Z2_EXPORT_QA_HOME=$job
$env:APPDATA=Join-Path $job 'roaming'
$env:LOCALAPPDATA=Join-Path $job 'local'
$env:TEMP=Join-Path $job 'temp'
$env:TMP=$env:TEMP
$testHome=Join-Path $job 'home'
New-Item -Type Directory -Path $env:APPDATA,$env:LOCALAPPDATA ,$env:TEMP,$testHome,$path | Out-Null
foreach($dir in 'Desktop','Documents','Downloads','Music','Pictures','Videos','Favorites','AppData/Local','AppData/Roaming','OneDrive','Saved Games'){
    New-Item -ItemType Directory -Force -Path (Join-Path $testHome $dir) | Out-Null
}
Set-Location -LiteralPath $job
function Invoke-AshtailCheck([string]$label,[string[]]$arguments) {
    $log=Join-Path $job "$label.log"
    & $driver --headless --audio-driver Dummy --log-file $log --quit-after 28000 @arguments *> "$label.txt"
    $status=$LASTEXITCODE
    $problems=Get-Content -LiteralPath "$label.txt" | Where-Object {$_ -match 'SCRIPT ERROR|ERROR:|^FATAL|FAIL:'}
    $problems | Select-Object -First 3
    Write-Output "$label status $status"
    if ($status -ne 0 -or $problems){throw "$label failed"}
}
& robocopy.exe $game $path /E /XD editor tests tools docs /XF "FZXS12*.ttf*" /R:1 /W:1 /NFL /NDL /NJH /NJS > (Join-Path $job 'copy.log')
if ($LASTEXITCODE -ge 8){throw 'Source copy failed'}
Copy-Item -LiteralPath (Join-Path $Builder 'pck_export_preset.cfg') -Destination (Join-Path $path 'export_presets.cfg')
[IO.File]::WriteAllText((Join-Path $path 'data/assets/asset_manifest.csv.import'), "[remap]`n`nimporter=`"keep`"`n")
$project=Join-Path $path 'project.godot'
[IO.File]::WriteAllText($project, [IO.File]::ReadAllText($project).Replace('config/custom_user_dir_name="AshtailSalvageVoxelDev"','config/custom_user_dir_name="AshtailSalvageVoxel"'))
if (-not [IO.File]::ReadAllText($project).Contains('config/custom_user_dir_name="AshtailSalvageVoxel"')) {throw "Missing separate player save directory"}
$draft=Join-Path $job 'draft.pck'
$pck=Join-Path $job 'Ashtail.pck'
$sealed=Join-Path $job 'sealed.json'
$info=Join-Path $job 'identity.json'
$probe=Join-Path $game 'tests/z2_export_session_runner.gd'
Invoke-AshtailCheck 'import' @('--path',$path,'--editor','--import')
Invoke-AshtailCheck 'draft' @('--path',$path,'--script',$deriver,'--','draft',$mirrorDigest,'ashtail-voxel-1213')
Invoke-AshtailCheck 'prepack' @('--path',$path,'--export-pack','Z2 Windows PCK',$draft)
Invoke-AshtailCheck 'seal' @('--main-pack',$draft,'--script',$deriver,'--','seal',$sealed)
Copy-Item -LiteralPath $sealed -Destination $mirrorDigest -Force
Invoke-AshtailCheck 'source' @('--path',$path,'--script',$deriver,'--','verify',$mirrorDigest)
Invoke-AshtailCheck 'publish-pack' @('--path',$path,'--export-pack','Z2 Windows PCK',$pck)
Invoke-AshtailCheck 'records' @('--main-pack',$pck,'--script',$deriver,'--','pack-check',$info)
$env:USERPROFILE=$testHome
Invoke-AshtailCheck 'save' @('--main-pack',$pck,'--script',$probe,'--','--record')
Invoke-AshtailCheck 'restore' @('--main-pack',$pck,'--script',$probe,'--','--restore')
Get-Content -LiteralPath $info -TotalCount 4
Get-Item -LiteralPath $pck | Select-Object Name,Length
