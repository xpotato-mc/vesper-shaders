param(
 [string]$GameHome="$env:APPDATA/.minecraft",
 [string]$FabricClient="$PSScriptRoot/../client.jar",
 [string]$ModMenu="$PSScriptRoot/../modmenu-11.0.3.jar",
 [string]$Version="0.1.0"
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
$jars = @()
foreach($platform in 'neoforge','fabric'){
 $out="build/$platform-$([guid]::NewGuid().ToString('N'))"
 New-Item -ItemType Directory -Force "$out/META-INF"|Out-Null
 $cp=$base.Clone()
 $cp+=@(Get-ChildItem "$lib/com/mojang/brigadier","$lib/com/mojang/datafixerupper","$lib/org/joml/joml","$lib/com/google/guava/guava" -Recurse -Filter "*.jar" | Select-Object -ExpandProperty FullName)
 New-Item -ItemType Directory -Force "$out/assets/vesper_pacing/lang"|Out-Null
 Copy-Item "lang/*.json" "$out/assets/vesper_pacing/lang/"
 $sources=@("Settings.java","FramePacer.java")
 if($platform -eq 'neoforge'){
  $cp+=@("$lib/net/minecraft/client/1.21.1-20240808.144430/client-1.21.1-20240808.144430-srg.jar","$lib/net/neoforged/fancymodloader/loader/4.0.45/loader-4.0.45.jar","$lib/net/fabricmc/sponge-mixin/0.16.4+mixin.0.8.7/sponge-mixin-0.16.4+mixin.0.8.7.jar","build/META-INF/jarjar/mixinextras-neoforge-0.5.5.jar",$neo,"$lib/net/neoforged/mergetool/2.0.0/mergetool-2.0.0-api.jar")
  $sources+=@("NeoEntry.java","PacingScreen.java","PacingMixin.java")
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
  $cp+=@($FabricClient,$ModMenu,"$lib/net/fabricmc/sponge-mixin/0.17.4+mixin.0.8.7/sponge-mixin-0.17.4+mixin.0.8.7.jar","build/META-INF/jars/mixinextras-fabric-0.5.5.jar")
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
  $sources+=@("build/PacingMixin.java","MenuEntry.java","build/PacingScreen.java")
  # Intermediary mappings for Minecraft 1.21.1. Replace whole identifiers only.
  $ui=Get-Content PacingScreen.java -Raw
  $ui=$ui -replace 'import net\.minecraft\..*\.(GuiGraphics|Screen|Component|EditBox|Button);','import net.minecraft.$1;'
  $names=@{
    Screen='class_437'; GuiGraphics='class_332'; Component='class_2561'; EditBox='class_342'; Button='class_4185'
    literal='method_43470'; translatable='method_43471'; init='method_25426'; onClose='method_25419'
    addRenderableWidget='method_37063'; builder='method_46430'; bounds='method_46434'; build='method_46431'
    setMessage='method_25355'; setValue='method_1852'; setResponder='method_1863'; render='method_25394'
    drawCenteredString='method_27534'; setScreen='method_1507'; title='field_22785'; font='field_22793'
    width='field_22789'; height='field_22790'; active='field_22763'
  }
  $ui=$ui.Replace('minecraft.setScreen','field_22787.setScreen')
  foreach($key in $names.Keys){
    $ui=$ui -creplace ("\b"+$key+"\b"),$names[$key]
  }
  $ui|Set-Content build/PacingScreen.java -Encoding utf8NoBOM
  @"
{"schemaVersion":1,"id":"vesper_pacing","name":"Vesper Pacing","version":"$Version","environment":"client","entrypoints":{"modmenu":["dev.vesper.pacing.MenuEntry"]},"suggests":{"modmenu":"*"},"license":"All Rights Reserved","mixins":["vesper_pacing.mixins.json"],"depends":{"minecraft":"1.21.1","java":">=21","fabricloader":">=0.19.5"}}
"@|Set-Content "$out/fabric.mod.json" -Encoding utf8NoBOM
 }
 '{"required":false,"package":"dev.vesper.pacing.mixin","compatibilityLevel":"JAVA_21","client":["PacingMixin"]}'|Set-Content "$out/vesper_pacing.mixins.json" -Encoding utf8NoBOM
 javac -encoding UTF-8 -proc:none --release 21 -cp ($cp -join [IO.Path]::PathSeparator) -d $out @sources
 if($LASTEXITCODE){throw "compile failed: $platform"}
 jar --create --date=2026-12-28T00:00:00Z --file "dist/vesper-pacing-$platform-1.21.1-$Version.jar" -C $out .
 if($LASTEXITCODE){throw "jar failed"}
 $jars += "dist/vesper-pacing-$platform-1.21.1-$Version.jar"
}
python ../tools/check_jar.py --tag "pacing-v$Version" @jars
if($LASTEXITCODE){throw "Pacing JAR validation failed"}
