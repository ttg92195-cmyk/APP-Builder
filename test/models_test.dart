import 'package:flutter_test/flutter_test.dart';
import 'package:miniappforge/models/models.dart';
import 'package:miniappforge/templates/template_registry.dart';

void main() {
  test('link hub template builds a valid package and round-trips JSON', () {
    final pkg = linkHubTemplate.build(
      const IdentityInput(name: 'My Hub', accentHex: '#00E5FF'),
      <String, dynamic>{
        'tagline': 'hello world',
        'links': [
          {'label': 'Site', 'url': 'example.com'},
        ],
        'contactEmail': '',
      },
    );
    expect(pkg.meta.name, 'My Hub');
    expect(pkg.screens.containsKey('home'), isTrue);

    final json = pkg.toJson();
    final back = MiniAppPackage.fromJson(migratePackageJson(json));
    expect(back.meta.name, 'My Hub');
    expect(back.version, kCurrentPackageVersion);
  });

  test('link hub build normalizes non-https URLs', () {
    final pkg = linkHubTemplate.build(
      const IdentityInput(name: 'Hub', accentHex: '#00E5FF'),
      <String, dynamic>{
        'tagline': '',
        'links': [
          {'label': 'Site', 'url': 'http://insecure.example.com'},
          {'label': 'Bare', 'url': 'bare.example.com'},
        ],
        'contactEmail': 'me@example.com',
      },
    );
    final screen = pkg.screen('home')!;
    final urls = screen.blocks
        .where((b) => b.type == BlockType.button && b.action != null)
        .map((b) => b.action!.target)
        .toList();
    expect(urls, everyElement(startsWith('https://')));
  });

  test('checklist template creates done_ keys and reset action', () {
    final pkg = checklistTemplate.build(
      const IdentityInput(name: 'Daily', accentHex: '#B388FF'),
      <String, dynamic>{
        'dayLabel': 'Today',
        'tasks': [
          {'label': 'A'},
          {'label': 'B'},
        ],
      },
    );
    expect(pkg.state.containsKey('done_0'), isTrue);
    expect(pkg.state.containsKey('done_1'), isTrue);
    final screen = pkg.screen('home')!;
    expect(
      screen.blocks.any(
          (b) => b.action?.type == ActionType.resetState),
      isTrue,
    );
  });

  test('migration normalizes missing version', () {
    final m = migratePackageJson(<String, dynamic>{
      'meta': {'name': 'x'},
    });
    expect(m['version'], kCurrentPackageVersion);
    expect(m['state'], isA<Map>());
    expect(m['screens'], isA<Map>());
  });

  test('unknown action type falls back safely', () {
    final a = ActionDef.fromJson(<String, dynamic>{'type': 'does_not_exist'});
    expect(a.type, ActionType.unknown);
  });

  test('hex color normalization', () {
    expect(normalizeHexColor('00e5ff', '#FFFFFF'), '#00E5FF');
    expect(normalizeHexColor('#FF00FF88', '#FFFFFF'), '#00FF88');
    expect(normalizeHexColor('nope', '#ABCDEF'), '#ABCDEF');
    expect(normalizeHexColor('F0A', '#FFFFFF'), '#FF00AA');
  });
}
