"""Static checks only; this does not replace an Xcode build or XCTest run."""
import json
import plistlib
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
local_packages = ROOT / ".validation" / "python"
if local_packages.exists():
    sys.path.insert(0, str(local_packages))

from openstep_parser import OpenStepDecoder
from tree_sitter import Language, Parser
import tree_sitter_swift

project = OpenStepDecoder.ParseFromString(
    (ROOT / "PokeCatch.xcodeproj/project.pbxproj").read_text(encoding="utf-8")
)
objects = project["objects"]
assert project["rootObject"] in objects

reference_keys = {
    "fileRef", "children", "files", "buildConfigurationList", "buildConfigurations",
    "buildPhases", "dependencies", "productReference", "containerPortal",
    "remoteGlobalIDString", "target", "targetProxy", "mainGroup", "productRefGroup", "targets",
}
for identifier, obj in objects.items():
    for key in reference_keys:
        value = obj.get(key)
        if value is not None:
            for ref in value if isinstance(value, list) else [value]:
                assert ref in objects, f"Missing project reference: {identifier}.{key} -> {ref}"

def check_files(group_id, directory):
    group = objects[group_id]
    directory = directory / group.get("path", "")
    for child_id in group.get("children", []):
        child = objects[child_id]
        if child["isa"] == "PBXGroup":
            check_files(child_id, directory)
        elif child.get("sourceTree") == "<group>":
            assert (directory / child["path"]).exists(), child["path"]

check_files(objects[project["rootObject"]]["mainGroup"], ROOT)
app_target = next(obj for obj in objects.values()
                  if obj.get("isa") == "PBXNativeTarget" and obj.get("name") == "PokeCatch")
compiled = set()
resources = set()
for phase_id in app_target["buildPhases"]:
    phase = objects[phase_id]
    destination = compiled if phase["isa"] == "PBXSourcesBuildPhase" else resources
    for build_id in phase.get("files", []):
        destination.add(objects[objects[build_id]["fileRef"]]["path"])
assert compiled == {source.name for source in (ROOT / "PokeCatch").glob("*.swift")}
assert {"game-speed.js", "script-loader.js", "Assets.xcassets"} <= resources
parser = Parser(Language(tree_sitter_swift.language()))
sources = sorted((ROOT / "PokeCatch").glob("*.swift")) + sorted((ROOT / "PokeCatchTests").glob("*.swift"))
for source in sources:
    tree = parser.parse(source.read_bytes())
    errors = []
    def visit(node):
        if node.is_error or node.is_missing:
            errors.append(f"{source.name}:{node.start_point.row + 1}: {node.type}")
        for child in node.children:
            visit(child)
    visit(tree.root_node)
    assert not errors, "\n".join(errors)

with (ROOT / "PokeCatch/Info.plist").open("rb") as stream:
    info = plistlib.load(stream)
assert "NSAllowsArbitraryLoads" not in str(info), "TLS/ATS must stay enabled"
scheme = ET.parse(ROOT / "PokeCatch.xcodeproj/xcshareddata/xcschemes/PokeCatch.xcscheme")
for reference in scheme.findall(".//BuildableReference"):
    assert reference.attrib["BlueprintIdentifier"] in objects
for contents in (ROOT / "PokeCatch/Assets.xcassets").rglob("Contents.json"):
    asset = json.loads(contents.read_text(encoding="utf-8"))
    for image in asset.get("images", []):
        if "filename" in image:
            assert (contents.parent / image["filename"]).is_file()
print(f"PASS: {len(sources)} Swift files parsed; project references, plist, scheme, assets valid.")
print("NOT RUN: Swift type checking, Xcode build, XCTest, simulator and iPhone verification.")
