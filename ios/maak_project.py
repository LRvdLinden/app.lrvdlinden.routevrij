#!/usr/bin/env python3
"""Maakt Routevrij.xcodeproj. Versie en build staan hieronder en gelden voor alle targets.  python3 maak_project.py
De mappen App, Widget, Watch en Gedeeld zijn gesynchroniseerd (Xcode 16+): nieuwe bestanden komen vanzelf in het project."""
import hashlib, pathlib
VERSIE, BUILD = "1.0.0", 2
CARPLAY = True   # recht op CarPlay-navigatie; zet op False als Apple het voor deze app-ID nog niet heeft aangezet, zie CARPLAY.md
TEAM, BUNDLE = "EU3UY476T6", "app.lrvdlinden.routevrij"
HIER = pathlib.Path(__file__).resolve().parent
objecten = {}

def i(naam): return hashlib.sha256(naam.encode()).hexdigest()[:24].upper()
def q(v):
    if isinstance(v, (list, tuple)): return "(" + "".join(f"{q(x)}, " for x in v) + ")"
    if isinstance(v, dict): return "{" + " ".join(f"{q(k)} = {q(x)};" for k, x in v.items()) + "}"
    s = str(v)
    return s if s and all(c.isascii() and (c.isalnum() or c in "_./") for c in s) else '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'
def o(naam, isa, **v): objecten[i(naam)] = (isa, v); return i(naam)

def config(naam, basis, debug=(), release=()):
    ids = [o(f"{naam}.{k}", "XCBuildConfiguration", buildSettings=dict(basis) | dict(x), name=k) for k, x in (("Debug", debug), ("Release", release))]
    return o(f"{naam}.lijst", "XCConfigurationList", buildConfigurations=ids, defaultConfigurationIsVisible=0, defaultConfigurationName="Release")

PROJECT = {"ALWAYS_SEARCH_USER_PATHS": "NO", "CLANG_ENABLE_MODULES": "YES", "CLANG_ENABLE_OBJC_ARC": "YES", "COPY_PHASE_STRIP": "NO", "ENABLE_STRICT_OBJC_MSGSEND": "YES",
    "ENABLE_USER_SCRIPT_SANDBOXING": "YES", "GCC_NO_COMMON_BLOCKS": "YES", "LOCALIZATION_PREFERS_STRING_CATALOGS": "YES", "SWIFT_EMIT_LOC_STRINGS": "YES", "SWIFT_VERSION": "5.0",
    "IPHONEOS_DEPLOYMENT_TARGET": "17.0", "WATCHOS_DEPLOYMENT_TARGET": "10.0", "SDKROOT": "iphoneos", "DEVELOPMENT_TEAM": TEAM, "MARKETING_VERSION": VERSIE, "CURRENT_PROJECT_VERSION": BUILD}
DEBUG = {"DEBUG_INFORMATION_FORMAT": "dwarf", "ENABLE_TESTABILITY": "YES", "GCC_OPTIMIZATION_LEVEL": 0, "ONLY_ACTIVE_ARCH": "YES", "SWIFT_ACTIVE_COMPILATION_CONDITIONS": "DEBUG $(inherited)", "SWIFT_OPTIMIZATION_LEVEL": "-Onone"}
RELEASE = {"DEBUG_INFORMATION_FORMAT": "dwarf-with-dsym", "ENABLE_NS_ASSERTIONS": "NO", "SWIFT_COMPILATION_MODE": "wholemodule", "VALIDATE_PRODUCT": "YES"}

def instellingen(bundle, plist, paden, familie):
    return {"CODE_SIGN_STYLE": "Automatic", "DEVELOPMENT_TEAM": TEAM, "MARKETING_VERSION": VERSIE, "CURRENT_PROJECT_VERSION": BUILD, "PRODUCT_BUNDLE_IDENTIFIER": bundle, "PRODUCT_NAME": "$(TARGET_NAME)",
        "GENERATE_INFOPLIST_FILE": "YES", "INFOPLIST_FILE": f"Config/{plist}-Info.plist", "CODE_SIGN_ENTITLEMENTS": f"Config/{plist}.entitlements", "INFOPLIST_KEY_CFBundleDisplayName": "Routevrij",
        "INFOPLIST_KEY_LSApplicationCategoryType": "public.app-category.navigation", "INFOPLIST_KEY_NSHumanReadableCopyright": "© 2026 PixelForges", "LD_RUNPATH_SEARCH_PATHS": paden, "TARGETED_DEVICE_FAMILY": familie}
DRAAI = "UIInterfaceOrientationPortrait UIInterfaceOrientationLandscapeLeft UIInterfaceOrientationLandscapeRight"
UIT = ["$(inherited)", "@executable_path/Frameworks"]
T = {
 "Routevrij": ("App", "com.apple.product-type.application", "Routevrij.app", "wrapper.application", instellingen(BUNDLE, "App", UIT, "1,2") | {
    "IPHONEOS_DEPLOYMENT_TARGET": "17.0", "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon", "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor", "ENABLE_PREVIEWS": "YES",
    "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents": "YES", "INFOPLIST_KEY_UISupportedInterfaceOrientations_iPhone": "UIInterfaceOrientationPortrait",
    "INFOPLIST_KEY_UISupportedInterfaceOrientations_iPad": DRAAI + " UIInterfaceOrientationPortraitUpsideDown", "SUPPORTS_MACCATALYST": "NO"}),
 "RoutevrijWidget": ("Widget", "com.apple.product-type.app-extension", "RoutevrijWidget.appex", "wrapper.app-extension", instellingen(BUNDLE + ".widget", "Widget", UIT + ["@executable_path/../../Frameworks"], "1,2") | {
    "IPHONEOS_DEPLOYMENT_TARGET": "17.0", "SKIP_INSTALL": "YES", "APPLICATION_EXTENSION_API_ONLY": "YES", "SUPPORTS_MACCATALYST": "NO"}),
 "RoutevrijWatch": ("Watch", "com.apple.product-type.application", "RoutevrijWatch.app", "wrapper.application", instellingen(BUNDLE + ".watchkitapp", "Watch", UIT, "4") | {
    "SDKROOT": "watchos", "WATCHOS_DEPLOYMENT_TARGET": "10.0", "SKIP_INSTALL": "YES", "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon", "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
    "INFOPLIST_KEY_UISupportedInterfaceOrientations": "UIInterfaceOrientationPortrait UIInterfaceOrientationPortraitUpsideDown"}),
}

mappen = [o(f"map.{m}", "PBXFileSystemSynchronizedRootGroup", path=m, sourceTree="<group>") for m in ("App", "Gedeeld", "Widget", "Watch", "Config")]
for t, (_, _, product, soort, _) in T.items():
    o(f"product.{t}", "PBXFileReference", explicitFileType=soort, includeInIndex=0, path=product, sourceTree="BUILT_PRODUCTS_DIR")
producten = o("producten", "PBXGroup", children=[i(f"product.{t}") for t in T], name="Products", sourceTree="<group>")
hoofd = o("hoofd", "PBXGroup", children=mappen + [producten], sourceTree="<group>")

for t, (m, soort, product, _, inst) in T.items():
    fasen = [o(f"{t}.{k}", isa, buildActionMask=2147483647, files=[], runOnlyForDeploymentPostprocessing=0) for k, isa in (("bron", "PBXSourcesBuildPhase"), ("kader", "PBXFrameworksBuildPhase"), ("bronnen", "PBXResourcesBuildPhase"))]
    hangt = []
    if t == "Routevrij":
        for ander, naam, pad, plek in (("RoutevrijWidget", "Embed Foundation Extensions", "", 13), ("RoutevrijWatch", "Embed Watch Content", "$(CONTENTS_FOLDER_PATH)/Watch", 16)):
            b = o(f"embed.{ander}.bestand", "PBXBuildFile", fileRef=i(f"product.{ander}"), settings={"ATTRIBUTES": ["RemoveHeadersOnCopy"]})
            fasen.append(o(f"embed.{ander}", "PBXCopyFilesBuildPhase", buildActionMask=2147483647, dstPath=pad, dstSubfolderSpec=plek, files=[b], name=naam, runOnlyForDeploymentPostprocessing=0))
            p = o(f"proxy.{ander}", "PBXContainerItemProxy", containerPortal=i("project"), proxyType=1, remoteGlobalIDString=i(ander), remoteInfo=ander)
            hangt.append(o(f"hangt.{ander}", "PBXTargetDependency", target=i(ander), targetProxy=p))
    o(t, "PBXNativeTarget", buildConfigurationList=config(t, inst), buildPhases=fasen, buildRules=[], dependencies=hangt, fileSystemSynchronizedGroups=[i(f"map.{m}"), i("map.Gedeeld")],
      name=t, packageProductDependencies=[], productName=t, productReference=i(f"product.{t}"), productType=soort)

o("project", "PBXProject", attributes={"BuildIndependentTargetsInParallel": 1, "LastSwiftUpdateCheck": 1600, "LastUpgradeCheck": 1600, "TargetAttributes": {i(t): {"CreatedOnToolsVersion": "16.0"} for t in T}},
  buildConfigurationList=config("projectconfig", PROJECT, DEBUG, RELEASE), developmentRegion="nl", hasScannedForEncodings=0, knownRegions=["nl", "de", "fr", "en", "Base"], mainGroup=hoofd,
  minimizedProjectReferenceProxies=1, preferredProjectObjectVersion=77, productRefGroup=producten, projectDirPath="", projectRoot="", targets=[i(t) for t in T])

regels = ["// !$*UTF8*$!", "{", "\tarchiveVersion = 1;", "\tclasses = {", "\t};", "\tobjectVersion = 77;", "\tobjects = {"]
for isa in sorted({x[0] for x in objecten.values()}):
    regels.append(f"\n/* Begin {isa} section */")
    for k, (s, v) in sorted(objecten.items()):
        if s == isa: regels.append(f"\t\t{k} = {{isa = {isa}; " + " ".join(f"{a} = {q(b)};" for a, b in v.items()) + "};")
    regels.append(f"/* End {isa} section */")
regels += ["\t};", f"\trootObject = {i('project')};", "}", ""]
P = HIER / "Routevrij.xcodeproj"; (P / "xcshareddata/xcschemes").mkdir(parents=True, exist_ok=True); (P / "project.xcworkspace").mkdir(exist_ok=True)
(P / "project.pbxproj").write_text("\n".join(regels), encoding="utf-8")
(P / "project.xcworkspace/contents.xcworkspacedata").write_text('<?xml version="1.0" encoding="UTF-8"?>\n<Workspace version="1.0"><FileRef location="self:"></FileRef></Workspace>\n')
for t in ("Routevrij", "RoutevrijWatch"):
    ref = f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{i(t)}" BuildableName="{T[t][2]}" BlueprintName="{t}" ReferencedContainer="container:Routevrij.xcodeproj"></BuildableReference>'
    run = f'<BuildableProductRunnable runnableDebuggingMode="0">{ref}</BuildableProductRunnable>'
    (P / f"xcshareddata/xcschemes/{t}.xcscheme").write_text(f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1600" version="1.7">
   <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{ref}</BuildActionEntry></BuildActionEntries></BuildAction>
   <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES"></TestAction>
   <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES">{run}</LaunchAction>
   <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES">{run}</ProfileAction>
   <AnalyzeAction buildConfiguration="Debug"></AnalyzeAction>
   <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"></ArchiveAction>
</Scheme>
''', encoding="utf-8")
e = HIER / "Config/App.entitlements"; t = e.read_text(encoding="utf-8"); recht = "\t<key>com.apple.developer.carplay-maps</key>\n\t<true/>\n"
e.write_text(t.replace(recht, "").replace("<dict>\n", "<dict>\n" + (recht if CARPLAY else ""), 1), encoding="utf-8")
# Apple weigert app-iconen met een alfakanaal. Byte 25 van een PNG is het kleurtype: 2 is RGB zonder alfa.
for f in HIER.glob("**/*.appiconset/*.png"):
    if f.read_bytes()[25] != 2: raise SystemExit(f"{f.relative_to(HIER)} heeft een alfakanaal; Apple keurt dat af")
print(f"Routevrij {VERSIE} ({BUILD}): {len(objecten)} objecten")
