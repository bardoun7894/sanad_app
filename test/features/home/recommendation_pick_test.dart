import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sanad_app/features/content/models/content_models.dart';
import 'package:sanad_app/features/content/providers/content_provider.dart';
import 'package:sanad_app/features/home/providers/recommendation_provider.dart';

ContentItem _item(String id, String type) =>
    ContentItem(id: id, title: id, description: '', type: type);

List<ContentItem> _pool(String type, int count) =>
    List.generate(count, (i) => _item('${type}_$i', type));

void main() {
  group('pickRecommendations', () {
    final articles = _pool('article', 40);
    final exercises = _pool('exercise', 28);
    final all = [articles, exercises];

    test('shows one article and one exercise when both pools are loaded', () {
      final picked = pickRecommendations(all, 20260807);
      expect(picked.length, 2);
      expect(picked.map((c) => c.type), <String>['article', 'exercise']);
    });

    test('every rotation carries both article and exercise formats', () {
      for (var window = 2938405; window < 2938405 + 200; window++) {
        expect(
          pickRecommendations(all, window).map((c) => c.type).toSet(),
          <String>{'article', 'exercise'},
          reason: 'window $window dropped a format',
        );
      }
    });

    test('keeps filling both slots when one pool is empty', () {
      final picked = pickRecommendations([articles, const []], 20260807);
      expect(picked.length, 2);
      expect(picked.map((c) => c.id).toSet().length, 2, reason: 'no repeats');
    });

    test('returns whatever exists when only one small pool loads', () {
      expect(
        pickRecommendations([_pool('article', 1), const []], 20260807).length,
        1,
      );
    });

    test('returns empty when nothing is published', () {
      expect(pickRecommendations([const [], const []], 20260807), isEmpty);
    });

    test('stable within a window, rotates to the next one', () {
      const window = 2938405;
      final current = pickRecommendations(all, window);
      expect(
        current.map((c) => c.id),
        pickRecommendations(all, window).map((c) => c.id),
        reason: 'picks must not change inside one rotation window',
      );

      final nextHour = List.generate(
        6,
        (i) => pickRecommendations(all, window + 1 + i).map((c) => c.id).join(),
      );
      expect(
        nextHour.toSet().length,
        greaterThan(1),
        reason: 'picks must change from window to window',
      );
      expect(nextHour.contains(current.map((c) => c.id).join()), isFalse);
    });

    test('keeps rotating across a full day of windows', () {
      const start = 2938405;
      final combos = List.generate(
        144,
        (i) => pickRecommendations(all, start + i).map((c) => c.id).join(),
      ).toSet();
      expect(
        combos.length,
        greaterThan(100),
        reason: 'rotation must not collapse onto a few repeats',
      );
    });

    test('never repeats an item within a single row', () {
      for (var day = 20260801; day <= 20260831; day++) {
        final picked = pickRecommendations(all, day);
        expect(picked.map((c) => c.id).toSet().length, picked.length);
      }
    });

    test('draws from the whole pool, not just the newest few', () {
      final indices = <int>{};
      for (var day = 20260101; day <= 20260131; day++) {
        final pick = pickRecommendations(all, day).first;
        indices.add(int.parse(pick.id.split('_').last));
      }
      expect(indices.any((i) => i > 15), isTrue);
    });
  });

  group('moodBasedRecommendationsProvider', () {
    test('returns only article and exercise (no podcast or video cards)', () async {
      final container = ProviderContainer(
        overrides: [
          contentRevisionProvider.overrideWith((ref) => Stream.value(0)),
          rotationIntervalProvider.overrideWithValue(const Duration(minutes: 10)),
          blogProvider.overrideWith((ref) async => _pool('article', 5)),
          exercisesProvider.overrideWith((ref) async => _pool('exercise', 5)),
        ],
      );
      addTearDown(container.dispose);

      // Keep provider alive across initial stream ticks from contentRevisionProvider
      // and _rotationSeedProvider.
      final sub = container.listen(
        moodBasedRecommendationsProvider,
        (_, __) {},
      );
      addTearDown(sub.close);

      final items = await container.read(moodBasedRecommendationsProvider.future);
      expect(items.length, 2);
      expect(items.map((c) => c.type).toList(), <String>['article', 'exercise']);
    });
  });
}
