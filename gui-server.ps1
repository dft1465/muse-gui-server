# Muse GUI control server - loopback only, written by Muse
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class MuseMouse {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, IntPtr e);
}
"@

$listener = New-Object System.Net.HttpListener
$listener.Prefixes.Add("http://127.0.0.1:18711/")
$listener.Start()
Write-Output "gui-server listening on 127.0.0.1:18711"

function Send-Text($ctx, $text, $code = 200) {
  $bytes = [System.Text.Encoding]::UTF8.GetBytes($text)
  $ctx.Response.StatusCode = $code
  $ctx.Response.ContentType = "text/plain; charset=utf-8"
  $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
  $ctx.Response.Close()
}

function Escape-SendKeys($s) {
  $sb = New-Object System.Text.StringBuilder
  foreach ($ch in $s.ToCharArray()) {
    if ("+^%~(){}[]".Contains([string]$ch)) { [void]$sb.Append("{$ch}") }
    else { [void]$sb.Append($ch) }
  }
  return $sb.ToString()
}

while ($listener.IsListening) {
  try {
    $ctx = $listener.GetContext()
    $path = $ctx.Request.Url.AbsolutePath
    $q = $ctx.Request.QueryString
    switch ($path) {
      "/health" { Send-Text $ctx "ok" }
      "/shot" {
        $b = [System.Windows.Forms.SystemInformation]::VirtualScreen
        $bmp = New-Object System.Drawing.Bitmap($b.Width, $b.Height)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.CopyFromScreen($b.X, $b.Y, 0, 0, $bmp.Size)
        $h = [int]($b.Height * 960 / $b.Width)
        $small = New-Object System.Drawing.Bitmap($bmp, 960, $h)
        $ms = New-Object System.IO.MemoryStream
        $enc = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq "image/jpeg" }
        $ep = New-Object System.Drawing.Imaging.EncoderParameters(1)
        $ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]55)
        $small.Save($ms, $enc, $ep)
        $bytes = $ms.ToArray()
        $ctx.Response.ContentType = "image/jpeg"
        $ctx.Response.OutputStream.Write($bytes, 0, $bytes.Length)
        $ctx.Response.Close()
        $g.Dispose(); $bmp.Dispose(); $small.Dispose(); $ms.Dispose()
      }
      "/move" {
        $x = [int]$q["x"]; $y = [int]$q["y"]
        [void][MuseMouse]::SetCursorPos($x, $y)
        Start-Sleep -Milliseconds 200
        $p = [System.Windows.Forms.Cursor]::Position
        Send-Text $ctx "cursor at $($p.X),$($p.Y)"
      }
      "/click" {
        $x = [int]$q["x"]; $y = [int]$q["y"]
        [void][MuseMouse]::SetCursorPos($x, $y)
        Start-Sleep -Milliseconds 200
        [MuseMouse]::mouse_event(0x0002, 0, 0, 0, [IntPtr]::Zero)
        Start-Sleep -Milliseconds 80
        [MuseMouse]::mouse_event(0x0004, 0, 0, 0, [IntPtr]::Zero)
        Send-Text $ctx "clicked $x,$y"
      }
      "/type" {
        $t = $q["text"]
        if ($t) { [System.Windows.Forms.SendKeys]::SendWait((Escape-SendKeys $t)) }
        Send-Text $ctx "typed"
      }
      "/key" {
        $k = $q["k"]
        $map = @{ "ESC"="{ESC}"; "ENTER"="{ENTER}"; "TAB"="{TAB}"; "SPACE"=" "; "BACKSPACE"="{BACKSPACE}"; "DELETE"="{DELETE}"; "UP"="{UP}"; "DOWN"="{DOWN}"; "LEFT"="{LEFT}"; "RIGHT"="{RIGHT}" }
        if ($map.ContainsKey($k.ToUpper())) { $k = $map[$k.ToUpper()] }
        [System.Windows.Forms.SendKeys]::SendWait($k)
        Send-Text $ctx "key sent"
      }
      default { Send-Text $ctx "not found" 404 }
    }
  } catch {
    try { Send-Text $ctx "error: $($_.Exception.Message)" 500 } catch {}
  }
}
