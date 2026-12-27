param(
    [Parameter(Mandatory)][string]$Csv,
    [Parameter(Mandatory)][string]$Column
)
$ErrorActionPreference='Stop'
$times=[Collections.Generic.List[double]]::new()
$run=0; $longest=0; $miss=0; $severe=0
foreach($row in (Import-Csv -LiteralPath $Csv)){
    $ms=0.0
    if(![double]::TryParse($row.$Column,[Globalization.NumberStyles]::Float,[Globalization.CultureInfo]::InvariantCulture,[ref]$ms) -or $ms -le 0 -or ![double]::IsFinite($ms)){
        throw "Invalid frame interval in $Column at row $($times.Count + 2)"
    }
    $times.Add($ms)
    if($ms -gt 12.5){$miss++; $run++; $longest=[math]::Max($run,$longest)}else{$run=0}
    if($ms -gt 16.67){$severe++}
}
$n=$times.Count
if(!$n){throw 'No frame intervals'}
$times.Sort()
[pscustomobject]@{
    Frames=$n
    P50_ms=$times[[int][math]::Ceiling(.5*$n)-1]
    P95_ms=$times[[int][math]::Ceiling(.95*$n)-1]
    P99_ms=$times[[int][math]::Ceiling(.99*$n)-1]
    P999_ms=$times[[int][math]::Ceiling(.999*$n)-1]
    Above12_5_percent=100.0*$miss/$n
    Above16_67_percent=100.0*$severe/$n
    LongestAbove12_5_frames=$longest
}
