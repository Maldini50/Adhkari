param([string]$InputFile,[string]$OutputFile)
$ErrorActionPreference='Stop'
$all=Get-Content -Raw -Encoding utf8 $InputFile | ConvertFrom-Json
$byId=@{}; foreach($h in $all){$byId[[string]$h.id]=$h}
$groups=@{
 morning=@('5490','5503','6082','6093','5508','3006')
 evening=@('5490','5503','6082','6093','3008','66086','3006')
 sleep=@('65060','3006','6167')
 after=@('6203','10947','3518','6259','10948','10950','65103','65102')
}
$repeats=@{'6082'=3;'6093'=3;'5508'=3;'66086'=3;'65060'=3}
$items=[System.Collections.Generic.List[object]]::new()
foreach($group in @('morning','evening','sleep','after')) {
 foreach($id in $groups[$group]) {
  $h=$byId[$id]; if(!$h -or !$h.reference -or !$h.grade){throw ('Missing source ' + $id)}
  $quotes=[regex]::Matches([string]$h.hadeeth,'«([^»]+)»')
  $phrase=$null
  if($id -in @('5490','5503','3006','6167','6203','10947','65102') -and $quotes.Count -gt 0) {
    $phrase=$quotes[0].Groups[1].Value.Trim()
    if($id -in @('5503','3006') -and $phrase.Contains(':')) {
      $phrase=$phrase.Substring($phrase.IndexOf(':')+1).Trim()
    }
    if($id -eq '5490' -and $group -eq 'evening') {$phrase=$null}
  }
  if($id -eq '3518' -and $quotes.Count -gt 1) {
    $phrase=$quotes[1].Groups[1].Value
    $phrase=$phrase.Substring($phrase.IndexOf(':')+1).Trim()
  }
  if($id -eq '5508' -and $quotes.Count -gt 1) {
    $phrase=$quotes[1].Groups[1].Value
    $phrase=$phrase.Substring($phrase.IndexOf(':')+1).Trim()
  }
  if($id -eq '6093') {
    $m=[regex]::Match([string]$h.hadeeth,'بِسْمِ.*?الْعَلِيمُ')
    if(!$m.Success){throw 'Missing excerpt 6093'}; $phrase=$m.Value
  }
  if($id -eq '66086') {
    $m=[regex]::Match([string]$h.hadeeth,'أَعُوذُ.*?خَلَقَ')
    if(!$m.Success){throw 'Missing excerpt 66086'}; $phrase=$m.Value
  }
  if($phrase -and !([string]$h.hadeeth).Contains($phrase)){throw ('Invalid excerpt ' + $id)}
  $count=1; if($repeats.ContainsKey($id)){$count=$repeats[$id]}
  $items.Add(@{key=$group+'_'+$id; group=$group; id=$id; title=$h.title; phrase=$phrase;
    narration=$h.hadeeth; grade=$h.grade; reference=$h.reference; attribution=$h.attribution; count=$count})
 }
}
$json=$items | ConvertTo-Json -Depth 6 -Compress
[System.IO.File]::WriteAllText($OutputFile,$json,[System.Text.UTF8Encoding]::new($false))
Write-Output ('Imported ' + $items.Count + ' sourced entries')

