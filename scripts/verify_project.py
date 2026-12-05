"""Structural checks only. Run Swift/Xcode separately on macOS."""
from pathlib import Path
import plistlib
import re
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]
plist = plistlib.loads((root/'App/Info.plist').read_bytes())
assert plist['NSBluetoothAlwaysUsageDescription']
assert plist['CFBundlePackageType'] == 'APPL'
pbx = (root/'NZMixDiagnostics.xcodeproj/project.pbxproj').read_text(encoding='utf-8')
source_paths = re.findall(r'path = "([^"]+\.swift)";', pbx)
assert len(source_paths) == 4, source_paths
for path in source_paths:
    assert (root/path).is_file(), path
ids = re.findall(r'^([A-F0-9]{24}) = ', pbx, re.M)
assert len(ids) == len(set(ids)), 'duplicate PBX IDs'
refs = re.findall(r'\b[A-F0-9]{24}\b', pbx)
assert set(refs) == set(ids), 'dangling PBX references'
scheme = ET.parse(root/'NZMixDiagnostics.xcodeproj/xcshareddata/xcschemes/NZMixDiagnostics.xcscheme')
for ref in scheme.findall('.//BuildableReference'):
    assert ref.attrib['BlueprintIdentifier'] in ids
    assert ref.attrib['BlueprintName'] == 'NZMixDiagnostics'
app_code = '\n'.join(p.read_text(encoding='utf-8') for p in (root/'App').glob('*.swift'))
assert not re.search(r'\.(writeValue|setNotifyValue)\s*\(', app_code), 'unexpected transmit/subscription API'
assert app_code.count('.readValue(for:') == 1
assert 'ReadOnlyPolicy.mayRead' in app_code
assert 'referenceKPH' in app_code and 'manualBenchObservations' in app_code
assert not list(root.rglob('*.bin')), 'unexpected firmware'
assert (root/'Tests/DiagnosticCoreTests.swift').is_file()
assert (root/'THIRD_PARTY_LICENSE_NinebotDebug.txt').read_text().startswith('MIT License')
print('PASS: Info.plist, scheme XML, 4 source references, PBX IDs, read-only API boundary, test/license presence')
print('NOT RUN: Swift compiler, XCTest, Xcode build, signing, iPhone/BLE hardware')
