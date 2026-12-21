#!/usr/bin/env python3
"""Generate AppHost/Assets.xcassets and LoafClock.xcodeproj (App + Live Activity Widget Extension)."""
import json
import math
import os
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent


def generate_assets():
    assets = ROOT / "AppHost" / "Assets.xcassets"
    (assets / "AppIcon.appiconset").mkdir(parents=True, exist_ok=True)
    (assets / "AccentColor.colorset").mkdir(parents=True, exist_ok=True)
    (assets / "LaunchBackground.colorset").mkdir(parents=True, exist_ok=True)

    (assets / "Contents.json").write_text(
        json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n"
    )

    # AccentColor: warm crust orange (#D96B27)
    (assets / "AccentColor.colorset" / "Contents.json").write_text(
        json.dumps(
            {
                "colors": [
                    {
                        "color": {
                            "color-space": "srgb",
                            "components": {
                                "alpha": "1.000",
                                "blue": "0.153",
                                "green": "0.420",
                                "red": "0.851",
                            },
                        },
                        "idiom": "universal",
                    }
                ],
                "info": {"author": "xcode", "version": 1},
            },
            indent=2,
        )
        + "\n"
    )

    # LaunchBackground: subtle warm flour cream (light) / warm charcoal (dark)
    (assets / "LaunchBackground.colorset" / "Contents.json").write_text(
        json.dumps(
            {
                "colors": [
                    {
                        "color": {
                            "color-space": "srgb",
                            "components": {
                                "alpha": "1.000",
                                "blue": "0.945",
                                "green": "0.969",
                                "red": "0.984",
                            },
                        },
                        "idiom": "universal",
                    },
                    {
                        "appearances": [{"appearance": "luminosity", "value": "dark"}],
                        "color": {
                            "color-space": "srgb",
                            "components": {
                                "alpha": "1.000",
                                "blue": "0.090",
                                "green": "0.098",
                                "red": "0.110",
                            },
                        },
                        "idiom": "universal",
                    },
                ],
                "info": {"author": "xcode", "version": 1},
            },
            indent=2,
        )
        + "\n"
    )

    # Minimalist Apple-HIG AppIcon (1024x1024): warm crust circle + clean clock dial ticks & scoring ear
    size = 1024
    img = Image.new("RGB", (size, size), (249, 243, 234))
    draw = ImageDraw.Draw(img)

    cx, cy = size // 2, size // 2
    # Outer warm terracotta ring
    r_outer = 370
    draw.ellipse(
        (cx - r_outer, cy - r_outer, cx + r_outer, cy + r_outer),
        fill=(210, 108, 44),
    )
    # Inner crust highlight ring
    r_mid = 322
    draw.ellipse(
        (cx - r_mid, cy - r_mid, cx + r_mid, cy + r_mid),
        fill=(232, 146, 74),
    )
    # Warm cream dial face
    r_face = 286
    draw.ellipse(
        (cx - r_face, cy - r_face, cx + r_face, cy + r_face),
        fill=(252, 247, 239),
    )

    # 12 clean minimalist hour ticks
    for i in range(12):
        angle = math.radians(i * 30 - 90)
        inner = 232 if i % 3 == 0 else 248
        outer = 266
        w = 14 if i % 3 == 0 else 8
        x1 = cx + inner * math.cos(angle)
        y1 = cy + inner * math.sin(angle)
        x2 = cx + outer * math.cos(angle)
        y2 = cy + outer * math.sin(angle)
        draw.line((x1, y1, x2, y2), fill=(184, 88, 34), width=w)

    # Sourdough leaf/ear scoring arc at bottom
    draw.arc(
        (cx - 165, cy - 110, cx + 165, cy + 200),
        start=28,
        end=152,
        fill=(217, 126, 62),
        width=18,
    )

    # Clock hands (10:10 aesthetic)
    hour_ang = math.radians(-150)
    min_ang = math.radians(-30)
    draw.line(
        (cx, cy, cx + 135 * math.cos(hour_ang), cy + 135 * math.sin(hour_ang)),
        fill=(72, 42, 24),
        width=26,
    )
    draw.line(
        (cx, cy, cx + 195 * math.cos(min_ang), cy + 195 * math.sin(min_ang)),
        fill=(210, 108, 44),
        width=20,
    )
    draw.ellipse((cx - 24, cy - 24, cx + 24, cy + 24), fill=(72, 42, 24))

    icon_path = assets / "AppIcon.appiconset" / "AppIcon.png"
    img.save(icon_path, "PNG")

    (assets / "AppIcon.appiconset" / "Contents.json").write_text(
        json.dumps(
            {
                "images": [
                    {
                        "filename": "AppIcon.png",
                        "idiom": "universal",
                        "platform": "ios",
                        "size": "1024x1024",
                    }
                ],
                "info": {"author": "xcode", "version": 1},
            },
            indent=2,
        )
        + "\n"
    )


def generate_xcodeproj():
    proj_dir = ROOT / "LoafClock.xcodeproj"
    schemes_dir = proj_dir / "xcshareddata" / "xcschemes"
    schemes_dir.mkdir(parents=True, exist_ok=True)

    pbxproj = """// !$*UTF8*$!
{
	archiveVersion = 1;
	classes = {
	};
	objectVersion = 56;
	objects = {

/* Begin PBXBuildFile section */
		AA0000010000000000000001 /* LoafClockAppEntry.swift in Sources */ = {isa = PBXBuildFile; fileRef = BB0000010000000000000001 /* LoafClockAppEntry.swift */; };
		AA0000010000000000000002 /* Assets.xcassets in Resources */ = {isa = PBXBuildFile; fileRef = BB0000010000000000000002 /* Assets.xcassets */; };
		AA0000010000000000000003 /* LoafClockCore in Frameworks */ = {isa = PBXBuildFile; productRef = PP0000010000000000000001 /* LoafClockCore */; };
		AA0000010000000000000004 /* LoafClockUI in Frameworks */ = {isa = PBXBuildFile; productRef = PP0000010000000000000002 /* LoafClockUI */; };
		AA0000010000000000000005 /* LoafClockWidget.appex in Embed Foundation Extensions */ = {isa = PBXBuildFile; fileRef = BB0000020000000000000002 /* LoafClockWidget.appex */; settings = {ATTRIBUTES = (RemoveHeadersOnCopy, ); }; };
		AA0000020000000000000001 /* LoafClockWidgetBundle.swift in Sources */ = {isa = PBXBuildFile; fileRef = BB0000010000000000000003 /* LoafClockWidgetBundle.swift */; };
		AA0000020000000000000002 /* LoafClockLiveActivity in Frameworks */ = {isa = PBXBuildFile; productRef = PP0000020000000000000001 /* LoafClockLiveActivity */; };
/* End PBXBuildFile section */

/* Begin PBXContainerItemProxy section */
		CC0000010000000000000001 /* PBXContainerItemProxy */ = {
			isa = PBXContainerItemProxy;
			containerPortal = 990000010000000000000001 /* Project object */;
			proxyType = 1;
			remoteGlobalIDString = TT0000020000000000000001;
			remoteInfo = LoafClockWidget;
		};
/* End PBXContainerItemProxy section */

/* Begin PBXCopyFilesBuildPhase section */
		CP0000010000000000000001 /* Embed Foundation Extensions */ = {
			isa = PBXCopyFilesBuildPhase;
			buildActionMask = 2147483647;
			dstPath = "";
			dstSubfolderSpec = 13;
			files = (
				AA0000010000000000000005 /* LoafClockWidget.appex in Embed Foundation Extensions */,
			);
			name = "Embed Foundation Extensions";
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXCopyFilesBuildPhase section */

/* Begin PBXFileReference section */
		BB0000010000000000000001 /* LoafClockAppEntry.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = LoafClockAppEntry.swift; sourceTree = "<group>"; };
		BB0000010000000000000002 /* Assets.xcassets */ = {isa = PBXFileReference; lastKnownFileType = folder.assetcatalog; path = Assets.xcassets; sourceTree = "<group>"; };
		BB0000010000000000000003 /* LoafClockWidgetBundle.swift */ = {isa = PBXFileReference; lastKnownFileType = sourcecode.swift; path = LoafClockWidgetBundle.swift; sourceTree = "<group>"; };
		BB0000010000000000000004 /* Info.plist */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = Info.plist; sourceTree = "<group>"; };
		BB0000010000000000000005 /* WidgetInfo.plist */ = {isa = PBXFileReference; lastKnownFileType = text.plist.xml; path = WidgetInfo.plist; sourceTree = "<group>"; };
		BB0000010000000000000006 /* LoafClock.storekit */ = {isa = PBXFileReference; lastKnownFileType = text; path = LoafClock.storekit; sourceTree = "<group>"; };
		BB0000020000000000000001 /* LoafClock.app */ = {isa = PBXFileReference; explicitFileType = wrapper.application; includeInIndex = 0; path = LoafClock.app; sourceTree = BUILT_PRODUCTS_DIR; };
		BB0000020000000000000002 /* LoafClockWidget.appex */ = {isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = LoafClockWidget.appex; sourceTree = BUILT_PRODUCTS_DIR; };
/* End PBXFileReference section */

/* Begin PBXFrameworksBuildPhase section */
		FF0000010000000000000001 /* Frameworks */ = {
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
				AA0000010000000000000003 /* LoafClockCore in Frameworks */,
				AA0000010000000000000004 /* LoafClockUI in Frameworks */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
		FF0000020000000000000001 /* Frameworks */ = {
			isa = PBXFrameworksBuildPhase;
			buildActionMask = 2147483647;
			files = (
				AA0000020000000000000002 /* LoafClockLiveActivity in Frameworks */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXFrameworksBuildPhase section */

/* Begin PBXGroup section */
		GG0000010000000000000001 = {
			isa = PBXGroup;
			children = (
				GG0000010000000000000002 /* AppHost */,
				GG0000010000000000000003 /* Products */,
			);
			sourceTree = "<group>";
		};
		GG0000010000000000000002 /* AppHost */ = {
			isa = PBXGroup;
			children = (
				BB0000010000000000000001 /* LoafClockAppEntry.swift */,
				BB0000010000000000000003 /* LoafClockWidgetBundle.swift */,
				BB0000010000000000000002 /* Assets.xcassets */,
				BB0000010000000000000004 /* Info.plist */,
				BB0000010000000000000005 /* WidgetInfo.plist */,
				BB0000010000000000000006 /* LoafClock.storekit */,
			);
			path = AppHost;
			sourceTree = "<group>";
		};
		GG0000010000000000000003 /* Products */ = {
			isa = PBXGroup;
			children = (
				BB0000020000000000000001 /* LoafClock.app */,
				BB0000020000000000000002 /* LoafClockWidget.appex */,
			);
			name = Products;
			sourceTree = "<group>";
		};
/* End PBXGroup section */

/* Begin PBXNativeTarget section */
		TT0000010000000000000001 /* LoafClock */ = {
			isa = PBXNativeTarget;
			buildConfigurationList = CL0000010000000000000002 /* Build configuration list for PBXNativeTarget "LoafClock" */;
			buildPhases = (
				SS0000010000000000000001 /* Sources */,
				FF0000010000000000000001 /* Frameworks */,
				RR0000010000000000000001 /* Resources */,
				CP0000010000000000000001 /* Embed Foundation Extensions */,
			);
			buildRules = (
			);
			dependencies = (
				DD0000010000000000000001 /* PBXTargetDependency */,
			);
			name = LoafClock;
			packageProductDependencies = (
				PP0000010000000000000001 /* LoafClockCore */,
				PP0000010000000000000002 /* LoafClockUI */,
			);
			productName = LoafClock;
			productReference = BB0000020000000000000001 /* LoafClock.app */;
			productType = "com.apple.product-type.application";
		};
		TT0000020000000000000001 /* LoafClockWidget */ = {
			isa = PBXNativeTarget;
			buildConfigurationList = CL0000010000000000000003 /* Build configuration list for PBXNativeTarget "LoafClockWidget" */;
			buildPhases = (
				SS0000020000000000000001 /* Sources */,
				FF0000020000000000000001 /* Frameworks */,
			);
			buildRules = (
			);
			dependencies = (
			);
			name = LoafClockWidget;
			packageProductDependencies = (
				PP0000020000000000000001 /* LoafClockLiveActivity */,
			);
			productName = LoafClockWidget;
			productReference = BB0000020000000000000002 /* LoafClockWidget.appex */;
			productType = "com.apple.product-type.app-extension";
		};
/* End PBXNativeTarget section */

/* Begin PBXProject section */
		990000010000000000000001 /* Project object */ = {
			isa = PBXProject;
			attributes = {
				BuildIndependentTargetsInParallel = 1;
				LastSwiftUpdateCheck = 1600;
				LastUpgradeCheck = 1600;
				TargetAttributes = {
					TT0000010000000000000001 = {
						CreatedOnToolsVersion = 16.0;
					};
					TT0000020000000000000001 = {
						CreatedOnToolsVersion = 16.0;
					};
				};
			};
			buildConfigurationList = CL0000010000000000000001 /* Build configuration list for PBXProject "LoafClock" */;
			compatibilityVersion = "Xcode 14.0";
			developmentRegion = en;
			hasScannedForEncodings = 0;
			knownRegions = (
				en,
				Base,
			);
			mainGroup = GG0000010000000000000001;
			packageReferences = (
				PK0000010000000000000001 /* XCLocalSwiftPackageReference "." */,
			);
			productRefGroup = GG0000010000000000000003 /* Products */;
			projectDirPath = "";
			projectRoot = "";
			targets = (
				TT0000010000000000000001 /* LoafClock */,
				TT0000020000000000000001 /* LoafClockWidget */,
			);
		};
/* End PBXProject section */

/* Begin PBXResourcesBuildPhase section */
		RR0000010000000000000001 /* Resources */ = {
			isa = PBXResourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				AA0000010000000000000002 /* Assets.xcassets in Resources */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXResourcesBuildPhase section */

/* Begin PBXSourcesBuildPhase section */
		SS0000010000000000000001 /* Sources */ = {
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				AA0000010000000000000001 /* LoafClockAppEntry.swift in Sources */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
		SS0000020000000000000001 /* Sources */ = {
			isa = PBXSourcesBuildPhase;
			buildActionMask = 2147483647;
			files = (
				AA0000020000000000000001 /* LoafClockWidgetBundle.swift in Sources */,
			);
			runOnlyForDeploymentPostprocessing = 0;
		};
/* End PBXSourcesBuildPhase section */

/* Begin PBXTargetDependency section */
		DD0000010000000000000001 /* PBXTargetDependency */ = {
			isa = PBXTargetDependency;
			target = TT0000020000000000000001 /* LoafClockWidget */;
			targetProxy = CC0000010000000000000001 /* PBXContainerItemProxy */;
		};
/* End PBXTargetDependency section */

/* Begin XCBuildConfiguration section */
		BC0000010000000000000001 /* Debug */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				CODE_SIGN_STYLE = Automatic;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = dwarf;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				ENABLE_TESTABILITY = YES;
				GCC_OPTIMIZATION_LEVEL = 0;
				IPHONEOS_DEPLOYMENT_TARGET = 17.0;
				MTL_ENABLE_DEBUG_INFO = INCLUDE_SOURCE;
				ONLY_ACTIVE_ARCH = YES;
				SDKROOT = iphoneos;
				SWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;
				SWIFT_OPTIMIZATION_LEVEL = "-Onone";
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = "1,2";
			};
			name = Debug;
		};
		BC0000010000000000000002 /* Release */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				ALWAYS_SEARCH_USER_PATHS = NO;
				CLANG_ENABLE_MODULES = YES;
				CLANG_ENABLE_OBJC_ARC = YES;
				CODE_SIGN_STYLE = Automatic;
				COPY_PHASE_STRIP = NO;
				DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym";
				ENABLE_NS_ASSERTIONS = NO;
				ENABLE_STRICT_OBJC_MSGSEND = YES;
				IPHONEOS_DEPLOYMENT_TARGET = 17.0;
				SDKROOT = iphoneos;
				SWIFT_COMPILATION_MODE = wholemodule;
				SWIFT_VERSION = 5.0;
				TARGETED_DEVICE_FAMILY = "1,2";
				VALIDATE_PRODUCT = YES;
			};
			name = Release;
		};
		BC0000020000000000000001 /* Debug */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				ASSETCATALOG_COMPILER_ACCENT_COLOR_NAME = AccentColor;
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = AppHost/Info.plist;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 1.0.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.loafclock.app;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_EMIT_LOC_STRINGS = YES;
			};
			name = Debug;
		};
		BC0000020000000000000002 /* Release */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				ASSETCATALOG_COMPILER_ACCENT_COLOR_NAME = AccentColor;
				ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = AppHost/Info.plist;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
				);
				MARKETING_VERSION = 1.0.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.loafclock.app;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SWIFT_EMIT_LOC_STRINGS = YES;
			};
			name = Release;
		};
		BC0000030000000000000001 /* Debug */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				APPLICATION_EXTENSION_API_ONLY = YES;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = AppHost/WidgetInfo.plist;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
					"@executable_path/../../Frameworks",
				);
				MARKETING_VERSION = 1.0.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.loafclock.app.widget;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SKIP_INSTALL = YES;
				SWIFT_EMIT_LOC_STRINGS = YES;
			};
			name = Debug;
		};
		BC0000030000000000000002 /* Release */ = {
			isa = XCBuildConfiguration;
			buildSettings = {
				APPLICATION_EXTENSION_API_ONLY = YES;
				CURRENT_PROJECT_VERSION = 1;
				GENERATE_INFOPLIST_FILE = NO;
				INFOPLIST_FILE = AppHost/WidgetInfo.plist;
				LD_RUNPATH_SEARCH_PATHS = (
					"$(inherited)",
					"@executable_path/Frameworks",
					"@executable_path/../../Frameworks",
				);
				MARKETING_VERSION = 1.0.0;
				PRODUCT_BUNDLE_IDENTIFIER = com.loafclock.app.widget;
				PRODUCT_NAME = "$(TARGET_NAME)";
				SKIP_INSTALL = YES;
				SWIFT_EMIT_LOC_STRINGS = YES;
			};
			name = Release;
		};
/* End XCBuildConfiguration section */

/* Begin XCConfigurationList section */
		CL0000010000000000000001 /* Build configuration list for PBXProject "LoafClock" */ = {
			isa = XCConfigurationList;
			buildConfigurations = (
				BC0000010000000000000001 /* Debug */,
				BC0000010000000000000002 /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		};
		CL0000010000000000000002 /* Build configuration list for PBXNativeTarget "LoafClock" */ = {
			isa = XCConfigurationList;
			buildConfigurations = (
				BC0000020000000000000001 /* Debug */,
				BC0000020000000000000002 /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		};
		CL0000010000000000000003 /* Build configuration list for PBXNativeTarget "LoafClockWidget" */ = {
			isa = XCConfigurationList;
			buildConfigurations = (
				BC0000030000000000000001 /* Debug */,
				BC0000030000000000000002 /* Release */,
			);
			defaultConfigurationIsVisible = 0;
			defaultConfigurationName = Release;
		};
/* End XCConfigurationList section */

/* Begin XCLocalSwiftPackageReference section */
		PK0000010000000000000001 /* XCLocalSwiftPackageReference "." */ = {
			isa = XCLocalSwiftPackageReference;
			relativePath = ".";
		};
/* End XCLocalSwiftPackageReference section */

/* Begin XCSwiftPackageProductDependency section */
		PP0000010000000000000001 /* LoafClockCore */ = {
			isa = XCSwiftPackageProductDependency;
			package = PK0000010000000000000001 /* XCLocalSwiftPackageReference "." */;
			productName = LoafClockCore;
		};
		PP0000010000000000000002 /* LoafClockUI */ = {
			isa = XCSwiftPackageProductDependency;
			package = PK0000010000000000000001 /* XCLocalSwiftPackageReference "." */;
			productName = LoafClockUI;
		};
		PP0000020000000000000001 /* LoafClockLiveActivity */ = {
			isa = XCSwiftPackageProductDependency;
			package = PK0000010000000000000001 /* XCLocalSwiftPackageReference "." */;
			productName = LoafClockLiveActivity;
		};
/* End XCSwiftPackageProductDependency section */
	};
	rootObject = 990000010000000000000001 /* Project object */;
}
"""
    (proj_dir / "project.pbxproj").write_text(pbxproj)

    xcscheme = """<?xml version="1.0" encoding="UTF-8"?>
<Scheme
   LastUpgradeVersion = "1600"
   version = "1.7">
   <BuildAction
      parallelizeBuildables = "YES"
      buildImplicitDependencies = "YES">
      <BuildActionEntries>
         <BuildActionEntry
            buildForTesting = "YES"
            buildForRunning = "YES"
            buildForProfiling = "YES"
            buildForArchiving = "YES"
            buildForAnalyzing = "YES">
            <BuildableReference
               BuildableIdentifier = "primary"
               BlueprintIdentifier = "TT0000010000000000000001"
               BuildableName = "LoafClock.app"
               BlueprintName = "LoafClock"
               ReferencedContainer = "container:LoafClock.xcodeproj">
            </BuildableReference>
         </BuildActionEntry>
      </BuildActionEntries>
   </BuildAction>
   <TestAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      shouldUseLaunchSchemeArgsEnv = "YES">
      <Testables>
      </Testables>
   </TestAction>
   <LaunchAction
      buildConfiguration = "Debug"
      selectedDebuggerIdentifier = "Xcode.DebuggerFoundation.Debugger.LLDB"
      selectedLauncherIdentifier = "Xcode.DebuggerFoundation.Launcher.LLDB"
      launchStyle = "0"
      useCustomWorkingDirectory = "NO"
      ignoresPersistentStateOnLaunch = "NO"
      debugDocumentVersioning = "YES"
      debugServiceExtension = "internal"
      allowLocationSimulation = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "TT0000010000000000000001"
            BuildableName = "LoafClock.app"
            BlueprintName = "LoafClock"
            ReferencedContainer = "container:LoafClock.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
      <StoreKitConfigurationFileReference
         identifier = "../../AppHost/LoafClock.storekit">
      </StoreKitConfigurationFileReference>
   </LaunchAction>
   <ProfileAction
      buildConfiguration = "Release"
      shouldUseLaunchSchemeArgsEnv = "YES"
      savedToolIdentifier = ""
      useCustomWorkingDirectory = "NO"
      debugDocumentVersioning = "YES">
      <BuildableProductRunnable
         runnableDebuggingMode = "0">
         <BuildableReference
            BuildableIdentifier = "primary"
            BlueprintIdentifier = "TT0000010000000000000001"
            BuildableName = "LoafClock.app"
            BlueprintName = "LoafClock"
            ReferencedContainer = "container:LoafClock.xcodeproj">
         </BuildableReference>
      </BuildableProductRunnable>
   </ProfileAction>
   <AnalyzeAction
      buildConfiguration = "Debug">
   </AnalyzeAction>
   <ArchiveAction
      buildConfiguration = "Release"
      revealArchiveInOrganizer = "YES">
   </ArchiveAction>
</Scheme>
"""
    (schemes_dir / "LoafClock.xcscheme").write_text(xcscheme)
    print("Generated Assets.xcassets and LoafClock.xcodeproj successfully.")


if __name__ == "__main__":
    generate_assets()
    generate_xcodeproj()
