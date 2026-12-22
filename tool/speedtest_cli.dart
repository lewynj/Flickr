// ignore_for_file: avoid_print
// Runs the Flickr engine from the command line:
//   dart run tool/speedtest_cli.dart [mlab|cloudflare] [seconds]
import 'package:flickr/engine/models.dart';
import 'package:flickr/engine/speed_test_engine.dart';

Future<void> main(List<String> args) async {
  final provider = ServerProvider.fromName(args.isNotEmpty ? args[0] : 'mlab');
  final secs = args.length > 1 ? int.parse(args[1]) : 10;
  final engine = SpeedTestEngine(
    provider: provider,
    transferDuration: Duration(seconds: secs),
  );
  TestPhase? last;
  SpeedTestResult? result;
  await for (final p in engine.run()) {
    if (p.phase != last) {
      print('\n== ${p.phase.label} ${p.message ?? ''}');
      last = p.phase;
    }
    if (p.currentMbps != null && p.phase != TestPhase.done) {
      print(
        '  ${(p.phaseProgress * 100).toStringAsFixed(0).padLeft(3)}%  '
        '${p.currentMbps!.toStringAsFixed(1)} Mbps',
      );
    }
    result = p.result;
  }
  if (result != null) {
    print('\nYou: ${result.clientLocation ?? 'Unknown'} (${result.isp ?? 'Unknown ISP'})');
    print(
      'Host: ${result.serverLocation ?? 'Unknown'} · '
      '${result.serverHostOrg ?? result.serverName ?? result.provider.label}',
    );
    if (result.distanceKm != null) {
      print('Distance: ~${result.distanceKm!.toStringAsFixed(0)} km');
    }
    print(
      'Bufferbloat: ${result.bufferbloatMs?.toStringAsFixed(1)} ms '
      '(${result.bufferbloatGrade})',
    );
    for (final rating in result.activityRatings) {
      print('  ${rating.title.padRight(15)} ${rating.tier.label.padRight(6)} (${rating.detail})');
    }
  }
}
