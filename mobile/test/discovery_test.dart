import 'package:flutter_test/flutter_test.dart';

import 'package:lab_manager_mobile/health.dart';

void main() {
  test('Private addresses and subnet forms select a bounded /24', () {
    for (final input in [
      '10.10.10.1',
      '10.10.10',
      '10.10.10.',
      '10.10.10.0/24',
      ' 10.10.10.1 ',
    ]) {
      expect(discoverySubnet(input), '10.10.10');
    }
    expect(discoverySubnet('172.16.2.1'), '172.16.2');
    expect(discoverySubnet('172.31.255.254'), '172.31.255');
    expect(discoverySubnet('192.168.1.1'), '192.168.1');
  });

  test('Invalid, public, and unbounded ranges cannot start discovery', () {
    for (final input in [
      '8.8.8.8',
      '172.32.1.1',
      '172.15.1.1',
      '192.169.1.1',
      '10.256.1.1',
      '10.1.1.999',
      '10.1.1.-1',
      '10.1.1.1/8',
      '10.0.0.0/16',
      '10.1',
      '10.1.1.1.1',
      'localhost',
      '',
    ]) {
      expect(discoverySubnet(input), isNull, reason: input);
    }
  });
}
