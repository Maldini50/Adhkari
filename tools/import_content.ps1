param([string]$Source, [string]$Destination)
$ErrorActionPreference='Stop'
[xml]$meta=Get-Content -Raw -Encoding utf8 (Join-Path $Source 'quran-data.xml')
$surahs=@($meta.quran.suras.sura | ForEach-Object {
  @{ number=[int]$_.index; name=[string]$_.name; english=[string]$_.tname; count=[int]$_.ayas; start=[int]$_.start }
})
$starts=@{}
foreach ($s in $surahs) { $starts[$s.number]=$s.start }
$pages=@($meta.quran.pages.page | ForEach-Object {
  @{ id=[int]$_.index; start=$starts[[int]$_.sura]+[int]$_.aya }
})
$juz=@($meta.quran.juzs.juz | ForEach-Object {
  @{ id=[int]$_.index; start=$starts[[int]$_.sura]+[int]$_.aya }
})
$tafsir=@{}
Get-ChildItem (Join-Path $Source 'tafsir') -Filter '*.json' | ForEach-Object {
  $j=Get-Content -Raw -Encoding utf8 $_.FullName | ConvertFrom-Json
  foreach ($t in $j.tafsirs) { $tafsir[[string]$t.verse_key]=[string]$t.text }
}
Get-ChildItem (Join-Path $Source 'groups') -Filter '*.json' | ForEach-Object {
  $j=Get-Content -Raw -Encoding utf8 $_.FullName | ConvertFrom-Json
  $text=[string]$j.tafsir.text
  foreach ($key in $j.tafsir.verses.PSObject.Properties.Name) {
    if ($tafsir.ContainsKey($key) -and $tafsir[$key] -ne $text) {
      throw ('Conflicting tafsir ' + $key)
    }
    $tafsir[$key]=$text
  }
}
$rows=Import-Csv -Encoding utf8 (Join-Path $Source 'hafs/Quran_text.csv')
if ($rows.Count -ne 6236 -or $tafsir.Count -lt 6230) {
  throw ("Unexpected counts: " + $rows.Count + ' / ' + $tafsir.Count)
}
$ayahs=[System.Collections.Generic.List[object]]::new()
$p=0; $z=0
foreach ($r in $rows) {
  $id=[int]$r.id; $s=[int]$r.sura; $a=[int]$r.aya
  while ($p+1 -lt $pages.Count -and $pages[$p+1].start -le $id) { $p++ }
  while ($z+1 -lt $juz.Count -and $juz[$z+1].start -le $id) { $z++ }
  $key=[string]$s + ':' + [string]$a
  if (!$tafsir.ContainsKey($key)) { Write-Warning ('No verified tafsir: ' + $key) }
  $ayahs.Add(@{id=$id; surah=$s; aya=$a; page=$pages[$p].id; juz=$juz[$z].id;
      text=[string]$r.uthmani; tafsir=$tafsir[$key]})
}
New-Item -ItemType Directory -Force $Destination | Out-Null
$json=@{surahs=$surahs; ayahs=$ayahs} | ConvertTo-Json -Depth 8 -Compress
[System.IO.File]::WriteAllText((Join-Path $Destination 'corpus.json'), $json, [System.Text.UTF8Encoding]::new($false))
Write-Output ('Imported ' + $ayahs.Count + ' verses, ' + $surahs.Count + ' surahs')



