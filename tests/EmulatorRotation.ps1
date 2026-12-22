# Opt-in device test: rotate a running phone emulator. No taps, moves, or app resets.
param([string] $Device)

$ErrorActionPreference = 'Stop'

function Invoke-TideCli {
  $result = & devecocli @args 2>$null
  if ($LASTEXITCODE -ne 0) { throw "devecocli $($args -join ' ') failed: $result" }
  return $result -join "`n"
}

$phones = @(Invoke-TideCli emulator list --format json | ConvertFrom-Json | Where-Object {
  $_.status -eq 'running' -and $_.deviceType -eq 'phone' -and $_.serial -and
    (!$Device -or $_.serial -eq $Device)
})
if ($phones.Count -ne 1) { throw 'Select a running phone emulator with -Device <serial>.' }
$serial = $phones[0].serial
$foreground = Invoke-TideCli device app foreground --device $serial
if ($foreground -notmatch '^com\.tidepuzzle\.hm2048#EntryAbility$') {
  throw 'Launch Tide 2048 on the emulator before running this check.'
}

function Read-TideBoard([bool] $Wide) {
  $deadline = [DateTime]::UtcNow.AddSeconds(10)
  do {
    $layout = Invoke-TideCli ui layout --device $serial --format json | ConvertFrom-Json
    $nodes = @($layout)[0].children
    if ($nodes | Where-Object id -eq 'game-dialog') { throw 'Close the dialog before testing the board.' }
    $board = $nodes | Where-Object id -eq 'tide-board'
    $restart = $nodes | Where-Object id -eq 'restart'
    if (!$board -or !$restart.clickable) { continue }
    $box = $board.bounds
    $onRight = $box[0] -ge $restart.bounds[2]
    $above = $box[3] -le $restart.bounds[1]
    if (($Wide -and !$onRight) -or (!$Wide -and !$above)) { continue }
    if ([Math]::Abs(($box[2] - $box[0]) - ($box[3] - $box[1])) -gt 1) { throw 'Board is not square.' }

    $tiles = @($board.children | Where-Object id -like 'tile-*' | Sort-Object id | ForEach-Object {
      "$($_.id)=$($_.children[0].text)"
    })
    $next = ($nodes | Where-Object id -eq 'next-tile').children.text
    $score = ($nodes | Where-Object id -eq 'score').text
    $best = ($nodes | Where-Object id -eq 'best-score').text
    $undoButton = $nodes | Where-Object id -eq 'undo'
    if ($tiles.Count -lt 2 -or !$next -or !$score -or !$best -or !$undoButton) { throw 'Incomplete game state.' }
    $undo = [bool]$undoButton.clickable
    return "$($tiles -join ','); next=$next; score=$score; best=$best; undo=$undo"
  } while ([DateTime]::UtcNow -lt $deadline)
  throw "Missing expected layout (wide=$Wide). Check the emulator orientation and rotation lock."
}

$initial = Read-TideBoard $false
$turned = $false
try {
  Invoke-TideCli emulator rotate right --target $serial | Out-Null
  $turned = $true
  if ((Read-TideBoard $true) -ne $initial) { throw 'Game changed on entering landscape.' }
} finally {
  if ($turned) { Invoke-TideCli emulator rotate left --target $serial | Out-Null }
}
if ((Read-TideBoard $false) -ne $initial) { throw 'Game changed on returning to portrait.' }
Write-Output "PASS: portrait -> landscape -> portrait, $initial"
