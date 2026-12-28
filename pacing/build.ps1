param(
 [string]$GameHome="$env:APPDATA/.minecraft",
 [string]$FabricClient="$PSScriptRoot/../client.jar",
 [string]$Version="0.1.0-alpha.3"
)
$ErrorActionPreference='Stop'
Set-Location $PSScriptRoot
$lib="$GameHome/libraries"
$neo="$lib/net/neoforged/neoforge/21.1.268/neoforge-21.1.268-universal.jar"
$loader="$lib/net/fabricmc/fabric-loader/0.19.5/fabric-loader-0.19.5.jar"
$base=@("$lib/org/lwjgl/lwjgl/3.3.3/lwjgl-3.3.3.jar","$lib/org/lwjgl/lwjgl-opengl/3.3.3/lwjgl-opengl-3.3.3.jar","$lib/org/lwjgl/lwjgl-glfw/3.3.3/lwjgl-glfw-3.3.3.jar")
New-Item -ItemType Directory -Force dist,build|Out-Null
Push-Location build
try {
 jar xf $neo META-INF/jarjar/mixinextras-neoforge-0.5.5.jar
 jar xf $loader META-INF/jars/mixinextras-fabric-0.5.5.jar
} finally {Pop-Location}
foreach($platform in 'neoforge','fabric'){
 $out="build/$platform-$([guid]::NewGuid().ToString('N'))"
 New-Item -ItemType Directory -Force "$out/META-INF"|Out-Null
 $cp=$base.Clone()
 $sources=@("Settings.java","FramePacer.java")
 if($platform -eq 'neoforge'){
  $cp+=@("$lib/net/minecraft/client/1.21.1-20240808.144430/client-1.21.1-20240808.144430-srg.jar","$lib/net/neoforged/fancymodloader/loader/4.0.45/loader-4.0.45.jar","$lib/net/fabricmc/sponge-mixin/0.16.4+mixin.0.8.7/sponge-mixin-0.16.4+mixin.0.8.7.jar","build/META-INF/jarjar/mixinextras-neoforge-0.5.5.jar",$neo,"$lib/net/neoforged/mergetool/2.0.0/mergetool-2.0.0-api.jar")
  $sources+=@("NeoEntry.java","PacingMixin.java")
  @"
modLoader="javafml"
loaderVersion="[4,)"
license="All Rights Reserved"
[[mods]]
modId="vesper_pacing"
version="$Version"
displayName="Vesper Pacing"
displayTest="IGNORE_ALL_VERSION"
[[dependencies.vesper_pacing]]
modId="minecraft"
type="required"
versionRange="[1.21.1]"
side="CLIENT"
[[mixins]]
config="vesper_pacing.mixins.json"
"@ |Set-Content "$out/META-INF/neoforge.mods.toml" -Encoding utf8NoBOM
 }else{
  $cp+=@($FabricClient,"$lib/net/fabricmc/sponge-mixin/0.17.4+mixin.0.8.7/sponge-mixin-0.17.4+mixin.0.8.7.jar","build/META-INF/jars/mixinextras-fabric-0.5.5.jar")
  # Minecraft 1.21.1 only. Compile against the real intermediary client to check field and method descriptors.
  $map=[ordered]@{
    'net.minecraft.client.Minecraft'='net.minecraft.class_310'
    'Minecraft'='class_310'
    'runTick'='method_1523'
    'Lcom/mojang/blaze3d/platform/Window;updateDisplay()V'='Lnet/minecraft/class_1041;method_15998()V'
    'mc.level'='mc.field_1687'
    'mc.screen'='mc.field_1755'
    'mc.getOverlay()'='mc.method_18506()'
    'mc.isWindowActive()'='mc.method_1569()'
    'mc.isPaused()'='mc.method_1493()'
    'mc.options.enableVsync().get()'='mc.field_1690.method_42433().method_41753()'
    'mc.options.framerateLimit().get()'='mc.field_1690.method_42524().method_41753()'
  }
  $source=Get-Content PacingMixin.java -Raw
  foreach($entry in $map.GetEnumerator()){
   if(!$source.Contains($entry.Key)){throw "Missing mapping target: $($entry.Key)"}
   $source=$source.Replace($entry.Key,$entry.Value)
  }
  $source|Set-Content build/PacingMixin.java -Encoding utf8NoBOM
  $sources+="build/PacingMixin.java"
  @"
{"schemaVersion":1,"id":"vesper_pacing","name":"Vesper Pacing","version":"$Version","environment":"client","license":"All Rights Reserved","mixins":["vesper_pacing.mixins.json"],"depends":{"minecraft":"1.21.1","java":">=21","fabricloader":">=0.19.5"}}
"@|Set-Content "$out/fabric.mod.json" -Encoding utf8NoBOM
 }
 '{"required":false,"package":"dev.vesper.pacing.mixin","compatibilityLevel":"JAVA_21","client":["PacingMixin"]}'|Set-Content "$out/vesper_pacing.mixins.json" -Encoding utf8NoBOM
 javac -proc:none --release 21 -cp ($cp -join ';') -d $out @sources
 if($LASTEXITCODE){throw "compile failed: $platform"}
 jar --create --date=2026-12-28T00:00:00Z --file "dist/Vesper-Pacing-$Version-$platform-1.21.1.jar" -C $out .
 if($LASTEXITCODE){throw "jar failed"}
}



