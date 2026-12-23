# Opt-in phone emulator test. Only -CheckAllBoards taps selectors; never play, reset or overwrite a slot.
param([string] $Device, [switch] $CheckNavigationBar, [switch] $CheckAllBoards)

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

function Assert-TideWaveEdge {
  $path = Join-Path ([System.IO.Path]::GetTempPath()) "tide-$([guid]::NewGuid()).png"
  $shot = $null
  try {
    Invoke-TideCli ui screenshot --device $serial --path $path | Out-Null
    $shot = [System.Drawing.Bitmap]::new($path)
    # Follow the last wave in foam.svg to the bottom on either side of the gesture handle.
    foreach ($fraction in 0.2, 0.8) {
      $x = [int]($shot.Width * $fraction)
      $seenWave = $false
      for ($y = [int]($shot.Height * 0.85); $y -lt $shot.Height; $y++) {
        $pixel = $shot.GetPixel($x, $y)
        $water = [Math]::Abs($pixel.R - 0x87) -le 3 -and
          [Math]::Abs($pixel.G - 0xD6) -le 3 -and [Math]::Abs($pixel.B - 0xD9) -le 3
        if ($seenWave -and !$water) { throw "Wave interrupted at ($x, $y): $($pixel.Name)" }
        $seenWave = $water
      }
      if (!$seenWave) { throw "Missing wave at x=$x." }
    }
  } finally {
    if ($shot) { $shot.Dispose() }
    Remove-Item -LiteralPath $path -ErrorAction SilentlyContinue
  }
}

function Read-TideBoard([bool] $Wide, [bool] $AllowResult = $false) {
  $deadline = [DateTime]::UtcNow.AddSeconds(10)
  do {
    $layout = Invoke-TideCli ui layout --device $serial --format json | ConvertFrom-Json
    $nodes = @($layout)[0].children
    $dialog = $nodes | Where-Object id -eq 'game-dialog'
    if ($dialog) {
      if ($AllowResult -and ($dialog.children | Where-Object id -eq 'view-board')) {
        Invoke-TideCli ui click --device $serial --id view-board | Out-Null
        continue
      }
      throw 'Close the dialog before testing the board.'
    }
    $board = $nodes | Where-Object id -eq 'tide-board'
    $restart = $nodes | Where-Object id -eq 'restart'
    if (!$board -or !$restart.clickable) { continue }
    $box = $board.bounds
    $onRight = $box[0] -ge $restart.bounds[2]
    $above = $box[3] -le $restart.bounds[1]
    if (($Wide -and !$onRight) -or (!$Wide -and !$above)) { continue }
    if ([Math]::Abs(($box[2] - $box[0]) - ($box[3] - $box[1])) -gt 1) { throw 'Board is not square.' }

    $selected = @($nodes.children | Where-Object id -like 'selected-*')
    $side = [int](($selected | Where-Object id -like 'selected-side-*').id -replace '^selected-side-', '')
    $mode = ($selected | Where-Object id -like 'selected-mode-*').id -replace '^selected-mode-', ''
    if ($side -notin 4, 5, 6 -or $mode -notin 'classic', 'endless' -or $selected.Count -ne 2) {
      throw 'Missing or ambiguous board selection.'
    }
    foreach ($id in 'side-4', 'side-5', 'side-6', 'mode-classic', 'mode-endless', 'archive') {
      if (!($nodes | Where-Object id -eq $id).clickable) { throw "Missing control: $id" }
    }
    # Compare tile centers to their grid cells, allowing for the board's outer padding.
    $pitch = ($box[2] - $box[0]) / $side
    $tiles = @($board.children | Where-Object id -like 'tile-*' | Sort-Object id | ForEach-Object {
      $cell = [int]($_.id -replace '^tile-', '')
      $x = ($_.bounds[0] + $_.bounds[2]) / 2 - $box[0]
      $y = ($_.bounds[1] + $_.bounds[3]) / 2 - $box[1]
      if ($cell -lt 0 -or $cell -ge ($side * $side) -or
        [Math]::Abs($x / $pitch - ($cell % $side) - 0.5) -gt 0.15 -or
        [Math]::Abs($y / $pitch - [Math]::Floor($cell / $side) - 0.5) -gt 0.15) {
        throw "Misplaced tile: $($_.id) on a $side x $side board."
      }
      "$($_.id)=$($_.children[0].text)"
    })
    $next = ($nodes | Where-Object id -eq 'next-tile').children.text
    $score = ($nodes | Where-Object id -eq 'score').text
    $best = ($nodes | Where-Object id -eq 'best-score').text
    $undoButton = $nodes | Where-Object id -eq 'undo'
    if ($tiles.Count -lt 2 -or !$next -or !$score -or !$best -or !$undoButton) { throw 'Incomplete game state.' }
    if ($CheckNavigationBar) { Assert-TideWaveEdge }
    $undo = [bool]$undoButton.clickable
    $state = "$side x $side $mode; $($tiles -join ','); next=$next; score=$score; best=$best; undo=$undo"
    return [pscustomobject]@{ Side = $side; Mode = $mode; State = $state }
  } while ([DateTime]::UtcNow -lt $deadline)
  throw "Missing expected layout (wide=$Wide). Check the emulator orientation and rotation lock."
}

function Test-TideRotation($Initial) {
  $turned = $false
  try {
    Invoke-TideCli emulator rotate right --target $serial | Out-Null
    $turned = $true
    if ((Read-TideBoard $true).State -ne $Initial.State) { throw 'Game changed on entering landscape.' }
  } finally {
    if ($turned) { Invoke-TideCli emulator rotate left --target $serial | Out-Null }
  }
  if ((Read-TideBoard $false).State -ne $Initial.State) { throw 'Game changed on returning to portrait.' }
  Write-Output "PASS: portrait -> landscape -> portrait, $($Initial.State)"
}

function Select-TideBoard([int] $Side, [string] $Mode) {
  $current = Read-TideBoard $false $true
  if ($current.Side -ne $Side) {
    Invoke-TideCli ui click --device $serial --id "side-$Side" | Out-Null
    $current = Read-TideBoard $false $true
  }
  if ($current.Mode -ne $Mode) {
    Invoke-TideCli ui click --device $serial --id "mode-$Mode" | Out-Null
    $current = Read-TideBoard $false $true
  }
  if ($current.Side -ne $Side -or $current.Mode -ne $Mode) { throw "Failed to select $Side x $Side $Mode." }
  return $current
}

$initial = Read-TideBoard $false
if (!$CheckAllBoards) {
  Test-TideRotation $initial
} else {
  try {
    foreach ($side in 4, 5, 6) {
      foreach ($mode in 'classic', 'endless') {
        Test-TideRotation (Select-TideBoard $side $mode)
      }
    }
  } finally {
    $restored = Select-TideBoard $initial.Side $initial.Mode
    if ($restored.State -ne $initial.State) { throw 'Original game was not restored.' }
  }
}
